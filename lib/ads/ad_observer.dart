import 'package:flutter/widgets.dart';

import 'ad_service.dart';

/// Counts every page the person opens, so an interstitial can show on every
/// 4th screen. Dialogs and bottom sheets are not screens and are not counted.
class AdNavObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // The first route is the app itself, not a screen the person opened.
    if (previousRoute == null) return;
    if (route is PageRoute) AdService.instance.countScreen();
  }
}
