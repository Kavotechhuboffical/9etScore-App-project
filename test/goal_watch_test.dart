import 'package:flutter_test/flutter_test.dart';
import 'package:fulltime/goal_watch.dart';
import 'package:fulltime/models.dart';

MatchItem live(String id, String hg, String ag, {String state = 'in'}) {
  return MatchItem(
    id: id,
    home: const Team('h', 'Home', null),
    away: const Team('a', 'Away', null),
    homeScore: hg,
    awayScore: ag,
    state: state,
    detail: "67'",
    clock: "67'",
    kickoff: DateTime(2026, 12, 6, 15),
    leagueCode: 'eng.1',
  );
}

void main() {
  final t0 = DateTime(2026, 12, 6, 16, 0);

  test('first sight of a match never shows a banner', () {
    final w = GoalWatch();
    final found = w.observe([live('1', '2', '1')], {'h'}, now: t0);
    expect(found, isEmpty);
    expect(w.current, isNull);
  });

  test('a goal by a followed team is reported once', () {
    final w = GoalWatch();
    w.observe([live('1', '0', '0')], {'h'}, now: t0);
    final found = w.observe([live('1', '1', '0')], {'h'},
        now: t0.add(const Duration(seconds: 30)));
    expect(found.length, 1);
    expect(found.first.scorer.id, 'h');
    expect(w.current, isNotNull);
    final again = w.observe([live('1', '1', '0')], {'h'},
        now: t0.add(const Duration(seconds: 60)));
    expect(again, isEmpty);
  });

  test('goals by teams that are not followed are ignored', () {
    final w = GoalWatch();
    w.observe([live('1', '0', '0')], {'zzz'}, now: t0);
    final found = w.observe([live('1', '0', '1')], {'zzz'},
        now: t0.add(const Duration(seconds: 30)));
    expect(found, isEmpty);
  });

  test('a long gap starts fresh, so old goals are not announced', () {
    final w = GoalWatch();
    w.observe([live('1', '0', '0')], {'a'}, now: t0);
    final found = w.observe([live('1', '0', '2')], {'a'},
        now: t0.add(const Duration(hours: 1)));
    expect(found, isEmpty);
  });

  test('waiting goals show one after another', () {
    final w = GoalWatch();
    w.observe([live('1', '0', '0')], {'h', 'a'}, now: t0);
    final found = w.observe([live('1', '1', '1')], {'h', 'a'},
        now: t0.add(const Duration(seconds: 30)));
    expect(found.length, 2);
    expect(w.current!.scorer.id, 'h');
    w.dismiss();
    expect(w.current!.scorer.id, 'a');
    w.dismiss();
    expect(w.current, isNull);
  });
}
