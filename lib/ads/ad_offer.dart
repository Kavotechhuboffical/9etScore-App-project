import 'package:flutter/material.dart';

import '../widgets/ad_free_page.dart';
import 'ad_service.dart';

/// The app's navigator, so the offer can open from anywhere (for example right
/// after a full screen ad closes, when no widget context is at hand).
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

bool _open = false;

/// Full screen page: "Watch one short video, get 30 minutes with no ads".
/// Opened by [AdService] at a calm moment (after a full screen ad). Does
/// nothing while an ad-free period is still running, even with 1 second left.
/// Returns true when the video was watched and the reward started.
Future<bool> showAdFreeOffer() async {
  final context = appNavigatorKey.currentContext;
  if (context == null || _open || AdService.instance.adFree) return false;
  _open = true;
  try {
    final earned = await showAdFreePage(context);
    if (!earned) AdService.instance.offerDeclined();
    return earned;
  } finally {
    _open = false;
  }
}
