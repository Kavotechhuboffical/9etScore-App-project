import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../app_settings_link.dart';
import '../crash.dart';
import '../store.dart';
import '../ads/ad_service.dart';
import '../ads/ads_config.dart';
import '../config.dart';
import '../remote.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets/app_toggle.dart';
import '../widgets/feedback_dialog.dart';
import '../widgets/reward_dialog.dart';
import 'competitions_screen.dart';
import 'info_page.dart';
import 'notifications_screen.dart';
import 'theme_screen.dart';
import 'web_page_screen.dart';

/// Settings, opened from the top bar of Scores. Grouped rows: icon, title,
/// short note and an arrow.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(dark: C.dark),
      child: Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([settings, AdService.instance]),
            builder: (context, _) {
              final count = settings.picks.length;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 12, 16, 4),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: Icon(Icons.arrow_back, color: C.ink),
                        ),
                        Text('Settings',
                            style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: C.ink)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 24),
                      children: [
                        _group('PREFERENCES'),
                        _item(
                          icon: Icons.emoji_events_outlined,
                          title: 'Choose competition',
                          subtitle: count > 0
                              ? '$count shown first'
                              : 'All shown',
                          onTap: () => _push(
                              context, const CompetitionsScreen()),
                        ),
                        _item(
                          icon: Icons.notifications_none,
                          title: 'Notifications',
                          subtitle: 'Match alerts, system',
                          onTap: () =>
                              _push(context, const NotificationsScreen()),
                        ),
                        _item(
                          icon: Icons.battery_saver_outlined,
                          title: 'Keep 9etScore working',
                          subtitle: 'Quick button and alerts after closing',
                          onTap: () => _keepWorking(context),
                        ),
                        _toggleItem(
                          icon: Icons.gps_fixed,
                          title: 'Tips tab',
                          subtitle: 'Show daily football tips',
                          value: settings.tipsEnabled,
                          onChanged: settings.setTipsEnabled,
                        ),
                        _item(
                          icon: Icons.palette_outlined,
                          title: 'Theme',
                          subtitle: _themeName(settings.themeMode),
                          onTap: () => _push(context, const ThemeScreen()),
                        ),
                        _item(
                          icon: Icons.access_time,
                          title: 'Time format',
                          subtitle: _clockName(settings.timeFormat),
                          onTap: () => _pickClock(context),
                        ),
                        if (appConfig.value.adsOn)
                        _item(
                          icon: Icons.smart_display_outlined,
                          title: 'Remove ads',
                          subtitle: AdService.instance.adFree
                              ? 'No ads for ${AdService.instance.adFreeMinutesLeft} more min'
                              : 'Watch a short video, no ads for ${kAdFreeFor.inMinutes} min',
                          onTap: () => showRewardDialog(context),
                        ),
                        _group('SUPPORT'),
                        _item(
                          icon: Icons.chat_bubble_outline,
                          title: 'Send feedback',
                          onTap: () => _feedback(context),
                        ),
                        _item(
                          icon: Icons.star_outline,
                          title: 'Rate 9etScore',
                          onTap: () => _rate(context),
                        ),
                        _item(
                          icon: Icons.share_outlined,
                          title: 'Share app',
                          onTap: _share,
                        ),
                        _group('ABOUT'),
                        _item(
                          icon: Icons.lock_outline,
                          title: 'Privacy policy',
                          onTap: () => _push(
                              context,
                              const WebPageScreen(
                                  title: 'Privacy policy',
                                  url: privacyPolicyUrl)),
                        ),
                        if (AdService.instance.privacyOptionsRequired)
                          _item(
                            icon: Icons.privacy_tip_outlined,
                            title: 'Ad privacy choices',
                            subtitle: 'Change your ad permission',
                            onTap: AdService.instance.showPrivacyOptions,
                          ),
                        _item(
                          icon: Icons.description_outlined,
                          title: 'Terms and conditions',
                          onTap: () => _push(
                              context,
                              const WebPageScreen(
                                  title: 'Terms and conditions',
                                  url: termsUrl)),
                        ),
                        if (kCrashTest)
                          _item(
                            icon: Icons.bug_report_outlined,
                            title: 'Test a crash',
                            subtitle: 'Closes the app on purpose',
                            onTap: testCrash,
                          ),
                        _item(
                          icon: Icons.info_outline,
                          title: 'About 9etScore',
                          subtitle: 'Version $appVersion · Kavo Tech Hub',
                          onTap: () => _push(
                              context,
                              const InfoPage(
                                  title: 'About 9etScore',
                                  message:
                                      '9etScore gives you live football scores, tables, fixtures and highlights, and lets you follow your favourite teams.\n\nVersion $appVersion\nBuilt by Kavo Tech Hub')),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------- actions

  static void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  static void _say(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }


  static void _feedback(BuildContext context) {
    showFeedbackDialog(context);
  }

  static Future<void> _rate(BuildContext context) async {
    if ((kRatingPopup || kShareLink) && kStoreLink.isNotEmpty) {
      if (await openStore()) return;
      if (!context.mounted) return;
    }
    _say(context, 'Rating opens once 9etScore is on Google Play.');
  }

  static void _share() {
    const store = kShareLink ? kStoreLink : playStoreUrl;
    final link = store.isEmpty ? '' : '\n$store';
    Share.share(
        'Follow live football scores, tables and highlights with 9etScore.$link');
  }

  // --------------------------------------------------------------- pickers

  static String _themeName(ThemeMode m) {
    switch (m) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System default';
    }
  }

  static String _clockName(String v) {
    switch (v) {
      case '12':
        return '12-hour';
      case '24':
        return '24-hour';
      default:
        return 'Follow phone';
    }
  }

  /// Some phones stop an app once it is swiped out of recent apps. This sheet
  /// says what to allow and opens the phone's Settings page of the app.
  static void _keepWorking(BuildContext context) {
    Widget step(String n, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration:
                    BoxDecoration(shape: BoxShape.circle, color: C.primarySoft),
                child: Text(n,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: C.primary)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(text,
                    style: TextStyle(fontSize: 15, height: 1.35, color: C.ink)),
              ),
            ],
          ),
        );
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Keep 9etScore working',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800, color: C.ink)),
              const SizedBox(height: 8),
              Text(
                  'Some phones stop an app when you swipe it away. Then the '
                  'quick settings button and match alerts can stop working. '
                  'Do this once:',
                  style: TextStyle(fontSize: 15, height: 1.35, color: C.muted)),
              const SizedBox(height: 16),
              step('1', 'Tap the button below to open the phone settings for 9etScore.'),
              step('2', 'Open Battery and choose Unrestricted (or No restrictions).'),
              step('3', 'Turn on Auto-start, if you see it.'),
              step('4', 'In your recent apps, lock 9etScore so it is not cleared.'),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: C.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () async {
                    final ok = await openPhoneAppSettings();
                    if (ctx.mounted) Navigator.of(ctx).pop();
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text(
                              'Could not open it. Open Settings, then Apps, then 9etScore.')));
                    }
                  },
                  child: const Text('Open phone settings'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _pickClock(BuildContext context) {
    _sheet<String>(
      context,
      title: 'Time format',
      current: settings.timeFormat,
      options: const [
        ('system', 'Follow phone'),
        ('12', '12-hour'),
        ('24', '24-hour'),
      ],
      onPick: settings.setTimeFormat,
    );
  }

  static void _sheet<T>(
    BuildContext context, {
    required String title,
    required T current,
    required List<(T, String)> options,
    required void Function(T) onPick,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Text(title,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: C.ink)),
            ),
            for (final o in options)
              InkWell(
                onTap: () {
                  onPick(o.$1);
                  Navigator.of(ctx).pop();
                },
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(o.$2,
                            style: TextStyle(fontSize: 15, color: C.ink)),
                      ),
                      if (o.$1 == current)
                        Icon(Icons.check, color: C.primary),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- pieces

  Widget _group(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
      child: Text(text,
          style: TextStyle(
              fontSize: 12,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w700,
              color: C.primary)),
    );
  }

  Widget _toggleItem({
    required IconData icon,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 26, color: C.muted),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: C.ink)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(fontSize: 13, color: C.muted)),
                  ],
                ],
              ),
            ),
            AppToggle(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }

  Widget _item({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 26, color: C.muted),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: C.ink)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(fontSize: 13, color: C.muted)),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: C.muted),
          ],
        ),
      ),
    );
  }
}
