import 'package:flutter_test/flutter_test.dart';
import 'package:fulltime/models.dart';
import 'package:fulltime/widget_sync.dart';

MatchItem _m(String id, String home, String away, String state,
    {String? h, String? a, String clock = '', DateTime? at, String detail = ''}) {
  return MatchItem(
    id: id,
    home: Team('h$id', home, null),
    away: Team('a$id', away, null),
    homeScore: h,
    awayScore: a,
    state: state,
    detail: detail,
    clock: clock,
    kickoff: at ?? DateTime(2026, 12, 6, 20, 45),
    leagueCode: 'eng.1',
  );
}

void main() {
  final now = DateTime(2026, 12, 6, 12, 0);

  test('followed teams come first, live before upcoming', () {
    final out = buildWidgetLines([
      _m('1', 'Aston', 'Brent', 'pre'),
      _m('2', 'Cardiff', 'Derby', 'in', h: '1', a: '0', clock: "67'", detail: "67'"),
      _m('3', 'Everton', 'Fulham', 'in', h: '0', a: '0', clock: "10'", detail: "10'"),
    ], {'h2', 'a1'}, now);
    expect(out.title, 'My teams');
    expect(out.lines.length, 2);
    expect(out.lines.first, "67'  Cardiff 1-0 Derby");
    expect(out.lines.last, '20:45  Aston v Brent');
  });

  test('no followed teams: shows live matches, at most three lines', () {
    final out = buildWidgetLines([
      for (var i = 0; i < 5; i++)
        _m('$i', 'T$i', 'U$i', 'in', h: '0', a: '0', clock: "5'", detail: "5'"),
    ], {}, now);
    expect(out.title, 'Live now');
    expect(out.lines.length, 3);
  });

  test('nothing to show gives no lines', () {
    final out = buildWidgetLines([], {'x'}, now);
    expect(out.lines, isEmpty);
  });
}
