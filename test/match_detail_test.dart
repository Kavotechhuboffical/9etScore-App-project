import 'package:flutter_test/flutter_test.dart';
import 'package:getscore/match_detail.dart';
import 'package:getscore/models.dart';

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

  test('reads recent form from lastFiveGames', () {
    final detail = MatchDetail.fromEspn({
      'lastFiveGames': [
        {
          'team': {'id': '10'},
          'events': [
            {
              'gameResult': 'W',
              'score': '2-0',
              'atVs': 'vs',
              'gameDate': '2026-11-21T15:00:00Z',
              'opponent': {'displayName': 'Rivals FC'},
            },
          ],
        },
      ],
    }, match);
    expect(detail.homeForm.single.score, '2 - 0');
    expect(detail.hasFormTab, true);
  });

  test('reads last meetings and counts wins for each side', () {
    Map<String, dynamic> game(String at, String home, String away, String date) =>
        {
          'atVs': at,
          'homeTeamScore': home,
          'awayTeamScore': away,
          'gameDate': date,
          'opponent': {'id': '20', 'displayName': 'Away FC'},
        };
    final detail = MatchDetail.fromEspn({
      'headToHeadGames': [
        {
          'team': {'id': '10'},
          'events': [
            game('vs', '2', '0', '2026-03-01T15:00:00Z'), // Home FC won
            game('@', '1', '1', '2026-01-01T15:00:00Z'), // draw
            game('@', '3', '0', '2025-10-01T15:00:00Z'), // Away FC won at home
          ],
        },
      ],
    }, match);
    expect(detail.hasMeetings, true);
    expect(detail.hasFormTab, true);
    expect(detail.meetings.length, 3);
    expect(detail.meetings.first.scoreText, '2 - 0'); // newest first
    expect(detail.homeWins, 1);
    expect(detail.draws, 1);
    expect(detail.awayWins, 1);
    expect(detail.meetings.last.homeName, 'Away FC');
  });

  test('reads last meetings from seasonseries when there is no headToHeadGames', () {
    Map<String, dynamic> game(String id, String date, String homeId, int hg,
            String awayId, int ag) =>
        {
          'id': id,
          'date': date,
          'competitors': [
            {
              'homeAway': 'home',
              'team': {'id': homeId},
              'score': {'value': hg.toDouble(), 'displayValue': '$hg'},
            },
            {
              'homeAway': 'away',
              'team': {'id': awayId},
              'score': '$ag',
            },
          ],
        };
    final detail = MatchDetail.fromEspn({
      'seasonseries': [
        {
          'type': 'head-to-head',
          'events': [
            game('1', '2026-03-01T20:00Z', '10', 2, '20', 1), // home side won
            game('2', '2026-09-01T20:00Z', '20', 3, '10', 3), // draw
            game('3', '2026-11-01T20:00Z', '20', 2, '10', 0), // away side won
            game('4', '2026-11-05T20:00Z', '77', 1, '88', 0), // other teams: skipped
          ],
        },
      ],
    }, match);
    expect(detail.meetings.length, 3);
    expect(detail.meetings.first.scoreText, '2 - 0'); // newest first
    expect(detail.meetings.first.homeName, 'Away FC');
    expect(detail.meetings.first.outcome, -1);
    expect(detail.meetings.last.outcome, 1);
    expect(detail.meetings.last.scoreText, '2 - 1');
    expect(detail.homeWins, 1);
    expect(detail.draws, 1);
    expect(detail.awayWins, 1);
  });
}
