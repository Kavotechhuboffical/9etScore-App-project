import 'package:flutter_test/flutter_test.dart';
import 'package:fulltime/match_detail.dart';
import 'package:fulltime/models.dart';

void main() {
  const home = Team('10', 'Home FC', null);
  const away = Team('20', 'Away FC', null);
  final match = MatchItem(
    id: '1',
    home: home,
    away: away,
    homeScore: '1',
    awayScore: '0',
    state: 'post',
    detail: 'FT',
    clock: "90'",
    kickoff: DateTime(2026, 12, 5, 15),
    leagueCode: 'eng.1',
  );

  test('reads goals and cards from key events', () {
    final detail = MatchDetail.fromEspn({
      'keyEvents': [
        {
          'type': {'text': 'Goal'},
          'scoringPlay': true,
          'clock': {'displayValue': "12'"},
          'team': {'id': '10'},
          'participants': [
            {
              'athlete': {'displayName': 'Ada Okoro'}
            }
          ],
        },
        {
          'type': {'text': 'Yellow Card'},
          'clock': {'displayValue': "30'"},
          'team': {'id': '20'},
        },
        {
          'type': {'text': 'Kickoff'},
          'clock': {'displayValue': "0'"},
        },
      ],
    }, match);
    expect(detail.events.length, 2);
    expect(detail.events.first.kind, EventKind.goal);
    expect(detail.events.first.minute, 12);
    expect(detail.events.last.kind, EventKind.yellow);
    expect(detail.scorersFor('10'), ["Okoro 12'"]);
  });

  test('lays out a 4-3-3 lineup with eleven spots', () {
    final starters = [
      for (var i = 1; i <= 11; i++) LineupPlayer('Player $i', '$i', '', i),
    ];
    final spots = layoutLineup(Lineup('4-3-3', starters, const []), top: true);
    expect(spots.length, 11);
    expect(spots.first.y, 6);
  });
}
