import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'remote.dart';

/// Push notifications through Firebase (FCM). The SERVER builds and sends the
/// finished notifications (title, text, picture); the phone only has to be
/// subscribed to the right topics. Nothing here ever throws or shows an error.
///
/// To switch push off in a test build (for example while hunting a launch
/// crash) build with: --dart-define=PUSH=false
const bool kPushOn = bool.fromEnvironment('PUSH', defaultValue: true);

/// Topic of one followed team. [teamId] is the ESPN team id.
String teamTopic(String teamId) => 't_$teamId';

/// Topic of one alert type: match_reminder, match_start, match_end, goal,
/// lineups, end_of_half, red_card, yellow_card.
String alertTopic(String alert) => 'a_$alert';

/// The settings key and server alert of the Tips alert switch.
const String tipsAlertKey = 'tips';

/// What to subscribe to and what to drop, so the phone ends up on [wanted].
({Set<String> add, Set<String> remove}) topicDiff(
    Set<String> current, Set<String> wanted) {
  return (add: wanted.difference(current), remove: current.difference(wanted));
}

/// Messages that arrive while the app is closed. The system shows them by
/// itself (the server sends title and text), so there is nothing to do, but
/// Firebase wants this function to exist.
@pragma('vm:entry-point')
Future<void> pushBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
    await reportPush(message.data, 'received');
  } catch (_) {}
}

bool _started = false;
bool _ok = false;
const _kTopics = 'push_topics';

/// The channels the server names in its messages. Created here so the phone
/// lists them under the app's notification settings.
AndroidNotificationChannel _ch(String id, String name, String desc, String snd,
        [Importance imp = Importance.high]) =>
    AndroidNotificationChannel(id, name,
        description: desc,
        importance: imp,
        playSound: true,
        sound: RawResourceAndroidNotificationSound(snd));

/// Each channel has its own sound. A channel's sound is fixed once it is
/// created, so the sound set is versioned (_v2).
final _channels = <AndroidNotificationChannel>[
  _ch('goals_v2', 'Goals', 'A goal in one of your teams\' matches', 'snd_goal'),
  _ch('kickoff_v2', 'Kick-off', 'When a match starts', 'snd_kickoff'),
  _ch('halftime_v2', 'Half time', 'When the first half ends', 'snd_halftime'),
  _ch('fulltime_v2', 'Full time', 'When a match ends', 'snd_fulltime'),
  _ch('yellow_v2', 'Yellow cards', 'Yellow cards', 'snd_yellow'),
  _ch('red_v2', 'Red cards', 'Red cards', 'snd_red'),
  _ch('lineups_v2', 'Line-ups', 'Team news before the match', 'snd_lineups'),
  _ch('reminders_v2', 'Reminders', 'A reminder before your teams play',
      'snd_reminder'),
  _ch('tips_v2', 'Tips', 'Tips ready, new tips and tip results', 'snd_default'),
  _ch('general_v2', 'General', 'Other updates', 'snd_default'),
];

/// Starts Firebase, registers the background handler and creates the
/// channels. Safe to call more than once.
Future<void> initPush() async {
  if (_started || !kPushOn) return;
  _started = true;
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(pushBackgroundHandler);
    final android = FlutterLocalNotificationsPlugin()
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    for (final c in _channels) {
      await android?.createNotificationChannel(c);
    }
    _ok = true;
  } catch (e) {
    _ok = false;
    if (kDebugMode) debugPrint('push init failed: $e');
  }
}

/// Asks the phone for permission to show notifications (Android 13+).
/// True when allowed.
Future<bool> requestPushPermission() async {
  if (!kPushOn) return false;
  await initPush();
  if (!_ok) return false;
  try {
    final s = await FirebaseMessaging.instance.requestPermission();
    return s.authorizationStatus == AuthorizationStatus.authorized ||
        s.authorizationStatus == AuthorizationStatus.provisional;
  } catch (_) {
    return false;
  }
}

bool _syncing = false;
Set<String>? _queued;

/// Makes the phone's subscriptions match [wanted] exactly. Remembers what it
/// subscribed to, so each call only sends the difference. Calls that arrive
/// while one is running are merged into one follow-up run.
Future<void> syncPushTopics(Set<String> wanted) async {
  if (!kPushOn) return;
  if (_syncing) {
    _queued = wanted;
    return;
  }
  _syncing = true;
  try {
    await initPush();
    if (!_ok) return;
    var target = wanted;
    while (true) {
      final prefs = await SharedPreferences.getInstance();
      final current = (prefs.getStringList(_kTopics) ?? const <String>[]).toSet();
      final diff = topicDiff(current, target);
      final done = {...current};
      for (final t in diff.add) {
        try {
          await FirebaseMessaging.instance.subscribeToTopic(t);
          done.add(t);
        } catch (_) {}
      }
      for (final t in diff.remove) {
        try {
          await FirebaseMessaging.instance.unsubscribeFromTopic(t);
          done.remove(t);
        } catch (_) {}
      }
      await prefs.setStringList(_kTopics, done.toList());
      final next = _queued;
      _queued = null;
      if (next == null) break;
      target = next;
    }
  } catch (_) {
    // Quiet: the next sync (at app start) tries again.
  } finally {
    _syncing = false;
  }
}
