import 'dart:math' as math;

import 'models.dart';

Map<String, dynamic> _m(Object? o) =>
    o is Map<String, dynamic> ? o : <String, dynamic>{};
List<dynamic> _l(Object? o) => o is List ? o : const [];

enum EventKind { goal, yellow, red, sub, halftime, fulltime, other }

/// One key event of a match (goal, card, substitution, half time...).
class MatchEvent {
  final EventKind kind;

  /// As ESPN shows it, e.g. 12' or 45'+2'
  final String clock;
  final int minute;
  final String teamId;
  final String player;
  final String assist;
  final String typeText;
  final String text;
  final bool penalty;
  final bool ownGoal;

  const MatchEvent({
    required this.kind,
    required this.clock,
    required this.minute,
    required this.teamId,
    required this.player,
    required this.assist,
    required this.typeText,
    required this.text,
    required this.penalty,
    required this.ownGoal,
  });

  static EventKind? _kindOf(String type, bool scoring) {
    final t = type.toLowerCase();
    if (t.contains('kickoff') || t.contains('kick off') || t.contains('start') || t.contains('delay')) {
      return null;
    }
    if (t.contains('disallow') || t.contains('no goal')) return EventKind.other;
    if (t.contains('red card')) return EventKind.red;
    if (t.contains('yellow')) return EventKind.yellow;
    if (t.contains('substitution')) return EventKind.sub;
    if (scoring || t.contains('goal') || t == 'penalty - scored') {
      return EventKind.goal;
    }
    if (t.contains('halftime') ||
        t.contains('half time') ||
        (t.contains('end') && t.contains('half'))) {
      return EventKind.halftime;
    }
    if ((t.contains('full') && t.contains('time')) ||
        t.contains('end regular') ||
        t.contains('end match')) {
      return EventKind.fulltime;
    }
    return EventKind.other;
  }

  static int _minuteOf(String display, Object? seconds) {
    final m = RegExp(r"(\d+)\s*'?\s*(?:\+\s*(\d+))?").firstMatch(display);
    if (m != null) {
      final base = int.tryParse(m.group(1) ?? '') ?? 0;
      final extra = int.tryParse(m.group(2) ?? '') ?? 0;
      return base + extra;
    }
    if (seconds is num) return (seconds / 60).ceil();
    return 0;
  }

  static MatchEvent? fromEspn(Map<String, dynamic> e) {
    final typeText = '${_m(e['type'])['text'] ?? ''}';
    final kind = _kindOf(typeText, e['scoringPlay'] == true);
    if (kind == null) return null;
    final clock = _m(e['clock']);
    final display = '${clock['displayValue'] ?? ''}';
    final parts = _l(e['participants']);
    String nameAt(int i) {
      if (parts.length <= i) return '';
      final a = _m(_m(parts[i])['athlete']);
      return '${a['displayName'] ?? a['shortName'] ?? ''}';
    }

    final lower = typeText.toLowerCase();
    return MatchEvent(
      kind: kind,
      clock: display,
      minute: _minuteOf(display, clock['value']),
      teamId: '${_m(e['team'])['id'] ?? ''}',
      player: nameAt(0),
      assist: kind == EventKind.goal ? nameAt(1) : '',
      typeText: typeText,
      text: '${e['shortText'] ?? e['text'] ?? ''}',
      penalty: kind == EventKind.goal && lower.contains('penalty'),
      ownGoal: kind == EventKind.goal && lower.contains('own'),
    );
  }
}

class LineupPlayer {
  final String name;
  final String jersey;
  final String pos;
  final int place;
  final String id;
  const LineupPlayer(this.name, this.jersey, this.pos, this.place,
      {this.id = ''});

  /// Surname for the pitch label.
  String get shortName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? name : parts.last;
  }
}

class Lineup {
  final String formation;
  final List<LineupPlayer> starters;
  final List<LineupPlayer> subs;
  const Lineup(this.formation, this.starters, this.subs);
}

/// A player's spot on the pitch, in percent (0..100) of width and height.
class PitchSpot {
  final LineupPlayer player;
  final double x;
  final double y;
  const PitchSpot(this.player, this.x, this.y);
}

/// One recent match of a team (for the Form tab).
class FormGame {
  final String result; // W, D or L
  final String opponent;
  final String? logo;
  final String score;
  final DateTime? date;
  final String competition;
  final bool away;
  const FormGame({
    required this.result,
    required this.opponent,
    required this.logo,
    required this.score,
    required this.date,
    required this.competition,
    required this.away,
  });

  static FormGame? fromEspn(Map<String, dynamic> e) {
    final r = '${e['gameResult'] ?? ''}'.toUpperCase();
    if (r != 'W' && r != 'D' && r != 'L') return null;
    final opp = _m(e['opponent']);
    var score = '${e['score'] ?? ''}';
    if (score.isEmpty &&
        e['homeTeamScore'] != null &&
        e['awayTeamScore'] != null) {
      score = '${e['homeTeamScore']}-${e['awayTeamScore']}';
    }
    score = score.replaceAll(RegExp(r'\s*-\s*'), ' - ');
    final logo = opp['logo'];
    return FormGame(
      result: r,
      opponent: '${opp['displayName'] ?? opp['name'] ?? ''}',
      logo: logo is String && logo.isNotEmpty ? logo : null,
      score: score,
      date: DateTime.tryParse('${e['gameDate'] ?? ''}')?.toLocal(),
      competition: '${e['leagueName'] ?? e['leagueAbbreviation'] ?? ''}',
      away: '${e['atVs'] ?? ''}' == '@',
    );
  }
}

/// An earlier meeting of the two teams (for "Last meetings" on the Form tab).
class PastMeeting {
  final DateTime? date;
  final String homeName;
  final String awayName;
  final int? homeScore;
  final int? awayScore;

  /// 1 = the home side of THIS fixture won it, 0 = draw, -1 = the away side
  /// of this fixture won it, null = not known.
  final int? outcome;

  /// The old match, so it can be opened. Empty when the feed gave none.
  final String id;
  final String homeId;
  final String awayId;
  final String? homeLogo;
  final String? awayLogo;
  const PastMeeting({
    this.id = '',
    this.homeId = '',
    this.awayId = '',
    this.homeLogo,
    this.awayLogo,
    required this.date,
    required this.homeName,
    required this.awayName,
    required this.homeScore,
    required this.awayScore,
    required this.outcome,
  });

  String get scoreText =>
      homeScore == null || awayScore == null ? '-' : '$homeScore - $awayScore';
}

class MatchDetail {
  /// The match, refreshed from the summary feed (score, status).
  final MatchItem match;
  final List<MatchEvent> events;
  final Lineup? homeLineup;
  final Lineup? awayLineup;
  final Map<String, String> homeStats;
  final Map<String, String> awayStats;
  final List<FormGame> homeForm;
  final List<FormGame> awayForm;
  final List<PastMeeting> meetings;
  final String venue;
  final String referee;

  /// Total over both games of a two game tie, like "2 : 1".
  final String aggregate;

  const MatchDetail({
    required this.match,
    required this.events,
    required this.homeLineup,
    required this.awayLineup,
    required this.homeStats,
    required this.awayStats,
    this.homeForm = const [],
    this.awayForm = const [],
    this.meetings = const [],
    this.venue = '',
    this.referee = '',
    this.aggregate = '',
  });

  bool get hasLineups =>
      (homeLineup?.starters.isNotEmpty ?? false) ||
      (awayLineup?.starters.isNotEmpty ?? false);

  bool get hasStats => homeStats.isNotEmpty || awayStats.isNotEmpty;

  bool get hasForm => homeForm.isNotEmpty || awayForm.isNotEmpty;

  bool get hasMeetings => meetings.isNotEmpty;

  /// The Form tab has something to show (form, last meetings, or both).
  bool get hasFormTab => hasForm || hasMeetings;

  int get homeWins => meetings.where((m) => m.outcome == 1).length;
  int get awayWins => meetings.where((m) => m.outcome == -1).length;
  int get draws => meetings.where((m) => m.outcome == 0).length;

  static Lineup? _lineup(Map<String, dynamic> r) {
    final players = <LineupPlayer>[];
    final starters = <LineupPlayer>[];
    for (final item in _l(r['roster'])) {
      final p = _m(item);
      final a = _m(p['athlete']);
      final name = '${a['displayName'] ?? a['shortName'] ?? ''}';
      if (name.isEmpty) continue;
      final pos = '${_m(p['position'])['abbreviation'] ?? ''}';
      final place = int.tryParse('${p['formationPlace'] ?? 0}') ?? 0;
      final lp = LineupPlayer(name, '${p['jersey'] ?? ''}', pos, place,
          id: '${a['id'] ?? ''}');
      if (p['starter'] == true) {
        starters.add(lp);
      } else {
        players.add(lp);
      }
    }
    final f = r['formation'];
    final formation = f is String ? f : '';
    if (starters.isEmpty && players.isEmpty) return null;
    return Lineup(formation, starters, players);
  }

  /// Earlier meetings of these two teams, newest first (at most 5).
  static List<PastMeeting> _meetingsFor(
      Map<String, dynamic> json, MatchItem fallback) {
    for (final entry in _l(json['headToHeadGames'])) {
      final em = _m(entry);
      final entryTeam = _m(em['team']);
      final entryId = '${entryTeam['id'] ?? ''}';
      final out = <PastMeeting>[];
      for (final ev in _l(em['events'])) {
        final e = _m(ev);
        final opp = _m(e['opponent']);
        final oppId = '${opp['id'] ?? ''}';
        final oppName = '${opp['displayName'] ?? opp['name'] ?? ''}';
        // The entry's own team (when ESPN names none, it is the home side).
        final teamId = entryId.isEmpty ? fallback.home.id : entryId;
        final teamName = teamId == fallback.home.id
            ? fallback.home.name
            : teamId == fallback.away.id
                ? fallback.away.name
                : '${entryTeam['displayName'] ?? ''}';
        final teamAway = '${e['atVs'] ?? ''}'.trim() == '@';
        final homeName = teamAway ? oppName : teamName;
        final awayName = teamAway ? teamName : oppName;
        if (homeName.isEmpty || awayName.isEmpty) continue;
        final homeId = teamAway ? oppId : teamId;
        final awayId = teamAway ? teamId : oppId;

        int? homeGoals = int.tryParse('${e['homeTeamScore'] ?? ''}');
        int? awayGoals = int.tryParse('${e['awayTeamScore'] ?? ''}');
        if (homeGoals == null || awayGoals == null) {
          final m =
              RegExp(r'(\d+)\s*-\s*(\d+)').firstMatch('${e['score'] ?? ''}');
          if (m != null) {
            homeGoals = int.tryParse(m.group(1) ?? '');
            awayGoals = int.tryParse(m.group(2) ?? '');
          }
        }
        int? outcome;
        if (homeGoals != null && awayGoals != null) {
          if (homeGoals == awayGoals) {
            outcome = 0;
          } else {
            final homeWon = homeGoals > awayGoals;
            final winnerId = homeWon ? homeId : awayId;
            final winnerName = homeWon ? homeName : awayName;
            if (winnerId == fallback.home.id ||
                winnerName == fallback.home.name) {
              outcome = 1;
            } else if (winnerId == fallback.away.id ||
                winnerName == fallback.away.name) {
              outcome = -1;
            }
          }
        }
        String? logoOf(String id, Map<String, dynamic> own) =>
            id == fallback.home.id
                ? fallback.home.logo
                : id == fallback.away.id
                    ? fallback.away.logo
                    : (own['logo'] is String ? own['logo'] as String : null);
        out.add(PastMeeting(
          id: '${e['id'] ?? ''}',
          homeId: homeId,
          awayId: awayId,
          homeLogo: logoOf(homeId, teamAway ? opp : entryTeam),
          awayLogo: logoOf(awayId, teamAway ? entryTeam : opp),
          date: DateTime.tryParse('${e['gameDate'] ?? ''}')?.toLocal(),
          homeName: homeName,
          awayName: awayName,
          homeScore: homeGoals,
          awayScore: awayGoals,
          outcome: outcome,
        ));
      }
      if (out.isNotEmpty) {
        out.sort((a, b) {
          final x = a.date, y = b.date;
          if (x == null || y == null) return 0;
          return y.compareTo(x);
        });
        return out.take(5).toList();
      }
    }
    return _seasonMeetings(json, fallback);
  }

  /// Fallback for when the feed has no headToHeadGames: ESPN's seasonseries
  /// lists the meetings of these two teams, each with two competitors. The
  /// Worker reads it the same way. Anything odd is skipped, so the worst case
  /// is no meetings, as before.
  static List<PastMeeting> _seasonMeetings(
      Map<String, dynamic> json, MatchItem fallback) {
    int? scoreOf(Object? v) {
      final x = v is Map ? (v['value'] ?? v['displayValue']) : v;
      return num.tryParse('${x ?? ''}')?.toInt();
    }

    final out = <PastMeeting>[];
    for (final series in _l(json['seasonseries'])) {
      for (final ev in _l(_m(series)['events'])) {
        final e = _m(ev);
        Map<String, dynamic>? h;
        Map<String, dynamic>? a;
        for (final c in _l(e['competitors'])) {
          final cm = _m(c);
          final id = '${_m(cm['team'])['id'] ?? cm['id'] ?? ''}';
          if (id == fallback.home.id) h = cm;
          if (id == fallback.away.id) a = cm;
        }
        if (h == null || a == null) continue;
        final hg = scoreOf(h['score']);
        final ag = scoreOf(a['score']);
        if (hg == null || ag == null) continue;
        // In that game our home side may have played away.
        final flipped = '${h['homeAway'] ?? ''}' == 'away';
        out.add(PastMeeting(
          id: '${e['id'] ?? ''}',
          homeId: flipped ? fallback.away.id : fallback.home.id,
          awayId: flipped ? fallback.home.id : fallback.away.id,
          homeLogo: flipped ? fallback.away.logo : fallback.home.logo,
          awayLogo: flipped ? fallback.home.logo : fallback.away.logo,
          date: DateTime.tryParse('${e['date'] ?? ''}')?.toLocal(),
          homeName: flipped ? fallback.away.name : fallback.home.name,
          awayName: flipped ? fallback.home.name : fallback.away.name,
          homeScore: flipped ? ag : hg,
          awayScore: flipped ? hg : ag,
          outcome: hg == ag ? 0 : (hg > ag ? 1 : -1),
        ));
      }
    }
    out.sort((x, y) {
      final a = x.date, b = y.date;
      if (a == null || b == null) return 0;
      return b.compareTo(a);
    });
    return out.take(5).toList();
  }

  /// Recent results of one team, newest first.
  static List<FormGame> _formFor(Map<String, dynamic> json, String teamId) {
    // Real soccer summaries use lastFiveGames; the other two are older shapes.
    final sources = [
      _l(json['lastFiveGames']),
      _l(_m(json['boxscore'])['form']),
      _l(json['form']),
    ];
    for (final list in sources) {
      for (final f in list) {
        final fm = _m(f);
        if ('${_m(fm['team'])['id'] ?? ''}' != teamId) continue;
        final games = <FormGame>[];
        for (final e in _l(fm['events'])) {
          final g = FormGame.fromEspn(_m(e));
          if (g != null) games.add(g);
        }
        games.sort((a, b) {
          final x = a.date, y = b.date;
          if (x == null || y == null) return 0;
          return y.compareTo(x);
        });
        if (games.isNotEmpty) return games.take(5).toList();
      }
    }
    return const [];
  }

  factory MatchDetail.fromEspn(Map<String, dynamic> json, MatchItem fallback) {
    // Score and status, refreshed from the header when it is complete.
    var match = fallback;
    final header = _m(json['header']);
    final comps = _l(header['competitions']);
    if (comps.isNotEmpty) {
      final comp = _m(comps.first);
      if (_l(comp['competitors']).isNotEmpty && comp['status'] is Map) {
        final parsed = MatchItem.fromEspn({
          'id': fallback.id,
          'date': comp['date'],
          'status': comp['status'],
          'competitions': [comp],
        }, fallback.leagueCode);
        match = MatchItem(
          id: fallback.id,
          home: fallback.home,
          away: fallback.away,
          homeScore: parsed.homeScore ?? fallback.homeScore,
          awayScore: parsed.awayScore ?? fallback.awayScore,
          state: parsed.state,
          detail: parsed.detail,
          clock: parsed.clock,
          kickoff: comp['date'] != null ? parsed.kickoff : fallback.kickoff,
          leagueCode: fallback.leagueCode,
          homeReds: parsed.homeReds,
          awayReds: parsed.awayReds,
        );
      }
    }

    final events = <MatchEvent>[];
    for (final e in _l(json['keyEvents'])) {
      final ev = MatchEvent.fromEspn(_m(e));
      if (ev != null) events.add(ev);
    }

    Lineup? home;
    Lineup? away;
    for (final r in _l(json['rosters'])) {
      final map = _m(r);
      final lineup = _lineup(map);
      final side = '${map['homeAway'] ?? ''}';
      final teamId = '${_m(map['team'])['id'] ?? ''}';
      if (side == 'home' || teamId == fallback.home.id) {
        home ??= lineup;
      } else if (side == 'away' || teamId == fallback.away.id) {
        away ??= lineup;
      }
    }

    final homeStats = <String, String>{};
    final awayStats = <String, String>{};
    for (final t in _l(_m(json['boxscore'])['teams'])) {
      final map = _m(t);
      final id = '${_m(map['team'])['id'] ?? ''}';
      final target = id == fallback.home.id
          ? homeStats
          : id == fallback.away.id
              ? awayStats
              : null;
      if (target == null) continue;
      for (final s in _l(map['statistics'])) {
        final sm = _m(s);
        final name = '${sm['name'] ?? ''}';
        final value = '${sm['displayValue'] ?? ''}';
        if (name.isNotEmpty && value.isNotEmpty) target[name] = value;
      }
    }

    var agg = '';
    if (comps.isNotEmpty) {
      String? h;
      String? a;
      for (final c in _l(_m(comps.first)['competitors'])) {
        final v = _m(c)['aggregateScore'];
        if (v == null) continue;
        final n = num.tryParse('${v is Map ? v['value'] : v}');
        if (n == null) continue;
        if (_m(c)['homeAway'] == 'home') h = '${n.toInt()}';
        if (_m(c)['homeAway'] == 'away') a = '${n.toInt()}';
      }
      if (h != null && a != null) agg = '$h : $a';
    }
    final info = _m(json['gameInfo']);
    final officials = _l(info['officials']);

    return MatchDetail(
      venue: '${_m(info['venue'])['fullName'] ?? ''}',
      referee: officials.isEmpty
          ? ''
          : '${_m(officials.first)['displayName'] ?? _m(officials.first)['fullName'] ?? ''}',
      aggregate: agg,
      match: match,
      events: events,
      homeLineup: home,
      awayLineup: away,
      homeStats: homeStats,
      awayStats: awayStats,
      homeForm: _formFor(json, fallback.home.id),
      awayForm: _formFor(json, fallback.away.id),
      meetings: _meetingsFor(json, fallback),
    );
  }

  /// Goal lines under a team name, e.g. "Okoro 12', 63' (pen)".
  List<String> scorersFor(String teamId) {
    final order = <String>[];
    final byPlayer = <String, List<String>>{};
    for (final e in events) {
      if (e.kind != EventKind.goal || e.teamId != teamId) continue;
      final who = e.player.isEmpty ? 'Goal' : e.player.split(' ').last;
      final tag = e.penalty ? ' (pen)' : (e.ownGoal ? ' (og)' : '');
      if (!byPlayer.containsKey(who)) order.add(who);
      byPlayer.putIfAbsent(who, () => []).add('${e.clock}$tag');
    }
    return [for (final w in order) '$w ${byPlayer[w]!.join(', ')}'];
  }
}

/// Where each starter stands on the pitch. [top] = this team plays the top half.
/// How far up the pitch a position like "G", "CD-L", "DM" or "AM-R" plays.
double _depth(String pos) {
  final a = pos.toUpperCase().split('-').first;
  if (a == 'G' || a == 'GK') return 0;
  if (a == 'CD' || a == 'CB' || a == 'D' || a == 'SW') return 1;
  // Wide defenders move up first when there is only a back three.
  if (a.endsWith('WB')) return 1.6;
  if (a.endsWith('B')) return 1.1;
  if (a == 'DM') return 2;
  if (a == 'AM') return 4;
  if (a.endsWith('M')) return 3;
  return 5;
}

/// Left (negative) to right (positive) from the team's own point of view.
int _side(String pos) {
  final parts = pos.toUpperCase().split('-');
  if (parts.length > 1) {
    return parts[1] == 'L' ? -1 : (parts[1] == 'R' ? 1 : 0);
  }
  if (parts.first.startsWith('L')) return -2;
  if (parts.first.startsWith('R')) return 2;
  return 0;
}

List<PitchSpot> layoutLineup(Lineup l, {required bool top}) {
  final s = [...l.starters];
  if (s.isEmpty) return [];
  final ordered = s.every((p) => p.place > 0);
  if (ordered) s.sort((a, b) => a.place.compareTo(b.place));

  final counts = l.formation
      .split('-')
      .map((e) => int.tryParse(e.trim()) ?? 0)
      .where((n) => n > 0)
      .toList();
  final total = counts.fold<int>(0, (a, b) => a + b);

  final lines = <List<LineupPlayer>>[];
  // The feed's place numbers do not run line by line, so the lines are built
  // from each player's position and then cut to the formation.
  final known = s.every((p) => p.pos.isNotEmpty);
  if (known && counts.isNotEmpty && total == s.length - 1) {
    final byDepth = [...s]..sort((a, b) => _depth(a.pos).compareTo(_depth(b.pos)));
    lines.add([byDepth.first]);
    var i = 1;
    for (final c in counts) {
      // Home attacks down the screen, so its right side is on the left.
      lines.add(byDepth.sublist(i, i + c)
        ..sort((a, b) => top
            ? _side(b.pos).compareTo(_side(a.pos))
            : _side(a.pos).compareTo(_side(b.pos))));
      i += c;
    }
  } else if (ordered && counts.isNotEmpty && total == s.length - 1) {
    lines.add([s.first]);
    var i = 1;
    for (final c in counts) {
      lines.add(s.sublist(i, i + c));
      i += c;
    }
  } else {
    final gk = <LineupPlayer>[];
    final def = <LineupPlayer>[];
    final mid = <LineupPlayer>[];
    final fwd = <LineupPlayer>[];
    for (final p in s) {
      final a = p.pos.toUpperCase();
      if (a == 'G' || a == 'GK') {
        gk.add(p);
      } else if (a.endsWith('M')) {
        mid.add(p);
      } else if (a.contains('B') || a.startsWith('CD') || a == 'SW') {
        def.add(p);
      } else {
        fwd.add(p);
      }
    }
    for (final g in [gk, def, mid, fwd]) {
      if (g.isNotEmpty) lines.add(g);
    }
  }

  final spots = <PitchSpot>[];
  final outfield = lines.length - 1;
  for (var i = 0; i < lines.length; i++) {
    double yTop;
    if (i == 0) {
      yTop = 6;
    } else if (outfield <= 1) {
      yTop = 30;
    } else {
      yTop = 17 + (i - 1) * (43 - 17) / (outfield - 1);
    }
    final y = top ? yTop : 100 - yTop;
    final row = lines[i];
    for (var j = 0; j < row.length; j++) {
      final x = row.length == 1 ? 50.0 : 14 + j * 72 / (row.length - 1);
      spots.add(PitchSpot(row[j], x, y));
    }
  }
  return spots;
}

/// Minutes played so far (used to know how far the pulse bars reach).
int elapsedMinutes(MatchItem m) {
  if (m.isFinished) return 90;
  if (m.isHalfTime) return 45;
  if (m.isLive) {
    final r = RegExp(r"(\d+)\s*'?\s*(?:\+\s*(\d+))?").firstMatch(m.clock);
    if (r != null) {
      final base = int.tryParse(r.group(1) ?? '') ?? 1;
      final extra = int.tryParse(r.group(2) ?? '') ?? 0;
      return math.min(90, base + extra);
    }
    return 1;
  }
  return 0;
}

int _c90(int m) => m < 1 ? 1 : (m > 90 ? 90 : m);

class GoalMark {
  final int minute;
  final bool home;
  const GoalMark(this.minute, this.home);
}

/// The "match pulse": how busy each minute was for each side, built from the
/// key events (goals count most, then cards, then substitutions).
class PulseData {
  final List<double> home; // 90 values, 0..1
  final List<double> away;
  final List<GoalMark> goals;
  final int elapsed;
  const PulseData(this.home, this.away, this.goals, this.elapsed);
}

PulseData computePulse(MatchDetail d) {
  final elapsed = elapsedMinutes(d.match);
  final home = List<double>.filled(90, 0);
  final away = List<double>.filled(90, 0);
  final goals = <GoalMark>[];
  for (final e in d.events) {
    final isHome = e.teamId == d.match.home.id;
    final isAway = e.teamId == d.match.away.id;
    if (!isHome && !isAway) continue;
    double w;
    switch (e.kind) {
      case EventKind.goal:
        w = 1.0;
        goals.add(GoalMark(_c90(e.minute), isHome));
      case EventKind.red:
        w = 0.8;
      case EventKind.yellow:
        w = 0.4;
      case EventKind.sub:
        w = 0.15;
      default:
        w = 0.25;
    }
    final c = _c90(e.minute) - 1;
    final target = isHome ? home : away;
    for (var i = 0; i < 90; i++) {
      final dist = (i - c).toDouble();
      target[i] += w * math.exp(-(dist * dist) / 18);
    }
  }
  for (var i = 0; i < 90; i++) {
    home[i] = math.min(1.0, home[i]);
    away[i] = math.min(1.0, away[i]);
  }
  return PulseData(home, away, goals, elapsed);
}
