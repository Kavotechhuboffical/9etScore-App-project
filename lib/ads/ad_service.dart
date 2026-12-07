import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Starts the ads SDK once. Banners call [init] before they load.
class AdService {
  AdService._();
  static final AdService instance = AdService._();

  Future<void>? _initFuture;

  /// Safe to call many times; the SDK starts only once.
  Future<void> init() => _initFuture ??= _start();

  Future<void> _start() async {
    try {
      await MobileAds.instance.initialize();
    } catch (e) {
      debugPrint('Ads could not start: $e');
    }
  }
}
