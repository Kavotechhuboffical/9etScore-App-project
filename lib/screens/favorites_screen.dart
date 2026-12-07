import '../widgets/empty_state.dart';
import '../widgets/haptic_refresh.dart';
import '../widgets/glass_nav_bar.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets/match_tile.dart';
import '../widgets/skeleton.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Followed teams, and their matches over the next 3 days.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  List<MatchItem>? _all; // null until the first load
  bool _failed = false;
  int _req = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<DateTime> get _days {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return [for (var i = 0; i < 3; i++) today.add(Duration(days: i))];
  }

  Future<void> _load({bool force = false}) async {
    final req = ++_req;
    var quiet = _all != null;
    if (!quiet) {
      final saved = <MatchItem>[];
      var found = false;
      for (final d in _days) {
        final s = await api.cachedFixtures(d);
        if (s != null) {
          saved.addAll(s);
          found = true;
        }
      }
      if (!mounted || req != _req) return;
      if (found) {
        setState(() => _all = saved);
        quiet = true;
      }
    }
    if (!quiet) setState(() => _failed = false);

    var anyOk = false;
    final fresh = <MatchItem>[];
    await Future.wait([
      for (final d in _days)
        () async {
          try {
            fresh.addAll(await api.fixturesByDate(d, forceRefresh: force));
            anyOk = true;
          } catch (_) {}
        }(),
    ]);
    if (!mounted || req != _req) return;
    setState(() {
      if (anyOk) {
        _all = fresh;
        _failed = false;
      } else if (_all == null) {
        _failed = true;
      }
    });
  }

  String _when(MatchItem m) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final k = m.kickoff;
    final day = DateTime(k.year, k.month, k.day);
    final diff = day.difference(today).inDays;
    final label = diff == 0
        ? 'Today'
        : diff == 1
            ? 'Tomorrow'
            : '${_weekdays[k.weekday - 1]} ${k.day} ${_months[k.month - 1]}';
    return '${api.leagueName(m.leagueCode)} · $label';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: favorites,
      builder: (context, _) {
        final teams = favorites.teams;
        return HapticRefresh(
          onRefresh: () => _load(force: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: glassClearance(context) + 8),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text('Favorites',
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: C.ink)),
              ),
              if (teams.isEmpty) _empty() else ..._content(teams),
            ],
          ),
        );
      },
    );
  }

  Widget _empty() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 80, 32, 0),
      child: Column(
        children: [
          Icon(Icons.star_border, size: 44, color: C.muted),
          const SizedBox(height: 14),
          Text('No favorite teams yet',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, color: C.ink)),
          const SizedBox(height: 6),
          Text('Press and hold any match or table row to follow a team.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, height: 1.4, color: C.muted)),
        ],
      ),
    );
  }

  List<Widget> _content(Map<String, String> teams) {
    final all = _all;
    final mine = all == null
        ? <MatchItem>[]
        : (all
            .where((m) =>
                favorites.isFavorite(m.home.id) ||
                favorites.isFavorite(m.away.id))
            .toList()
          ..sort((a, b) => a.kickoff.compareTo(b.kickoff)));

    return [
      _section('Following'),
      Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 12),
        // One row that scrolls sideways, so many followed teams never push
        // the matches down the screen.
        child: SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final e in teams.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Container(
                height: 40,
                padding: const EdgeInsets.only(left: 8, right: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: C.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TeamLogo(
                        'https://a.espncdn.com/i/teamlogos/soccer/500/${e.key}.png',
                        size: 24),
                    const SizedBox(width: 8),
                    Text(e.value,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: C.ink)),
                    IconButton(
                      tooltip: 'Unfollow ${e.value}',
                      visualDensity: VisualDensity.compact,
                      onPressed: () =>
                          favorites.toggle(Team(e.key, e.value, null)),
                      icon: Icon(Icons.close, size: 16, color: C.muted),
                    ),
                  ],
                  ),
                ),
                ),
            ],
          ),
        ),
      ),
      _section('Next 3 days'),
      if (all == null && !_failed)
        const SizedBox(height: 300, child: MatchListSkeleton())
      else if (all == null && _failed)
        SizedBox(
          height: 300,
          child: ErrorView(
              busyMessage,
              onRetry: () => _load(force: true)),
        )
      else if (mine.isEmpty)
        const Center(
          child: EmptyState(
              icon: Icons.star_outline,
              title: 'No matches soon',
              line: 'Nothing coming up for your teams.'),
        )
      else
        for (final m in mine) MatchTile(m, caption: _when(m)),
    ];
  }

  Widget _section(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(text,
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w600, color: C.muted)),
    );
  }
}
