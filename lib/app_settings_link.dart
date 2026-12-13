import 'package:flutter/services.dart';

/// Opens this app's own page in the phone's Settings (where Battery and
/// Auto-start are). Returns false if the phone could not open it.
/// The Android side is in tool/setup_ad_guard.py (MainActivity).
Future<bool> openPhoneAppSettings() async {
  try {
    const channel = MethodChannel('getscore/ad_guard');
    return (await channel.invokeMethod<bool>('openAppSettings')) ?? false;
  } catch (_) {
    return false;
  }
}
