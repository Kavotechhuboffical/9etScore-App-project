import 'package:flutter_test/flutter_test.dart';
import 'package:getscore/match_detail.dart';
import 'package:getscore/match_insight.dart';
import 'package:getscore/models.dart';

FormGame _g(String result, String score) => FormGame(
      result: result,
      opponent: 'X',
      logo: null,
      score: score,
      date: null,
      competition: '',
      away: false,
    );

PastMeeting _p(int h, int a, int outcome) => PastMeeting(
      date: null,
      homeName: 'Real Betis',
      awayName: 'Como',
      homeScore: h,
      awayScore: a,
      outcome: outcome,
    );

MatchDetail _detail({
  List<FormGame> home = const [],
  List<FormGame> away = const [],
  List<PastMeeting> meetings = const [],
}) {
  final m = MatchItem(
    id: '1',
    home: const Team('1', 'Real Betis', null),
    away: const Team('2', 'Como', null),
    homeScore: null,
    awayScore: null,
    state: 'pre',
    detail: '',
    clock: '',
    kickoff: DateTime(2026, 12, 9, 18, 45),
    leagueCode: 'esp.1',
  );
  return MatchDetail(
    match: m,
    events: const [],
    homeLineup: null,
    awayLineup: null,
    homeStats: const {},
    awayStats: const {},
    homeForm: home,
    awayForm: away,
    meetings: meetings,
  );
}

void main() {
  test('counts results and goals in a team form', () {
    final f = summariseForm([
      _g('W', '3 - 2'),
      _g('W', '4 - 1'),
      _g('D', '2 - 2'),
      _g('W', '3 - 0'),
      _g('L', '1 - 2'),
    ]);
    expect(f.wins, 3);
    expect(f.draws, 1);
    expect(f.losses, 1);
    expect(f.points, 10);
    expect(f.scoredGames, 5);
    expect(f.avgGoals, 4.0);
    expect(f.over15, 5);
    expect(f.over25, 5);
    expect(f.btts, 4);
  });

  test('busy games, both score, better form and meetings', () {
    final d = _detail(
      home: [
        _g('W', '3 - 2'), _g('W', '4 - 1'), _g('D', '2 - 2'),
        _g('W', '3 - 0'), _g('L', '1 - 2'),
      ],
      away: [
        _g('L', '2 - 3'), _g('D', '1 - 1'), _g('L', '0 - 3'),
        _g('W', '2 - 1'), _g('L', '1 - 3'),
      ],
      meetings: [_p(2, 1, 1), _p(1, 1, 0), _p(0, 2, -1)],
    );
    final i = buildInsight(d);
    final titles = i.lines.map((l) => l.title).toList();
    expect(titles, contains('Goals look likely'));
    expect(titles, contains('Both teams scoring has been common'));
    expect(titles, contains('Real Betis is in better form'));
    expect(titles, contains('Earlier meetings'));
    final m = i.lines.firstWhere((l) => l.kind == InsightKind.meetings);
    expect(m.detail,
        'In the last 3 meetings Real Betis won 1, 1 was drawn and Como won 1. Those games averaged 2.3 goals.');
  });

  test('quiet games, close form', () {
    final quiet = [
      _g('D', '0 - 0'), _g('W', '1 - 0'), _g('L', '0 - 1'),
      _g('D', '1 - 1'), _g('W', '2 - 0'),
    ];
    final i = buildInsight(_detail(home: quiet, away: quiet));
    final titles = i.lines.map((l) => l.title).toList();
    expect(titles, contains('Few goals look likely'));
    expect(titles, contains('Form is close'));
    expect(titles, isNot(contains('Both teams scoring has been common')));
  });

  test('nothing to say without enough matches, and never names a winner', () {
    expect(buildInsight(_detail()).lines, isEmpty);
    expect(
        buildInsight(_detail(home: [_g('W', '1 - 0')], away: [_g('L', '0 - 1')]))
            .lines,
        isEmpty);
    final d = _detail(
      home: [_g('W', '3 - 0'), _g('W', '2 - 0'), _g('W', '1 - 0')],
      away: [_g('L', '0 - 3'), _g('L', '0 - 2'), _g('L', '0 - 1')],
    );
    final all = buildInsight(d).lines.map((l) => '${l.title} ${l.detail}').join(' ');
    expect(
        all.contains(RegExp(r'\b(will win|to win|bet|bets|betting|odds|stake)\b',
            caseSensitive: false)),
        isFalse);
  });
}
