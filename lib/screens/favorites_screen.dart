import '../widgets/empty_state.dart';
import '../widgets/haptic_refresh.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets/match_tile.dart';
import '../widgets/skeleton.dart';
import 'team_screen.dart';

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
  // The same matches, for the Following page to listen to.
  final ValueNotifier<List<MatchItem>?> _shared = ValueNotifier(null);
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _shared.dispose();
    super.dispose();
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
        _shared.value = saved;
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
    _shared.value = _all;
  }

  /// The league of a followed team: from its matches, then from the tables.
  Future<String> _leagueOf(String id) async {
    for (final m in _all ?? const <MatchItem>[]) {
      if (m.home.id == id || m.away.id == id) return m.leagueCode;
    }
    final codes = [
      for (final l in popularCompetitions)
        if (RegExp(r'\.[12]$').hasMatch(l.code)) l.code,
    ];
    for (final code in codes) {
      final rows = await api.cachedStandings(code);
      if (rows != null && rows.any((r) => r.team.id == id)) return code;
    }
    final found = await Future.wait(codes.map((code) async {
      try {
        final rows = await api.standingsByCode(code);
        return rows.any((r) => r.team.id == id) ? code : null;
      } catch (_) {
        return null;
      }
    })).timeout(const Duration(seconds: 6), onTimeout: () => <String?>[]);
    // The team page still loads its results without a known league.
    return found.firstWhere((c) => c != null, orElse: () => null) ?? 'all';
  }

  Future<void> _openTeam(BuildContext context, Team team) async {
    if (_opening) return;
    _opening = true;
    final code = await _leagueOf(team.id);
    _opening = false;
    if (context.mounted) openTeam(context, team, code);
  }

  Team _teamOf(String id, String name) => Team(
      id, name, 'https://a.espncdn.com/i/teamlogos/soccer/500/$id.png');

  List<MatchItem> _mine(List<MatchItem> all) => all
      .where((m) =>
          favorites.isFavorite(m.home.id) || favorites.isFavorite(m.away.id))
      .toList()
    ..sort((a, b) => a.kickoff.compareTo(b.kickoff));

  void _openFollowing() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => DefaultTabController(
        length: 2,
        initialIndex: 1,
        child: Scaffold(
          backgroundColor: C.bg,
          appBar: AppBar(
            backgroundColor: C.bg,
            foregroundColor: C.ink,
            scrolledUnderElevation: 0,
            title: const Text('Following'),
            bottom: TabBar(
              labelColor: C.primary,
              unselectedLabelColor: C.muted,
              indicatorColor: C.primary,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: C.border,
              tabs: const [Tab(text: 'Next 3 days'), Tab(text: 'All Following')],
            ),
          ),
          body: ListenableBuilder(
            listenable: Listenable.merge([favorites, _shared]),
            builder: (context, _) =>
                TabBarView(children: [_soonTab(), _allTab(context)]),
          ),
        ),
      ),
    ));
  }

  Widget _soonTab() {
    final all = _shared.value;
    if (all == null) return const MatchListSkeleton();
    final mine = _mine(all);
    if (mine.isEmpty) {
      return const Center(
        child: EmptyState(
            icon: Icons.star_outline,
            title: 'No matches soon',
            line: 'Nothing coming up for your teams.'),
      );
    }
    return ListView(
      children: [for (final m in mine) MatchTile(m, caption: _when(m))],
    );
  }

  Widget _allTab(BuildContext context) {
    final teams = favorites.teams.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    if (teams.isEmpty) return SingleChildScrollView(child: _empty());
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: teams.length,
      separatorBuilder: (_, __) =>
          Divider(height: 1, indent: 72, color: C.border),
      itemBuilder: (context, i) {
        final team = _teamOf(teams[i].key, teams[i].value);
        return ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: TeamLogo(team.logo, size: 40),
          title: Text(team.name,
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, color: C.ink)),
          trailing: IconButton(
            tooltip: 'Unfollow ${team.name}',
            onPressed: () => favorites.toggle(team),
            icon: Icon(Icons.star, color: C.gold),
          ),
          onTap: () => _openTeam(context, team),
        );
      },
    );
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
            padding: const EdgeInsets.only(bottom: 8),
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
      InkWell(
        onTap: _openFollowing,
        child: Row(
          children: [
            // The arrow sits right after the word.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 0, 4),
              child: Text('Following',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: C.muted)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 12, 0, 4),
              child: Icon(Icons.chevron_right,
                  size: 18,
                  color: C.muted,
                  semanticLabel: 'See all following'),
            ),
          ],
        ),
      ),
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
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => _openTeam(context, _teamOf(e.key, e.value)),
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
