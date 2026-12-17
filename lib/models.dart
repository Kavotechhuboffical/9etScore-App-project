import 'package:flutter/widgets.dart';
int _toInt(Object? v) {
  if (v is num) return v.toInt();
  return int.tryParse('$v') ?? 0;
}

class Team {
  final String id;
  final String name;
  final String? logo;

  const Team(this.id, this.name, this.logo);
}

class MatchItem {
  final String id;
  final Team home;
  final Team away;
  final String? homeScore;
  final String? awayScore;

  /// pre (not started), in (live), post (finished)
  final String state;
  final String detail; // ESPN short detail, e.g. "FT", "HT", "67'"
  final String clock;
  final DateTime kickoff;
  final String leagueCode;
  final int homeReds;
  final int awayReds;

  const MatchItem({
    required this.id,
    required this.home,
    required this.away,
    required this.homeScore,
    required this.awayScore,
    required this.state,
    required this.detail,
    required this.clock,
    required this.kickoff,
    required this.leagueCode,
    this.homeReds = 0,
    this.awayReds = 0,
  });

  /// Builds a match from one ESPN scoreboard event.
  factory MatchItem.fromEspn(Map<String, dynamic> e, String leagueCode) {
    final comp = ((e['competitions'] as List?) ?? const []).isEmpty
        ? <String, dynamic>{}
        : (e['competitions'] as List).first as Map<String, dynamic>;
    final competitors = (comp['competitors'] as List?) ?? const [];

    Map<String, dynamic> side(String homeAway) {
      for (final c in competitors) {
        if ((c as Map<String, dynamic>)['homeAway'] == homeAway) return c;
      }
      return <String, dynamic>{};
    }

    Team teamOf(Map<String, dynamic> c) {
      final t = (c['team'] as Map<String, dynamic>?) ?? const {};
      return Team('${t['id'] ?? ''}', '${t['displayName'] ?? ''}',
          t['logo'] as String?);
    }

    final h = side('home');
    final a = side('away');
    final status = (e['status'] as Map<String, dynamic>?) ?? const {};
    final type = (status['type'] as Map<String, dynamic>?) ?? const {};
    final state = '${type['state'] ?? 'pre'}';

    // Red cards listed by the feed for this match.
    int reds(Team t) {
      var n = 0;
      for (final d in (comp['details'] as List?) ?? const []) {
        if (d is Map &&
            d['redCard'] == true &&
            d['team'] is Map &&
            '${d['team']['id']}' == t.id) {
          n++;
        }
      }
      return n;
    }

    return MatchItem(
      homeReds: reds(teamOf(h)),
      awayReds: reds(teamOf(a)),
      id: '${e['id']}',
      home: teamOf(h),
      away: teamOf(a),
      homeScore: h['score']?.toString(),
      awayScore: a['score']?.toString(),
      state: state,
      detail: '${type['shortDetail'] ?? ''}',
      clock: '${status['displayClock'] ?? ''}',
      kickoff: DateTime.tryParse('${e['date']}')?.toLocal() ?? DateTime.now(),
      leagueCode: leagueCode,
    );
  }

  bool get isLive => state == 'in';
  bool get isFinished => state == 'post';
  bool get notStarted => state == 'pre';

  /// Live match that is currently at half time.
  bool get isHalfTime => isLive && statusLabel == 'HT';

  bool get _oddStatus {
    final d = detail.toLowerCase();
    return d.contains('postponed') ||
        d.contains('cancel') ||
        d.contains('delayed') ||
        d.contains('suspended') ||
        d.contains('abandoned');
  }

  String get statusLabel {
    if (_oddStatus) return detail;
    if (isLive) {
      final d = detail.toLowerCase();
      if (d.contains('half') || d == 'ht') return 'HT';
      return clock.isNotEmpty ? clock : detail;
    }
    if (isFinished) return detail.isNotEmpty && detail.length <= 8 ? detail : 'FT';
    return formatClock(kickoff);
  }

  String get scoreLabel => notStarted ? '-' : '${homeScore ?? 0} - ${awayScore ?? 0}';
}

class StandingRow {
  final int rank;
  final Team team;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int goalDiff;
  final int points;
  final int goalsFor;
  final int goalsAgainst;
  final String? note; // e.g. "Champions League", "Relegation"
  final String? group; // used by Champions League groups

  const StandingRow({
    required this.rank,
    required this.team,
    required this.played,
    required this.won,
    required this.drawn,
    required this.lost,
    required this.goalDiff,
    required this.points,
    this.goalsFor = 0,
    this.goalsAgainst = 0,
    this.note,
    this.group,
  });

  /// Builds a row from one ESPN standings entry.
  factory StandingRow.fromEspn(Map<String, dynamic> entry, int fallbackRank,
      {String? group}) {
    final stats = <String, num>{};
    for (final s in (entry['stats'] as List?) ?? const []) {
      final m = s as Map<String, dynamic>;
      final v = m['value'];
      if (v is num && m['name'] != null) stats['${m['name']}'] = v;
    }
    final t = (entry['team'] as Map<String, dynamic>?) ?? const {};
    final logos = (t['logos'] as List?) ?? const [];
    final logo = logos.isNotEmpty
        ? (logos.first as Map<String, dynamic>)['href'] as String?
        : null;
    final note = entry['note'] as Map<String, dynamic>?;
    return StandingRow(
      rank: stats['rank']?.toInt() ?? fallbackRank,
      team: Team('${t['id'] ?? ''}', '${t['displayName'] ?? t['name'] ?? ''}', logo),
      played: _toInt(stats['gamesPlayed']),
      won: _toInt(stats['wins']),
      drawn: _toInt(stats['ties'] ?? stats['draws']),
      lost: _toInt(stats['losses']),
      goalDiff: _toInt(stats['pointDifferential'] ?? stats['goalDifference']),
      points: _toInt(stats['points']),
      goalsFor: _toInt(stats['pointsFor'] ?? stats['goalsFor']),
      goalsAgainst: _toInt(stats['pointsAgainst'] ?? stats['goalsAgainst']),
      note: note?['description'] as String?,
      group: group,
    );
  }
}


/// 'system' (follow the phone), '12' or '24'. Set from Settings. Starts at
/// 24-hour, as the app always showed it.
String clockFormat = '24';

/// Kick-off time as shown in match rows: 15:00, or 3:00pm in 12-hour mode.
String formatClock(DateTime d) {
  final use24 = switch (clockFormat) {
    '12' => false,
    'system' =>
      WidgetsBinding.instance.platformDispatcher.alwaysUse24HourFormat,
    _ => true,
  };
  final m = d.minute.toString().padLeft(2, '0');
  if (use24) return '${d.hour.toString().padLeft(2, '0')}:$m';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:$m${d.hour < 12 ? 'am' : 'pm'}';
}
