import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'ads/ad_offer.dart';
import 'ads/ad_service.dart';
import 'models.dart';
import 'push.dart';
import 'remote.dart';
import 'screens/match_screen.dart';
import 'services.dart';
import 'tips.dart';

/// The match id from a push message's data, or null when there is none
/// (announcements and test messages have no real match).
String? matchIdOf(Map<String, dynamic> data) {
  final id = '${data['matchId'] ?? ''}'.trim();
  if (id.isEmpty || id == 'test') return null;
  return id;
}

bool _started = false;
String _lastOpened = '';
DateTime _lastOpenedAt = DateTime.fromMillisecondsSinceEpoch(0);

/// Opens the match page when the person taps a push notification, whether
/// the app was closed, in the background, or already open. Quiet: if the
/// match cannot be found, the app simply stays where it is.
Future<void> startPushOpen() async {
  if (_started || !kPushOn) return;
  _started = true;
  try {
    await initPush();
    // Arrived while the app is open.
    FirebaseMessaging.onMessage
        .listen((m) => unawaited(reportPush(m.data, 'received')));
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data));
    final first = await FirebaseMessaging.instance.getInitialMessage();
    if (first != null) unawaited(_open(first.data));
  } catch (_) {}
}

Future<void> _open(Map<String, dynamic> data) async {
  unawaited(reportPush(data, 'opened'));
  // A Tips alert opens the Tips tab (and that tip's analysis), not the match.
  if ('${data['type'] ?? ''}' == 'tips') {
    await _openTips(data);
    return;
  }
  final id = matchIdOf(data);
  if (id == null) return;
  // The same tap can be reported twice; open it once.
  if (id == _lastOpened &&
      DateTime.now().difference(_lastOpenedAt) < const Duration(seconds: 5)) {
    return;
  }
  _lastOpened = id;
  _lastOpenedAt = DateTime.now();
  try {
    // Coming in from a notification: no ad in front of it.
    AdService.instance.openedFromNotification();
    final match = await _find(id);
    if (match == null) return;
    // On a cold start the app's screens may not be ready yet; wait a little.
    for (var i = 0; i < 40 && appNavigatorKey.currentState == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    final nav = appNavigatorKey.currentState;
    if (nav == null) return;
    await nav.push(MaterialPageRoute<void>(builder: (_) => MatchScreen(match)));
  } catch (_) {}
}

Future<void> _openTips(Map<String, dynamic> data) async {
  final id = matchIdOf(data);
  if (id != null &&
      id == _lastOpened &&
      DateTime.now().difference(_lastOpenedAt) < const Duration(seconds: 5)) {
    return;
  }
  if (id != null) {
    _lastOpened = id;
    _lastOpenedAt = DateTime.now();
  }
  try {
    AdService.instance.openedFromNotification();
    for (var i = 0; i < 40 && appNavigatorKey.currentState == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    // Back to the main screen, so the tab and the analysis show on top of it.
    appNavigatorKey.currentState?.popUntil((r) => r.isFirst);
    // Fresh tips first, so a brand new tip is in the list when we look for it.
    unawaited(tipsStore.load());
    if (id != null) tipOpenRequest.value = id;
    tipsTabRequest.value = 'tips';
  } catch (_) {}
}

/// Looks the match up in yesterday's, today's and tomorrow's fixtures
/// (the saved copy first, so it also works on a weak network).
Future<MatchItem?> _find(String id) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  for (final offset in const [0, -1, 1]) {
    final day = today.add(Duration(days: offset));
    List<MatchItem>? list;
    try {
      list = await api.fixturesByDate(day);
    } catch (_) {
      list = await api.cachedFixtures(day);
    }
    for (final m in list ?? const <MatchItem>[]) {
      if (m.id == id) return m;
    }
  }
  return null;
}
