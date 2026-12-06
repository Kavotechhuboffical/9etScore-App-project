import 'package:flutter/material.dart';

import '../config.dart';
import '../reminders.dart';
import '../services.dart';
import '../theme.dart';
import 'competitions_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final count = settings.picks.length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text('Settings',
                style: TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w800, color: C.ink)),
            const SizedBox(height: 16),
            _card(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Competitions',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: C.muted)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _segment('All available', !settings.picksOnly,
                            () => settings.setPicksOnly(false)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _segment('My picks', settings.picksOnly, () {
                          settings.setPicksOnly(true);
                          // Nothing picked yet: go straight to choosing.
                          if (settings.picks.isEmpty) _openPicker(context);
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () => _openPicker(context),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 56),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: C.border)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Choose competitions',
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                        color: C.ink)),
                                const SizedBox(height: 2),
                                Text(
                                  count == 0
                                      ? 'None selected yet'
                                      : '$count selected for My picks',
                                  style: TextStyle(
                                      fontSize: 12, color: C.muted),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right, color: C.muted),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  _row(
                    title: 'Live refresh',
                    subtitle: settings.liveRefresh
                        ? 'Scores update every 30 seconds'
                        : 'Pull down to refresh',
                    trailing: _Toggle(
                      value: settings.liveRefresh,
                      onChanged: settings.setLiveRefresh,
                    ),
                    onTap: () => settings.setLiveRefresh(!settings.liveRefresh),
                  ),
                  _row(
                    title: 'Kickoff reminders',
                    top: true,
                    subtitle: settings.reminders
                        ? '15 minutes before your teams play'
                        : 'Off',
                    trailing: _Toggle(
                      value: settings.reminders,
                      onChanged: (v) => _setReminders(context, v),
                    ),
                    onTap: () => _setReminders(context, !settings.reminders),
                  ),
                  _row(
                    title: 'Theme',
                    top: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_themeName(settings.themeMode),
                            style: TextStyle(fontSize: 14, color: C.muted)),
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_right, color: C.muted),
                      ],
                    ),
                    onTap: () => _pickTheme(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _card(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: _row(
                title: 'Version',
                trailing: Text(appVersion,
                    style: TextStyle(fontSize: 14, color: C.muted)),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Turning reminders on asks the phone for permission first. If the phone
  /// says no, the switch stays off and a short note says where to change it.
  static Future<void> _setReminders(BuildContext context, bool on) async {
    if (!on) {
      await settings.setReminders(false);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final ok = await requestReminderPermission();
    if (ok) {
      await settings.setReminders(true);
    } else {
      messenger.showSnackBar(const SnackBar(
        content: Text(
            'Allow notifications for Fulltime in your phone settings to get reminders.'),
      ));
    }
  }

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

  static void _openPicker(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CompetitionsScreen()),
    );
  }

  static void _pickTheme(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Theme',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: C.ink)),
              ),
            ),
            for (final m in ThemeMode.values)
              ListTile(
                title: Text(_themeName(m)),
                trailing: settings.themeMode == m
                    ? Icon(Icons.check, color: C.primary)
                    : null,
                onTap: () {
                  settings.setThemeMode(m);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _card({required Widget child, required EdgeInsets padding}) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.border),
      ),
      child: child,
    );
  }

  Widget _segment(String label, bool on, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? C.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? C.primary : C.border),
        ),
        child: Text(label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: on ? C.primary : C.ink,
            )),
      ),
    );
  }

  Widget _row({
    required String title,
    String? subtitle,
    required Widget trailing,
    VoidCallback? onTap,
    bool top = false,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: top ? Border(top: BorderSide(color: C.border)) : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: C.ink)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(fontSize: 12, color: C.muted)),
                  ],
                ],
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}

/// On/off switch drawn by hand so it always uses the app colours.
class _Toggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const _Toggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 48,
          height: 28,
          padding: const EdgeInsets.all(3),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: value ? C.primary : C.switchOff,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: value ? C.onPrimary : C.surface,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}
