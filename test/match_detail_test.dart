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

  test('reads recent form for each team', () {
    Map<String, dynamic> game(String result, String score) => {
          'gameResult': result,
          'score': score,
          'atVs': 'vs',
          'gameDate': '2026-11-2${result == 'W' ? 1 : 2}T15:00:00Z',
          'leagueName': 'Premier League',
          'opponent': {'displayName': 'Rivals FC', 'logo': 'https://x/y.png'},
        };
    final detail = MatchDetail.fromEspn({
      'boxscore': {
        'form': [
          {
            'team': {'id': '10'},
            'events': [game('W', '2-0'), game('L', '0-1')],
          },
          {
            'team': {'id': '20'},
            'events': [game('D', '1-1')],
          },
        ],
      },
    }, match);
    expect(detail.homeForm.length, 2);
    expect(detail.homeForm.first.result, 'L'); // newest first
    expect(detail.homeForm.first.score, '0 - 1');
    expect(detail.awayForm.single.result, 'D');
    expect(detail.hasForm, true);
  });
}
