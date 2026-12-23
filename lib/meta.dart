import 'package:facebook_app_events/facebook_app_events.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Tells Meta that the app was installed and opened, so our app ads can be
/// measured. It stays off wherever a permission message is required (Europe,
/// UK), and also when we cannot tell yet.
Future<void> startMeta() async {
  try {
    final status = await ConsentInformation.instance.getConsentStatus();
    final allowed = status == ConsentStatus.notRequired;
    final meta = FacebookAppEvents();
    await meta.setAutoLogAppEventsEnabled(allowed);
    if (allowed) await meta.activateApp();
  } catch (e) {
    debugPrint('Meta could not start: $e');
  }
}
