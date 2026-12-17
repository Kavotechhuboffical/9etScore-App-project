import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'push.dart';
import 'services.dart';

/// The switches on the Notifications screen (settings key -> server alert).
/// "End of Half" is called half_time in the app and end_of_half on the server.
/// Kick-off reminders are NOT here: they are still scheduled on the phone, so
/// subscribing to the server's reminder would send everyone two.
const pushAlertKeys = <String, String>{
  'match_start': 'match_start',
  'match_end': 'match_end',
  'goal': 'goal',
  'lineups': 'lineups',
  'half_time': 'end_of_half',
  'red_card': 'red_card',
  'yellow_card': 'yellow_card',
};

/// Every topic this phone should be subscribed to right now.
///  - t_<teamId> for each followed team (a message needs the team AND the alert)
///  - a_<alert> for each alert that is on, only while "Match alerts" is on
///  - "system" while System notifications is on (announcements from the owner)
///  - "test" only for the hidden test switch
Set<String> computeTopics({
  required Iterable<String> teamIds,
  required bool Function(String key) notifOn,
  bool test = false,
}) {
  final out = <String>{};
  for (final id in teamIds) {
    out.add(teamTopic(id));
  }
  if (notifOn('match_alerts')) {
    pushAlertKeys.forEach((key, alert) {
      if (notifOn(key)) out.add(alertTopic(alert));
    });
  }
  // The Tips alert has its own switch, so it does not depend on Match alerts.
  if (notifOn(tipsAlertKey)) out.add(alertTopic(tipsAlertKey));
  if (notifOn('system')) out.add('system');
  if (test) out.add('test');
  return out;
}

/// Single matches with the bell on: match id -> when it was tapped (ms).
/// Entries older than 30 days are dropped at start.
final matchBells = ValueNotifier<Map<String, int>>({});
const _kBells = 'match_bells';

Future<void> toggleMatchBell(String id) async {
  final next = Map<String, int>.of(matchBells.value);
  if (next.remove(id) == null) {
    next[id] = DateTime.now().millisecondsSinceEpoch;
    unawaited(requestPushPermission());
  }
  matchBells.value = next;
  _check();
  try {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(
        _kBells, [for (final e in next.entries) '${e.key}|${e.value}']);
  } catch (_) {}
}

const _kAsked = 'push_asked';
const _kTest = 'push_test';

bool _test = false;
bool _asked = false;
bool _started = false;
String _last = '';

Set<String> _wanted() => computeTopics(
      teamIds: favorites.teams.keys,
      notifOn: settings.notifOn,
      test: _test,
    )..addAll(matchBells.value.keys.map((id) => 'm_$id'));

void _check({bool force = false}) {
  final wanted = _wanted();
  final key = (wanted.toList()..sort()).join(',');
  if (!force && key == _last) return;
  _last = key;
  // Android 13+ needs the person's yes before notifications can show. Ask
  // once, the first time they follow a team.
  if (!_asked && favorites.teams.isNotEmpty) {
    _asked = true;
    SharedPreferences.getInstance()
        .then((p) => p.setBool(_kAsked, true))
        .catchError((_) => true);
    unawaited(requestPushPermission());
  }
  unawaited(syncPushTopics(wanted));
}

/// Keeps the phone's subscriptions in step with followed teams and the
/// notification switches. Call once at start.
Future<void> startPushSync() async {
  if (_started) return;
  _started = true;
  try {
    final p = await SharedPreferences.getInstance();
    _asked = p.getBool(_kAsked) ?? false;
    _test = p.getBool(_kTest) ?? false;
    final old = DateTime.now()
        .subtract(const Duration(days: 30))
        .millisecondsSinceEpoch;
    matchBells.value = {
      for (final s in p.getStringList(_kBells) ?? const <String>[])
        if ((int.tryParse(s.split('|').last) ?? 0) > old)
          s.split('|').first: int.parse(s.split('|').last),
    };
  } catch (_) {}
  favorites.addListener(_check);
  settings.addListener(_check);
  _check(force: true);
}

/// Checks again (for example when the app comes back to the front).
void pushResync() {
  if (_started) _check(force: true);
}

/// Hidden test switch (long press on the Notifications title): joins or
/// leaves the "test" topic, so the owner can send himself a test message.
/// Gives a firm tap and no words.
Future<void> toggleTestTopic() async {
  _test = !_test;
  HapticFeedback.heavyImpact();
  try {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kTest, _test);
  } catch (_) {}
  _check(force: true);
}
