import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// True only in a test build with the "crash_test" box ticked. It adds a
/// "Test a crash" row in Settings.
const bool kCrashTest = bool.fromEnvironment('CRASH_TEST');

/// Sends crash reports to Firebase. Quiet: a failure never stops the app.
Future<void> initCrashReports() async {
  try {
    await Firebase.initializeApp();
    final crash = FirebaseCrashlytics.instance;
    await crash.setCrashlyticsCollectionEnabled(kReleaseMode);

    // Errors inside screens. The app keeps running, so they are not "fatal".
    final show = FlutterError.onError;
    FlutterError.onError = (details) {
      show?.call(details);
      crash.recordFlutterError(details);
    };
    // Errors that nothing else caught.
    PlatformDispatcher.instance.onError = (error, stack) {
      crash.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (e) {
    debugPrint('Crash reports could not start: $e');
  }
}

/// Closes the app on purpose, to check that reports arrive.
void testCrash() => FirebaseCrashlytics.instance.crash();
