import 'package:flutter_test/flutter_test.dart';
import 'package:getscore/models.dart';

void main() {
  test('parses a live ESPN event', () {
    final m = MatchItem.fromEspn({
      'id': '1',
      'date': '2026-12-03T19:45Z',
      'status': {
        'displayClock': "67'",
        'type': {'state': 'in', 'shortDetail': "67'"},
      },
      'competitions': [
        {
          'competitors': [
            {
              'homeAway': 'home',
              'score': '2',
              'team': {'id': '10', 'displayName': 'Home FC', 'logo': 'h.png'},
            },
            {
              'homeAway': 'away',
              'score': '1',
              'team': {'id': '20', 'displayName': 'Away FC', 'logo': 'a.png'},
            },
          ],
        }
      ],
    }, 'eng.1');
    expect(m.isLive, isTrue);
    expect(m.statusLabel, "67'");
    expect(m.scoreLabel, '2 - 1');
    expect(m.home.name, 'Home FC');
    expect(m.leagueCode, 'eng.1');
  });

  test('parses an ESPN standings entry', () {
    final r = StandingRow.fromEspn({
      'team': {
        'id': '10',
        'displayName': 'Home FC',
        'logos': [
          {'href': 'h.png'}
        ],
      },
      'note': {'description': 'Champions League'},
      'stats': [
        {'name': 'rank', 'value': 1},
        {'name': 'gamesPlayed', 'value': 12},
        {'name': 'wins', 'value': 9},
        {'name': 'ties', 'value': 3},
        {'name': 'losses', 'value': 0},
        {'name': 'pointDifferential', 'value': 12},
        {'name': 'points', 'value': 30},
      ],
    }, 1);
    expect(r.points, 30);
    expect(r.played, 12);
    expect(r.team.logo, 'h.png');
    expect(r.note, 'Champions League');
  });
}
