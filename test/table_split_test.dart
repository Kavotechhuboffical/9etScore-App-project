import 'package:flutter_test/flutter_test.dart';
import 'package:fulltime/models.dart';
import 'package:fulltime/table_split.dart';

MatchItem _m(String id, Team h, Team a, String hs, String as) => MatchItem(
      id: id,
      home: h,
      away: a,
      homeScore: hs,
      awayScore: as,
      state: 'post',
      detail: 'FT',
      clock: '',
      kickoff: DateTime(2026, 1, 1),
      leagueCode: 'eng.1',
    );

void main() {
  const a = Team('1', 'A', null);
  const b = Team('2', 'B', null);
  StandingRow row(Team t, int rank) => StandingRow(
      rank: rank,
      team: t,
      played: 0,
      won: 0,
      drawn: 0,
      lost: 0,
      goalDiff: 0,
      points: 0);

  test('home table counts only home games', () {
    final base = [row(a, 1), row(b, 2)];
    final games = [_m('x', a, b, '2', '0'), _m('y', b, a, '1', '1')];
    final home = splitTable(base, games, home: true);
    expect(home.first.team.id, '1');
    expect(home.first.points, 3);
    expect(home.last.points, 1);
    final away = splitTable(base, games, home: false);
    // A drew away at B (1 point); B lost its only away game (0 points).
    expect(away.first.team.id, '1');
    expect(away.first.points, 1);
    expect(away.first.rank, 1);
    expect(away.last.team.id, '2');
    expect(away.last.points, 0);
  });
}
