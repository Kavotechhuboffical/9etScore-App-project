import 'package:flutter_test/flutter_test.dart';
import 'package:getscore/models.dart';
import 'package:getscore/reminder_plan.dart';

MatchItem match(String id, String home, String away, DateTime kickoff,
    {String state = 'pre'}) {
  return MatchItem(
    id: id,
    home: Team(home, 'Home $home', null),
    away: Team(away, 'Away $away', null),
    homeScore: null,
    awayScore: null,
    state: state,
    detail: '',
    clock: '',
    kickoff: kickoff,
    leagueCode: 'eng.1',
  );
}

void main() {
  final now = DateTime(2026, 12, 6, 12, 0);

  test('reminds 15 minutes before a followed team plays', () {
    final plans = planReminders(
      [match('1', 'a', 'b', DateTime(2026, 12, 6, 17, 30))],
      {'a'},
      now,
      leagueName: (_) => 'Premier League',
    );
    expect(plans.length, 1);
    expect(plans.first.at, DateTime(2026, 12, 6, 17, 15));
    expect(plans.first.title, 'Home a vs Away b');
    expect(plans.first.body, 'Kicks off at 17:30 · Premier League');
  });

  test('ignores teams that are not followed, live and finished matches', () {
    final plans = planReminders([
      match('1', 'x', 'y', DateTime(2026, 12, 6, 17, 30)),
      match('2', 'a', 'b', DateTime(2026, 12, 6, 17, 30), state: 'in'),
      match('3', 'a', 'b', DateTime(2026, 12, 6, 9, 30), state: 'post'),
    ], {'a'}, now);
    expect(plans, isEmpty);
  });

  test('nothing is planned when no team is followed', () {
    final plans = planReminders(
        [match('1', 'a', 'b', DateTime(2026, 12, 6, 17, 30))], {}, now);
    expect(plans, isEmpty);
  });

  test('kick-off closer than 15 minutes still gets a reminder soon', () {
    final plans = planReminders(
        [match('1', 'a', 'b', DateTime(2026, 12, 6, 12, 10))], {'a'}, now);
    expect(plans.length, 1);
    expect(plans.first.at.isAfter(now), isTrue);
    expect(plans.first.at.isBefore(DateTime(2026, 12, 6, 12, 1)), isTrue);
  });

  test('kick-off in under a minute is skipped, duplicates are removed', () {
    final plans = planReminders([
      match('1', 'a', 'b', DateTime(2026, 12, 6, 12, 0, 30)),
      match('2', 'a', 'c', DateTime(2026, 12, 6, 18, 0)),
      match('2', 'a', 'c', DateTime(2026, 12, 6, 18, 0)),
    ], {'a'}, now);
    expect(plans.length, 1);
    expect(plans.first.id, 2);
  });
}
