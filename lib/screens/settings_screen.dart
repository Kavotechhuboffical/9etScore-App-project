import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:share_plus/share_plus.dart';

import '../config.dart';
import '../services.dart';
import '../theme.dart';
import 'competitions_screen.dart';
import 'info_page.dart';
import 'notifications_screen.dart';

/// Settings, opened from the top bar of Scores. Grouped rows: icon, title,
/// short note and an arrow.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const _comingSoon = 'This page is coming soon.';

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(dark: C.dark),
      child: Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: ListenableBuilder(
            listenable: settings,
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
                          subtitle: settings.picksOnly && count > 0
                              ? 'My picks · $count selected'
                              : 'All available',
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
                          icon: Icons.palette_outlined,
                          title: 'Theme',
                          subtitle: _themeName(settings.themeMode),
                          onTap: () => _pickTheme(context),
                        ),
                        _item(
                          icon: Icons.access_time,
                          title: 'Time format',
                          subtitle: _clockName(settings.timeFormat),
                          onTap: () => _pickClock(context),
                        ),
                        _group('STORAGE'),
                        _item(
                          icon: Icons.storage_outlined,
                          title: 'Clear cache',
                          subtitle: 'Saved logos and scores',
                          onTap: () => _clearCache(context),
                        ),
                        _group('SUPPORT'),
                        _item(
                          icon: Icons.chat_bubble_outline,
                          title: 'Send feedback',
                          onTap: () => _feedback(context),
                        ),
                        _item(
                          icon: Icons.star_outline,
                          title: 'Rate Fulltime',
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
                              const InfoPage(
                                  title: 'Privacy policy',
                                  message: _comingSoon)),
                        ),
                        _item(
                          icon: Icons.description_outlined,
                          title: 'Terms and conditions',
                          onTap: () => _push(
                              context,
                              const InfoPage(
                                  title: 'Terms and conditions',
                                  message: _comingSoon)),
                        ),
                        _item(
                          icon: Icons.info_outline,
                          title: 'About Fulltime',
                          subtitle: 'Version $appVersion · Kavo Tech Hub',
                          onTap: () => _push(
                              context,
                              const InfoPage(
                                  title: 'About Fulltime',
                                  message:
                                      'Fulltime gives you live football scores, tables, fixtures and highlights, and lets you follow your favourite teams.\n\nVersion $appVersion\nBuilt by Kavo Tech Hub')),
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

  static Future<void> _clearCache(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await api.clearCache();
      PaintingBinding.instance.imageCache.clear();
      await DefaultCacheManager().emptyCache();
    } catch (_) {}
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Cache cleared')));
  }

  static void _feedback(BuildContext context) {
    // Placeholder until a feedback address is set in config.dart.
    _say(context, 'Feedback is coming soon.');
  }

  static void _rate(BuildContext context) {
    // Placeholder until the app is on Google Play (playStoreUrl in config.dart).
    _say(context, 'Rating opens once Fulltime is on Google Play.');
  }

  static void _share() {
    final link = playStoreUrl.isEmpty ? '' : '\n$playStoreUrl';
    Share.share(
        'Follow live football scores, tables and highlights with Fulltime.$link');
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

  static void _pickTheme(BuildContext context) {
    _sheet<ThemeMode>(
      context,
      title: 'Theme',
      current: settings.themeMode,
      options: [for (final m in ThemeMode.values) (m, _themeName(m))],
      onPick: settings.setThemeMode,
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
