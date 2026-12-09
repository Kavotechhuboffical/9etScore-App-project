import 'package:flutter_test/flutter_test.dart';
import 'package:getscore/tips.dart';

void main() {
  test('reads a tips answer', () {
    final d = TipsData.fromJson({
      'today': {'day': '2026-12-09', 'published': true},
      'record': {
        'safe': {'won': 3, 'lost': 1},
        'bold': {'won': 0, 'lost': 0},
      },
      'tips': [
        {
          'id': '1',
          'kick': 1796866200000,
          'day': '2026-12-09',
          'leagueName': '',
          'home': {'id': '7', 'name': 'Real Espana', 'logo': null},
          'away': {'id': '8', 'name': 'Olimpia', 'logo': 'https://x/y.png'},
          'market': 'over15',
          'tier': 'safe',
          'label': 'Over 1.5 goals',
          'strength': 'good',
          'passed': 2,
          'total': 2,
          'status': 'pending',
          'score': null,
          'reasons': [
            {'ok': true, 'title': 'Busy', 'text': 'Five of five.'}
          ],
          'goals': {
            'home': [3, 3, 5, 3, 2],
            'away': [3, 2, 2, 8, 3]
          },
        }
      ],
    });
    expect(d.published, true);
    expect(d.enabled, true);
    expect(d.safe.won, 3);
    expect(d.tips.length, 1);
    final t = d.tips.first;
    expect(t.home.logo, isNull);
    expect(t.away.logo, 'https://x/y.png');
    expect(t.hasScore, false);
    expect(t.reasons!.length, 1);
    expect(t.goalsHome, [3, 3, 5, 3, 2]);
  });

  test('empty answer does not crash', () {
    final d = TipsData.fromJson({});
    expect(d.tips, isEmpty);
    expect(d.published, false);
  });
}
