import 'package:flutter_test/flutter_test.dart';
import 'package:fulltime/team_data.dart';

Map<String, dynamic> _event(String id, String date, String state, String h,
    String a, Object? hs, Object? as) {
  return {
    'id': id,
    'date': date,
    'competitions': [
      {
        'status': {
          'type': {'state': state, 'shortDetail': state == 'post' ? 'FT' : ''},
        },
        'competitors': [
          {
            'homeAway': 'home',
            'score': hs,
            'team': {'id': h, 'displayName': 'Team $h'},
          },
          {
            'homeAway': 'away',
            'score': as,
            'team': {'id': a, 'displayName': 'Team $a'},
          },
        ],
      },
    ],
  };
}

void main() {
  test('splits upcoming and results and reads object scores', () {
    final s = parseTeamSchedule({
      'team': {'id': '1', 'displayName': 'Team 1'},
      'events': [
        _event('a', '2026-11-01T15:00Z', 'post', '1', '2',
            {'value': 2.0, 'displayValue': '2'}, {'value': 1.0, 'displayValue': '1'}),
        _event('b', '2026-11-08T15:00Z', 'post', '3', '1', '0', '0'),
        _event('c', '2026-12-20T15:00Z', 'pre', '1', '4', null, null),
        _event('d', '2026-12-10T15:00Z', 'pre', '5', '1', null, null),
      ],
    }, 'eng.1');
    expect(s.name, 'Team 1');
    expect(s.results.map((m) => m.id), ['b', 'a']);
    expect(s.upcoming.map((m) => m.id), ['d', 'c']);
    expect(s.results.last.homeScore, '2');
  });

  test('resultLetter looks at the team, not the home side', () {
    final s = parseTeamSchedule({
      'events': [
        _event('a', '2026-11-01T15:00Z', 'post', '1', '2', '2', '1'),
        _event('b', '2026-11-08T15:00Z', 'post', '3', '1', '0', '0'),
        _event('c', '2026-11-15T15:00Z', 'post', '4', '1', '3', '1'),
      ],
    }, 'eng.1');
    final byId = {for (final m in s.results) m.id: m};
    expect(resultLetter(byId['a']!, '1'), 'W');
    expect(resultLetter(byId['b']!, '1'), 'D');
    expect(resultLetter(byId['c']!, '1'), 'L');
    expect(resultLetter(byId['c']!, '99'), isNull);
  });

  test('skips events it cannot read', () {
    final s = parseTeamSchedule({
      'events': [
        {'id': 'x'},
        'junk',
      ],
    }, 'eng.1');
    expect(s.isEmpty, isTrue);
  });

  test('an odd match or odd feed shape never breaks the page', () {
    final s = parseTeamSchedule({
      'team': 'not a map',
      'events': [
        {'id': 'bad', 'competitions': 'oops'},
        _event('a', '2026-11-01T15:00Z', 'post', '1', '2', '2', '1'),
        _event('b', '2026-12-06T17:30Z', 'pre', '1', '4', null, null),
      ],
    }, 'eng.1');
    expect(s.results.map((m) => m.id), ['a']);
    expect(s.upcoming.map((m) => m.id), ['b']);
    final empty = parseTeamSchedule({'events': 'oops'}, 'eng.1');
    expect(empty.isEmpty, isTrue);
  });

  test('mergeSchedules joins results and fixtures without repeats', () {
    final results = parseTeamSchedule({
      'events': [_event('a', '2026-11-01T15:00Z', 'post', '1', '2', '2', '1')],
    }, 'eng.1');
    final fixtures = parseTeamSchedule({
      'events': [
        _event('b', '2026-12-20T15:00Z', 'pre', '1', '4', null, null),
        _event('a', '2026-11-01T15:00Z', 'post', '1', '2', '2', '1'),
      ],
    }, 'eng.1');
    final s = mergeSchedules(results, fixtures);
    expect(s.results.map((m) => m.id), ['a']);
    expect(s.upcoming.map((m) => m.id), ['b']);
    expect(mergeSchedules(null, null).isEmpty, isTrue);
  });
}
