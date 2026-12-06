import 'models.dart';

/// One kick-off reminder to schedule.
class ReminderPlan {
  /// Same match always gives the same id, so a match is never scheduled twice.
  final int id;
  final DateTime at;
  final String title;
  final String body;
  const ReminderPlan(this.id, this.at, this.title, this.body);
}

/// How long before kick-off the reminder arrives.
const Duration reminderLead = Duration(minutes: 15);

/// Most reminders kept on the phone at once.
const int maxReminders = 30;

String _hm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Works out which reminders to schedule: matches not started yet that have a
/// followed team, 15 minutes before kick-off (or in a few seconds when kick-off
/// is closer than that but still ahead). Pure, so it is easy to test.
List<ReminderPlan> planReminders(
  List<MatchItem> matches,
  Set<String> followed,
  DateTime now, {
  String Function(String leagueCode)? leagueName,
}) {
  if (followed.isEmpty) return const [];
  final seen = <String>{};
  final plans = <ReminderPlan>[];
  for (final m in matches) {
    if (!m.notStarted) continue;
    if (!followed.contains(m.home.id) && !followed.contains(m.away.id)) continue;
    if (!seen.add(m.id)) continue;
    // Too late to be useful.
    if (!m.kickoff.isAfter(now.add(const Duration(minutes: 1)))) continue;
    var at = m.kickoff.subtract(reminderLead);
    final soonest = now.add(const Duration(seconds: 10));
    if (at.isBefore(soonest)) at = soonest;
    final league = leagueName?.call(m.leagueCode) ?? '';
    final body = league.isEmpty || league == 'Football'
        ? 'Kicks off at ${_hm(m.kickoff)}'
        : 'Kicks off at ${_hm(m.kickoff)} · $league';
    final id = (int.tryParse(m.id) ?? m.id.hashCode) & 0x7fffffff;
    plans.add(ReminderPlan(id, at, '${m.home.name} vs ${m.away.name}', body));
  }
  plans.sort((a, b) => a.at.compareTo(b.at));
  return plans.length > maxReminders ? plans.sublist(0, maxReminders) : plans;
}
