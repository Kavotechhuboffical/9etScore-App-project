import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'ads/ad_service.dart';
import 'models.dart';
import 'reminder_plan.dart';
import 'services.dart';

final FlutterLocalNotificationsPlugin _plugin =
    FlutterLocalNotificationsPlugin();
bool _ready = false;
bool _busy = false;
DateTime _lastSync = DateTime.fromMillisecondsSinceEpoch(0);

Future<bool> _init() async {
  if (_ready) return true;
  try {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      // Tapping a reminder opens the app: no ad in front of it.
      onDidReceiveNotificationResponse: (_) =>
          AdService.instance.openedFromNotification(),
    );
    try {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        AdService.instance.openedFromNotification();
      }
    } catch (_) {}
    _ready = true;
  } catch (_) {
    _ready = false;
  }
  return _ready;
}

/// Asks the phone for permission to show reminders. True when allowed.
Future<bool> requestReminderPermission() async {
  if (!await _init()) return false;
  try {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final ok = await android?.requestNotificationsPermission();
    return ok ?? false;
  } catch (_) {
    return false;
  }
}

/// Schedules a reminder 15 minutes before each coming match of a followed
/// team (today and the next two days). Replaces the earlier ones, so it is
/// safe to call often. Quiet: it never throws and never shows an error.
Future<void> syncReminders({bool force = false}) async {
  if (_busy) return;
  if (!force &&
      DateTime.now().difference(_lastSync) < const Duration(minutes: 5)) {
    return;
  }
  _busy = true;
  try {
    if (!await _init()) return;
    if (!settings.reminders || favorites.teams.isEmpty) {
      await _plugin.cancelAll();
      _lastSync = DateTime.now();
      return;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final all = <MatchItem>[];
    for (var i = 0; i < 3; i++) {
      final day = today.add(Duration(days: i));
      try {
        all.addAll(await api.fixturesByDate(day));
      } catch (_) {
        final saved = await api.cachedFixtures(day);
        if (saved != null) all.addAll(saved);
      }
    }
    final plans = planReminders(all, favorites.teams.keys.toSet(), now,
        leagueName: api.leagueName);
    await _plugin.cancelAll();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'kickoff_local_v2',
        'Kickoff reminders',
        channelDescription: 'A reminder before your teams play',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        sound: RawResourceAndroidNotificationSound('snd_reminder'),
      ),
    );
    for (final p in plans) {
      await _plugin.zonedSchedule(
        p.id,
        p.title,
        p.body,
        // UTC is used only to pin the exact moment; no repeating, so the
        // phone's own time zone does not matter.
        tz.TZDateTime.from(p.at, tz.UTC),
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
    _lastSync = DateTime.now();
  } catch (_) {
    // Reminders are an extra; a failure must never reach the screen.
  } finally {
    _busy = false;
  }
}
