/// Play Store extras, switched on with tick boxes in "Build APK":
/// the rating popup, the app link in "Share app", and the update popup.
library;

import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

const bool kRatingPopup = bool.fromEnvironment('RATING_POPUP');
const bool kShareLink = bool.fromEnvironment('SHARE_LINK');
const bool kUpdatePopup = bool.fromEnvironment('UPDATE_POPUP');
const String kStoreLink = String.fromEnvironment('STORE_LINK');

Future<bool> openStore() async {
  try {
    return await launchUrl(Uri.parse(kStoreLink),
        mode: LaunchMode.externalApplication);
  } catch (e) {
    debugPrint('Could not open the store: $e');
    return false;
  }
}

/// Asks for a rating on the 3rd opening. "Later" waits 5 more openings.
/// "Rate now" and "No thanks" never ask again.
Future<void> maybeAskRating(BuildContext context) async {
  if (!kRatingPopup || kStoreLink.isEmpty) return;
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool('rate_done') ?? false) return;
  final opens = (prefs.getInt('rate_opens') ?? 0) + 1;
  await prefs.setInt('rate_opens', opens);
  if (opens < (prefs.getInt('rate_next') ?? 3)) return;

  await Future<void>.delayed(const Duration(seconds: 4));
  // Never on top of another screen or popup.
  if (!context.mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;

  final answer = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Rate 9etScore'),
      content: const Text(
          'If you have a moment, please rate the app on Google Play.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, 'no'),
            child: const Text('No thanks')),
        TextButton(
            onPressed: () => Navigator.pop(context, 'later'),
            child: const Text('Later')),
        FilledButton(
            onPressed: () => Navigator.pop(context, 'rate'),
            child: const Text('Rate now')),
      ],
    ),
  );
  if (answer == 'rate' || answer == 'no') {
    await prefs.setBool('rate_done', true);
    if (answer == 'rate') await openStore();
  } else {
    await prefs.setInt('rate_next', opens + 5);
  }
}

/// Google's own update popup. It only answers in an app installed from
/// Google Play, so anywhere else this quietly does nothing.
Future<void> checkForUpdate(BuildContext context) async {
  if (!kUpdatePopup) return;
  try {
    final info = await InAppUpdate.checkForUpdate();
    if (info.updateAvailability != UpdateAvailability.updateAvailable ||
        !info.flexibleUpdateAllowed) {
      return;
    }
    final result = await InAppUpdate.startFlexibleUpdate();
    if (result != AppUpdateResult.success || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(days: 1),
      content: const Text('Update ready'),
      action: SnackBarAction(
        label: 'Restart',
        onPressed: InAppUpdate.completeFlexibleUpdate,
      ),
    ));
  } catch (e) {
    debugPrint('Update check skipped: $e');
  }
}
