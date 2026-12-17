import 'models.dart';

/// The table as it would be if every live match ended with its score now.
/// Zone notes belong to the position, so they do not travel with a team.
List<StandingRow> liveTable(List<StandingRow> rows, List<MatchItem> matches) {
  final extra = <String, List<int>>{}; // team id -> [scored, conceded]
  for (final m in matches.where((m) => m.isLive)) {
    final h = int.tryParse('${m.homeScore}') ?? 0;
    final a = int.tryParse('${m.awayScore}') ?? 0;
    extra[m.home.id] = [h, a];
    extra[m.away.id] = [a, h];
  }
  if (!rows.any((r) => extra.containsKey(r.team.id))) return rows;

  final out = <StandingRow>[];
  for (final group in {for (final r in rows) r.group}) {
    final old = [for (final r in rows) if (r.group == group) r];
    final next = [
      for (final r in old) _add(r, extra[r.team.id]),
    ]..sort((x, y) {
        var c = y.points.compareTo(x.points);
        if (c == 0) c = y.goalDiff.compareTo(x.goalDiff);
        if (c == 0) c = y.goalsFor.compareTo(x.goalsFor);
        return c != 0 ? c : x.rank.compareTo(y.rank);
      });
    for (var i = 0; i < next.length; i++) {
      out.add(_copy(next[i], rank: old[i].rank, note: old[i].note));
    }
  }
  return out;
}

StandingRow _add(StandingRow r, List<int>? s) {
  if (s == null) return r;
  final win = s[0] > s[1], draw = s[0] == s[1];
  return StandingRow(
    rank: r.rank,
    team: r.team,
    played: r.played + 1,
    won: r.won + (win ? 1 : 0),
    drawn: r.drawn + (draw ? 1 : 0),
    lost: r.lost + (!win && !draw ? 1 : 0),
    goalDiff: r.goalDiff + s[0] - s[1],
    points: r.points + (win ? 3 : draw ? 1 : 0),
    goalsFor: r.goalsFor + s[0],
    goalsAgainst: r.goalsAgainst + s[1],
    note: r.note,
    group: r.group,
  );
}

StandingRow _copy(StandingRow r, {required int rank, String? note}) =>
    StandingRow(
      rank: rank,
      team: r.team,
      played: r.played,
      won: r.won,
      drawn: r.drawn,
      lost: r.lost,
      goalDiff: r.goalDiff,
      points: r.points,
      goalsFor: r.goalsFor,
      goalsAgainst: r.goalsAgainst,
      note: note,
      group: r.group,
    );
