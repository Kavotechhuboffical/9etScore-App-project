import 'package:flutter/material.dart';

import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../widgets/match_tile.dart';

/// Shows today's matches for followed teams, plus the list of followed teams.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  late Future<List<MatchItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<MatchItem>> _load() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Today plus the next two days so "upcoming" is useful.
    final results = await Future.wait([
      for (var i = 0; i < 3; i++) api.fixturesByDate(today.add(Duration(days: i))),
    ]);
    return results.expand((e) => e).toList();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: favorites,
      builder: (context, _) {
        final teams = favorites.teams;
        if (teams.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No favorite teams yet.\nLong-press any match or table row to follow a team.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => setState(() => _future = _load()),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text('Following',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final e in teams.entries)
                      InputChip(
                        label: Text(e.value),
                        onDeleted: () =>
                            favorites.toggle(Team(e.key, e.value, null)),
                      ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text('Next 3 days',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              FutureBuilder<List<MatchItem>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snap.hasError) {
                    return ErrorView('${snap.error}',
                        onRetry: () => setState(() => _future = _load()));
                  }
                  final mine = (snap.data ?? [])
                      .where((m) =>
                          favorites.isFavorite(m.home.id) ||
                          favorites.isFavorite(m.away.id))
                      .toList();
                  if (mine.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('No matches soon')),
                    );
                  }
                  return Column(children: [
                    for (final m in mine) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '${leagueByCode(m.leagueCode)?.name ?? ''} • ${m.kickoff.day}/${m.kickoff.month}',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ),
                      ),
                      MatchTile(m),
                    ],
                  ]);
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
