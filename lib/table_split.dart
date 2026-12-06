import 'models.dart';

/// Builds a Home-only or Away-only table from finished matches.
/// Only teams that are in [base] are counted. Ranks restart inside each group.
/// Zone notes are dropped because they only make sense for the full table.
List<StandingRow> splitTable(
  List<StandingRow> base,
  List<MatchItem> matches, {
  required bool home,
}) {
  final teams = {for (final r in base) r.team.id: r};
  final played = <String, int>{};
  final won = <String, int>{};
  final drawn = <String, int>{};
  final lost = <String, int>{};
  final gf = <String, int>{};
  final ga = <String, int>{};

  for (final m in matches) {
    if (!m.isFinished) continue;
    final h = int.tryParse(m.homeScore ?? '');
    final a = int.tryParse(m.awayScore ?? '');
    if (h == null || a == null) continue;
    final side = home ? m.home : m.away;
    final mine = home ? h : a;
    final theirs = home ? a : h;
    final id = side.id;
    if (!teams.containsKey(id)) continue;
    played[id] = (played[id] ?? 0) + 1;
    gf[id] = (gf[id] ?? 0) + mine;
    ga[id] = (ga[id] ?? 0) + theirs;
    if (mine > theirs) {
      won[id] = (won[id] ?? 0) + 1;
    } else if (mine == theirs) {
      drawn[id] = (drawn[id] ?? 0) + 1;
    } else {
      lost[id] = (lost[id] ?? 0) + 1;
    }
  }

  final built = <StandingRow>[];
  for (final r in base) {
    final id = r.team.id;
    final w = won[id] ?? 0;
    final d = drawn[id] ?? 0;
    built.add(StandingRow(
      rank: 0,
      team: r.team,
      played: played[id] ?? 0,
      won: w,
      drawn: d,
      lost: lost[id] ?? 0,
      goalDiff: (gf[id] ?? 0) - (ga[id] ?? 0),
      points: w * 3 + d,
      goalsFor: gf[id] ?? 0,
      goalsAgainst: ga[id] ?? 0,
      group: r.group,
    ));
  }

  // Keep group order as in the base table, sort each group on its own.
  final order = <String?>[];
  for (final r in base) {
    if (!order.contains(r.group)) order.add(r.group);
  }
  final out = <StandingRow>[];
  for (final g in order) {
    final part = built.where((r) => r.group == g).toList()
      ..sort((x, y) {
        final p = y.points.compareTo(x.points);
        if (p != 0) return p;
        final gd = y.goalDiff.compareTo(x.goalDiff);
        if (gd != 0) return gd;
        final f = y.goalsFor.compareTo(x.goalsFor);
        if (f != 0) return f;
        return x.team.name.compareTo(y.team.name);
      });
    for (var i = 0; i < part.length; i++) {
      final r = part[i];
      out.add(StandingRow(
        rank: i + 1,
        team: r.team,
        played: r.played,
        won: r.won,
        drawn: r.drawn,
        lost: r.lost,
        goalDiff: r.goalDiff,
        points: r.points,
        goalsFor: r.goalsFor,
        goalsAgainst: r.goalsAgainst,
        group: r.group,
      ));
    }
  }
  return out;
}
