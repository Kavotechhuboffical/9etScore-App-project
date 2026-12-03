import 'package:flutter/material.dart';

import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../widgets/match_tile.dart';

class TablesScreen extends StatefulWidget {
  const TablesScreen({super.key});

  @override
  State<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends State<TablesScreen> {
  LeagueInfo _league = leagues.first;
  late Future<List<StandingRow>> _future;

  @override
  void initState() {
    super.initState();
    _future = api.standings(_league);
  }

  void _select(LeagueInfo l) {
    setState(() {
      _league = l;
      _future = api.standings(l);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              for (final l in leagues)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(l.shortName),
                    selected: _league.code == l.code,
                    onSelected: (_) => _select(l),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: FutureBuilder<List<StandingRow>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return ErrorView('${snap.error}', onRetry: () => _select(_league));
              }
              final rows = snap.data ?? [];
              if (rows.isEmpty) {
                return const Center(child: Text('No table available yet'));
              }
              return ListView(
                children: [
                  const _HeaderRow(),
                  for (final r in rows) _Row(r),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) {
    const s = TextStyle(fontWeight: FontWeight.w600, fontSize: 12);
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          SizedBox(width: 28, child: Text('#', style: s)),
          Expanded(child: Text('Team', style: s)),
          SizedBox(width: 28, child: Text('P', style: s)),
          SizedBox(width: 28, child: Text('W', style: s)),
          SizedBox(width: 28, child: Text('D', style: s)),
          SizedBox(width: 28, child: Text('L', style: s)),
          SizedBox(width: 34, child: Text('GD', style: s)),
          SizedBox(width: 34, child: Text('Pts', style: s)),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final StandingRow r;
  const _Row(this.r);

  Color? _zoneColor() {
    final d = (r.note ?? '').toLowerCase();
    if (d.contains('champions league') || d.contains('promotion')) {
      return Colors.green;
    }
    if (d.contains('europa') || d.contains('conference')) return Colors.blue;
    if (d.contains('relegation')) return Colors.red;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final fav = favorites.isFavorite(r.team.id);
    final zone = _zoneColor();
    return InkWell(
      onLongPress: () => favorites.toggle(r.team),
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: zone ?? Colors.transparent, width: 4),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
        child: Row(
          children: [
            SizedBox(width: 28, child: Text('${r.rank}')),
            TeamLogo(r.team.logo, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                r.team.name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontWeight: fav ? FontWeight.bold : FontWeight.normal),
              ),
            ),
            SizedBox(width: 28, child: Text('${r.played}')),
            SizedBox(width: 28, child: Text('${r.won}')),
            SizedBox(width: 28, child: Text('${r.drawn}')),
            SizedBox(width: 28, child: Text('${r.lost}')),
            SizedBox(width: 34, child: Text('${r.goalDiff}')),
            SizedBox(
              width: 34,
              child: Text('${r.points}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}
