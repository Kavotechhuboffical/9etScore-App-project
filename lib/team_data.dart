import 'config.dart';
import 'models.dart';

/// One team's matches from ESPN's team schedule feed: what is coming up and
/// what was played, as ordinary [MatchItem]s so the usual tiles can show them.
class TeamSchedule {
  final String? name;
  final String? logo;

  /// Live and future matches, soonest first.
  final List<MatchItem> upcoming;

  /// Finished matches, newest first.
  final List<MatchItem> results;

  const TeamSchedule({
    this.name,
    this.logo,
    this.upcoming = const [],
    this.results = const [],
  });

  bool get isEmpty => upcoming.isEmpty && results.isEmpty;
}

/// W, D or L for [teamId] in a finished match, or null if it is not finished
/// or the score is unreadable.
String? resultLetter(MatchItem m, String teamId) {
  if (!m.isFinished) return null;
  final h = int.tryParse(m.homeScore ?? '');
  final a = int.tryParse(m.awayScore ?? '');
  if (h == null || a == null) return null;
  final isHome = m.home.id == teamId;
  final isAway = m.away.id == teamId;
  if (!isHome && !isAway) return null;
  if (h == a) return 'D';
  final won = isHome ? h > a : a > h;
  return won ? 'W' : 'L';
}

/// "2" from either a plain value or ESPN's {value, displayValue} object.
String? _scoreOf(Object? s) {
  if (s == null) return null;
  if (s is Map) {
    final d = s['displayValue'];
    if (d != null && '$d'.isNotEmpty) return '$d';
    final v = s['value'];
    if (v is num) return '${v.toInt()}';
    return null;
  }
  return '$s';
}

String? _logoOf(Map<String, dynamic> t, String id) {
  final direct = t['logo'];
  if (direct is String && direct.isNotEmpty) return direct;
  final logos = t['logos'];
  if (logos is List && logos.isNotEmpty && logos.first is Map) {
    final href = (logos.first as Map)['href'];
    if (href is String && href.isNotEmpty) return href;
  }
  if (id.isEmpty) return null;
  return 'https://a.espncdn.com/i/teamlogos/soccer/500/$id.png';
}

Team _teamOf(Object? c) {
  final comp = c is Map<String, dynamic> ? c : const <String, dynamic>{};
  final t = (comp['team'] as Map<String, dynamic>?) ?? const {};
  final id = '${t['id'] ?? ''}';
  return Team(id, '${t['displayName'] ?? t['name'] ?? ''}', _logoOf(t, id));
}

/// Reads ESPN's team schedule answer. Anything unreadable is skipped.
TeamSchedule parseTeamSchedule(Map<String, dynamic> json, String leagueCode) {
  final up = <MatchItem>[];
  final done = <MatchItem>[];
  final events = json['events'];
  for (final e in (events is List ? events : const [])) {
    if (e is! Map<String, dynamic>) continue;
    try {
      final comps = (e['competitions'] as List?) ?? const [];
      if (comps.isEmpty) continue;
      final comp = comps.first as Map<String, dynamic>;
      final sides = (comp['competitors'] as List?) ?? const [];
      Object? home;
      Object? away;
      for (final c in sides) {
        if (c is Map<String, dynamic>) {
          if (c['homeAway'] == 'home') home = c;
          if (c['homeAway'] == 'away') away = c;
        }
      }
      if (home == null || away == null) continue;
      final status = (comp['status'] as Map<String, dynamic>?) ??
          (e['status'] as Map<String, dynamic>?) ??
          const <String, dynamic>{};
      final type = (status['type'] as Map<String, dynamic>?) ?? const {};
      var state = '${type['state'] ?? ''}';
      if (state.isEmpty) state = type['completed'] == true ? 'post' : 'pre';
      // The "all" team feed mixes competitions, so each match tells its own.
      final ownCode = leagueCodeOf(e);
      final item = MatchItem(
        id: '${e['id']}',
        home: _teamOf(home),
        away: _teamOf(away),
        homeScore: _scoreOf((home as Map)['score']),
        awayScore: _scoreOf((away as Map)['score']),
        state: state,
        detail: '${type['shortDetail'] ?? ''}',
        clock: '${status['displayClock'] ?? ''}',
        kickoff: DateTime.tryParse('${e['date']}')?.toLocal() ?? DateTime.now(),
        leagueCode: ownCode.isNotEmpty ? ownCode : leagueCode,
      );
      (item.isFinished ? done : up).add(item);
    } catch (_) {
      continue;
    }
  }
  up.sort((a, b) => a.kickoff.compareTo(b.kickoff));
  done.sort((a, b) => b.kickoff.compareTo(a.kickoff));
  final teamRaw = json['team'];
  final team = teamRaw is Map<String, dynamic> ? teamRaw : null;
  final id = '${team?['id'] ?? ''}';
  final shownName = team?['displayName'];
  return TeamSchedule(
    name: shownName is String ? shownName : null,
    logo: team == null ? null : _logoOf(team, id),
    upcoming: up,
    results: done,
  );
}

/// Joins the finished matches and the coming matches (from two feeds) into one
/// schedule, with no match twice.
TeamSchedule mergeSchedules(TeamSchedule? a, TeamSchedule? b) {
  final up = <String, MatchItem>{};
  final done = <String, MatchItem>{};
  for (final s in [a, b]) {
    if (s == null) continue;
    for (final m in s.upcoming) {
      up[m.id] = m;
    }
    for (final m in s.results) {
      done[m.id] = m;
    }
  }
  for (final id in done.keys) {
    up.remove(id);
  }
  final upList = up.values.toList()
    ..sort((x, y) => x.kickoff.compareTo(y.kickoff));
  final doneList = done.values.toList()
    ..sort((x, y) => y.kickoff.compareTo(x.kickoff));
  return TeamSchedule(
    name: a?.name ?? b?.name,
    logo: a?.logo ?? b?.logo,
    upcoming: upList,
    results: doneList,
  );
}
