import 'dart:async';

import 'package:flutter/material.dart';

import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../widgets/match_tile.dart';

/// Scores + fixtures + results for a chosen day, with league filter.
/// Live matches refresh every minute when viewing today.
class ScoresScreen extends StatefulWidget {
  const ScoresScreen({super.key});

  @override
  State<ScoresScreen> createState() => _ScoresScreenState();
}

class _ScoresScreenState extends State<ScoresScreen> {
  late DateTime _day;
  String? _leagueFilter; // league code, null = all
  late Future<List<MatchItem>> _future;
  Timer? _timer;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    _day = _today();
    _load();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (_day == _today() && mounted) _load(force: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _load({bool force = false}) {
    setState(() {
      _future = api.fixturesByDate(_day, forceRefresh: force);
    });
  }

  @override
  Widget build(BuildContext context) {
    final days = List.generate(
        9, (i) => _today().add(Duration(days: i - 4))); // -4 .. +4
    return Column(
      children: [
        SizedBox(
          height: 64,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            itemCount: days.length,
            itemBuilder: (_, i) => _DayChip(
              day: days[i],
              selected: days[i] == _day,
              isToday: days[i] == _today(),
              onTap: () {
                _day = days[i];
                _load();
              },
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('All'),
                  selected: _leagueFilter == null,
                  onSelected: (_) => setState(() => _leagueFilter = null),
                ),
              ),
              for (final l in leagues)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(l.shortName),
                    selected: _leagueFilter == l.code,
                    onSelected: (_) => setState(() => _leagueFilter = l.code),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: FutureBuilder<List<MatchItem>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return ErrorView('${snap.error}', onRetry: () => _load(force: true));
              }
              final all = snap.data ?? [];
              final list = _leagueFilter == null
                  ? all
                  : all.where((m) => m.leagueCode == _leagueFilter).toList();
              if (list.isEmpty) {
                return RefreshIndicator(
                  onRefresh: () async => _load(force: true),
                  child: ListView(children: const [
                    SizedBox(height: 120),
                    Center(child: Text('No matches for this day')),
                  ]),
                );
              }
              return RefreshIndicator(
                onRefresh: () async => _load(force: true),
                child: _GroupedMatches(list),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _GroupedMatches extends StatelessWidget {
  final List<MatchItem> matches;
  const _GroupedMatches(this.matches);

  @override
  Widget build(BuildContext context) {
    final byLeague = <String, List<MatchItem>>{};
    for (final m in matches) {
      byLeague.putIfAbsent(m.leagueCode, () => []).add(m);
    }
    // Keep the league order from config.
    final ordered = leagues.where((l) => byLeague.containsKey(l.code));
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        for (final l in ordered) ...[
          Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(l.name,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          for (final m in byLeague[l.code]!) MatchTile(m),
        ],
      ],
    );
  }
}

class _DayChip extends StatelessWidget {
  final DateTime day;
  final bool selected;
  final bool isToday;
  final VoidCallback onTap;
  const _DayChip({
    required this.day,
    required this.selected,
    required this.isToday,
    required this.onTap,
  });

  static const _names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56,
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? scheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              isToday ? 'Today' : _names[day.weekday - 1],
              style: TextStyle(
                fontSize: 12,
                color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              ),
            ),
            Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: selected ? scheme.onPrimary : scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
