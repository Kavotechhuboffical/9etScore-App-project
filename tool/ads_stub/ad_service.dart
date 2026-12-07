import 'package:flutter/foundation.dart';

/// ads_off build: same names as the real AdService, but no ads library.
class AdService extends ChangeNotifier {
  AdService._();
  static final AdService instance = AdService._();

  bool get adFree => true;
  int get adFreeMinutesLeft => 0;

  Future<void> load() async {}
  Future<void> init() async {}
  Future<bool> watchForAdFree() async => false;
}
