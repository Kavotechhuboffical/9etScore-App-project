import 'package:flutter_test/flutter_test.dart';
import 'package:getscore/models.dart';
import 'package:getscore/tips.dart';

MatchItem _match(String state, String home, String away,
    {String clock = "30'", String detail = "30'"}) {
  return MatchItem(
    id: '1',
    home: const Team('1', 'Sevilla', null),
    away: const Team('2', 'Malaga', null),
    homeScore: home,
    awayScore: away,
    state: state,
    detail: detail,
    clock: clock,
    kickoff: DateTime(2026, 12, 9, 15),
    leagueCode: 'esp.1',
  );
}

TipItem _tip(String id, String tier, String status, int day) {
  return TipItem.fromJson({
    'id': id,
    'kick': DateTime(2026, 12, day, 15).millisecondsSinceEpoch,
    'locked': DateTime(2026, 12, day, 9).millisecondsSinceEpoch,
    'day': '2026-12-0$day',
    'home': {'id': '1', 'name': 'A'},
    'away': {'id': '2', 'name': 'B'},
    'market': 'over15',
    'tier': tier,
    'label': 'Over 1.5 goals',
    'strength': 'good',
    'passed': 2,
    'total': 2,
    'status': status,
  });
}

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

  test('reads the lock time, and copes without it', () {
    expect(_tip('1', 'safe', 'won', 5).locked, DateTime(2026, 12, 5, 9));
    final t = TipItem.fromJson({
      'id': '2',
      'kick': 1796866200000,
      'home': {'id': '1', 'name': 'A'},
      'away': {'id': '2', 'name': 'B'},
    });
    expect(t.locked, isNull);
  });

  test('live minute is read from the clock', () {
    expect(liveMinute(_match('in', '0', '0', clock: "67'")), 67);
    expect(liveMinute(_match('in', '0', '0', clock: "45'+2'")), 47);
    expect(liveMinute(_match('in', '0', '0', clock: "45'", detail: 'HT')), 45);
  });

  test('no live look before kick-off, full time after', () {
    expect(liveTipFor('over15', _match('pre', '0', '0')), isNull);
    final ft = liveTipFor('over15', _match('post', '2', '1', detail: 'FT'))!;
    expect(ft.kind, TipLiveKind.fullTime);
    expect(ft.minute, 'FT');
  });

  test('over markets: on track, danger, reached', () {
    final early = liveTipFor('over15', _match('in', '0', '0'))!;
    expect(early.kind, TipLiveKind.onTrack);
    expect(early.note, '0 goals so far. Needs 2 more goals');
    final late = liveTipFor(
        'over15', _match('in', '1', '0', clock: "75'", detail: "75'"))!;
    expect(late.kind, TipLiveKind.danger);
    expect(late.note, '1 goal so far. Needs 1 more goal');
    expect(late.pill, 'In danger');
    final done = liveTipFor(
        'over15', _match('in', '1', '1', clock: "80'", detail: "80'"))!;
    expect(done.kind, TipLiveKind.onTrack);
    expect(done.note, 'Goal line reached');
    final bold = liveTipFor(
        'over25', _match('in', '1', '1', clock: "75'", detail: "75'"))!;
    expect(bold.kind, TipLiveKind.danger);
    expect(bold.note, '2 goals so far. Needs 1 more goal');
  });

  test('under 3.5 and both teams to score', () {
    expect(liveTipFor('under35', _match('in', '1', '1'))!.kind,
        TipLiveKind.onTrack);
    expect(liveTipFor('under35', _match('in', '2', '1'))!.kind,
        TipLiveKind.danger);
    expect(liveTipFor('under35', _match('in', '2', '2'))!.kind,
        TipLiveKind.lost);
    final one = liveTipFor(
        'btts', _match('in', '1', '0', clock: "80'", detail: "80'"))!;
    expect(one.kind, TipLiveKind.danger);
    expect(one.note, 'Malaga still to score');
    expect(liveTipFor('btts', _match('in', '1', '1'))!.note,
        'Both teams have scored');
  });

  test('double chance follows the side that must not lose', () {
    expect(liveTipFor('dc_home', _match('in', '0', '1'))!.kind,
        TipLiveKind.danger);
    expect(liveTipFor('dc_home', _match('in', '1', '1'))!.note,
        'Level right now');
    expect(liveTipFor('dc_away', _match('in', '0', '1'))!.note,
        'Ahead right now');
  });

  test('win, either team to win, under 2.5 and both teams to score: No', () {
    expect(liveTipFor('home_win', _match('in', '1', '0'))!.note,
        'Ahead right now');
    expect(liveTipFor('home_win', _match('in', '0', '1'))!.kind,
        TipLiveKind.danger);
    expect(liveTipFor('away_win', _match('in', '0', '1'))!.kind,
        TipLiveKind.onTrack);
    expect(liveTipFor('home_win', _match('in', '1', '1'))!.kind,
        TipLiveKind.onTrack);
    expect(
        liveTipFor('home_win',
                _match('in', '1', '1', clock: "80'", detail: "80'"))!
            .kind,
        TipLiveKind.danger);
    expect(liveTipFor('dc_12', _match('in', '2', '1'))!.kind,
        TipLiveKind.onTrack);
    expect(
        liveTipFor('dc_12', _match('in', '0', '0', clock: "85'", detail: "85'"))!
            .kind,
        TipLiveKind.danger);
    expect(liveTipFor('under25', _match('in', '1', '1'))!.kind,
        TipLiveKind.danger);
    expect(liveTipFor('under25', _match('in', '2', '1'))!.kind,
        TipLiveKind.lost);
    expect(liveTipFor('btts_no', _match('in', '1', '1'))!.kind,
        TipLiveKind.lost);
    expect(liveTipFor('btts_no', _match('in', '1', '0'))!.kind,
        TipLiveKind.onTrack);
  });

  test('track record counts, percent and streak', () {
    final tips = [
      _tip('1', 'safe', 'won', 9),
      _tip('2', 'safe', 'won', 8),
      _tip('3', 'safe', 'lost', 7),
      _tip('4', 'safe', 'won', 6),
      _tip('5', 'safe', 'void', 5),
      _tip('6', 'safe', 'pending', 9),
      _tip('7', 'bold', 'lost', 9),
    ];
    final safe = tipStats(tips, 'safe');
    expect(safe.won, 3);
    expect(safe.lost, 1);
    expect(safe.voided, 1);
    expect(safe.played, 4);
    expect(safe.percent, 75);
    expect(safe.streak, 2);
    expect(safe.settled.length, 4);
    final bold = tipStats(tips, 'bold');
    expect(bold.percent, 0);
    expect(bold.streak, 0);
    expect(tipStats(const <TipItem>[], 'safe').percent, isNull);
  });

  test('tip of the day: strongest Safe tip, only when there is a choice', () {
    TipItem t(String id, String tier, String strength, int passed, int day,
        {String dayText = '2026-12-09'}) {
      return TipItem.fromJson({
        'id': id,
        'kick': DateTime(2026, 12, day, 15).millisecondsSinceEpoch,
        'day': dayText,
        'home': {'id': '1', 'name': 'A'},
        'away': {'id': '2', 'name': 'B'},
        'market': 'over15',
        'tier': tier,
        'label': 'Over 1.5 goals',
        'strength': strength,
        'passed': passed,
        'total': 3,
        'status': 'pending',
      });
    }

    final tips = [
      t('1', 'safe', 'good', 2, 9),
      t('2', 'safe', 'strong', 3, 9),
      t('3', 'bold', 'strong', 3, 9),
      t('4', 'safe', 'strong', 3, 8, dayText: '2026-12-08'),
    ];
    expect(tipOfDay(tips, '2026-12-09')!.id, '2');
    // one Safe tip only: no choice, no gold ring
    expect(tipOfDay([tips[0], tips[2]], '2026-12-09'), isNull);
    expect(tipOfDay(const <TipItem>[], '2026-12-09'), isNull);
  });

  test('day text is yyyy-mm-dd', () {
    expect(tipDayText(DateTime(2026, 12, 9)), '2026-12-09');
    expect(tipDayText(DateTime(2026, 1, 31)), '2026-01-31');
  });
}
