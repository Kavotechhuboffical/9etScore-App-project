import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;

/// ads_off build: same names as the real AdService, but no ads library.
class AdService extends ChangeNotifier {
  AdService._();
  static final AdService instance = AdService._();

  bool get adFree => true;
  int get adFreeMinutesLeft => 0;
  bool get canRequestAds => false;
  bool get privacyOptionsRequired => false;
  Future<void> showPrivacyOptions() async {}

  Future<void> load() async {}
  Future<void> init() async {}
  Future<bool> watchForAdFree() async => false;
  void countScreen() {}
  void maybeShowInterstitial() {}
  void openedFromNotification() {}
  void offerDeclined() {}
  Future<void> showAppOpenOnLaunch() async {}
  void onAppLifecycle(AppLifecycleState state) {}
}
