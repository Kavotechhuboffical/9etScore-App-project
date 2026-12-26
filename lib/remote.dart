/// The owner's controls (from the web admin), the install count and the
/// "received" / "opened" notes for notifications. Everything here is quiet:
/// when the server cannot be reached the app carries on as before.
library;

import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';

/// Set by the build workflow. 0 (not set) is never blocked.
const int kBuildNumber = int.fromEnvironment('BUILD_NUMBER');

/// Shown on the About page: the version, then the build number under it.
const String versionText = kBuildNumber > 0
    ? 'Version $appVersion\nBuild $kBuildNumber'
    : 'Version $appVersion';

class AppConfig {
  final bool adsOn;
  final int gapMinutes;
  final int minBuild;

  const AppConfig({this.adsOn = true, this.gapMinutes = 1, this.minBuild = 0});

  factory AppConfig.fromJson(Map<String, dynamic> j) {
    final gap = j['gapMinutes'];
    final min = j['minBuild'];
    return AppConfig(
      adsOn: j['adsOn'] != false,
      gapMinutes: gap is int ? gap.clamp(1, 60).toInt() : 1,
      minBuild: min is int ? min : 0,
    );
  }

  /// True when this version is too old and must be updated.
  bool blocks(int build) => build > 0 && build < minBuild;
}

final appConfig = ValueNotifier<AppConfig>(const AppConfig());

const _kConfig = 'app_config';
const _kId = 'install_id';
const _kPinged = 'install_ping';

DateTime _lastFetch = DateTime.fromMillisecondsSinceEpoch(0);

/// The saved copy of the controls, read before the first screen.
Future<void> loadAppConfig() async {
  try {
    final p = await SharedPreferences.getInstance();
    final s = p.getString(_kConfig);
    if (s != null) {
      appConfig.value = AppConfig.fromJson(jsonDecode(s) as Map<String, dynamic>);
    }
  } catch (_) {}
}

/// A random ID for this installation. It says nothing about the person.
Future<String> _installId() async {
  final p = await SharedPreferences.getInstance();
  var id = p.getString(_kId);
  if (id == null) {
    final r = Random.secure();
    id = List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
    await p.setString(_kId, id);
  }
  return id;
}

Future<bool> _post(String path, Map<String, Object> body) async {
  final res = await http
      .post(Uri.parse('$notifyBase$path'),
          headers: {'content-type': 'application/json'}, body: jsonEncode(body))
      .timeout(const Duration(seconds: 10));
  return res.statusCode == 200;
}

/// Call at start and when the app comes back. Reads the controls (at most
/// every 10 minutes) and counts this install (once a day).
Future<void> refreshApp() async {
  if (DateTime.now().difference(_lastFetch) < const Duration(minutes: 10)) {
    return;
  }
  _lastFetch = DateTime.now();
  try {
    final res = await http
        .get(Uri.parse('$notifyBase/config'))
        .timeout(const Duration(seconds: 10));
    if (res.statusCode == 200) {
      final next = AppConfig.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
      appConfig.value = next;
      final p = await SharedPreferences.getInstance();
      await p.setString(_kConfig, res.body);
    }
  } catch (_) {}
  try {
    final p = await SharedPreferences.getInstance();
    // Once a day, and again straight after an update.
    final mark = '${DateTime.now().toIso8601String().substring(0, 10)} $kBuildNumber';
    if (p.getString(_kPinged) == mark) return;
    if (await _post('/ping', {'id': await _installId(), 'build': kBuildNumber})) {
      await p.setString(_kPinged, mark);
    }
  } catch (_) {}
}

/// Tells the server a notification from the owner arrived or was tapped.
/// Other notifications carry no "nid" and are ignored.
Future<void> reportPush(Map<String, dynamic> data, String kind) async {
  final nid = int.tryParse('${data['nid'] ?? ''}');
  if (nid == null) return;
  try {
    await _post('/report', {'id': await _installId(), 'nid': nid, 'kind': kind});
  } catch (_) {}
}
