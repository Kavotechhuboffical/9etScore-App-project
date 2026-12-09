import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../push_sync.dart';
import '../reminders.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets/app_toggle.dart';

/// Notification switches. For now they only save the choice (except Match
/// Reminder, which already schedules kickoff reminders). Sending the rest
/// comes with the server later.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  // (settings key, title) for each match alert.
  static const _alerts = <(String, String)>[
    ('match_start', 'Match Start'),
    ('match_end', 'Match End'),
    ('goal', 'Goal'),
    ('lineups', 'Lineups'),
    ('half_time', 'End of Half'),
    ('red_card', 'Red Card'),
    ('yellow_card', 'Yellow Card'),
  ];

  /// Turning the reminder on asks the phone for permission first. If the
  /// phone says no, the switch stays off and a short note says where to fix it.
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
            'Allow notifications for 9etScore in your phone settings to get reminders.'),
      ));
    }
  }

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
              final master = settings.notifOn('match_alerts');
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 12, 16, 8),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: Icon(Icons.arrow_back, color: C.ink),
                        ),
                        GestureDetector(
                          // Hidden: long press joins the test topic.
                          onLongPress: toggleTestTopic,
                          child: Text('Notifications',
                              style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: C.ink)),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 24),
                      children: [
                        _big(
                          icon: Icons.system_update_alt,
                          title: 'System notifications',
                          subtitle:
                              'Important messages and updates about the app',
                          value: settings.notifOn('system'),
                          onChanged: (v) => settings.setNotif('system', v),
                        ),
                        _big(
                          icon: Icons.notifications_active_outlined,
                          title: 'Match alerts',
                          subtitle:
                              'Get instant notifications for different match events',
                          value: master,
                          onChanged: (v) {
                            settings.setNotif('match_alerts', v);
                            // Alerts off means no kickoff reminders either.
                            if (!v && settings.reminders) {
                              settings.setReminders(false);
                            }
                          },
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
                          child: Text('MATCH ALERTS',
                              style: TextStyle(
                                  fontSize: 12,
                                  letterSpacing: 0.6,
                                  fontWeight: FontWeight.w700,
                                  color: C.muted)),
                        ),
                        Opacity(
                          opacity: master ? 1 : 0.4,
                          child: IgnorePointer(
                            ignoring: !master,
                            child: Column(
                              children: [
                                _small(
                                  'Match Reminder',
                                  settings.reminders && master,
                                  (v) => _setReminders(context, v),
                                ),
                                for (final a in _alerts)
                                  _small(a.$2, settings.notifOn(a.$1),
                                      (v) => settings.setNotif(a.$1, v)),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
                          child: Text('TIPS',
                              style: TextStyle(
                                  fontSize: 12,
                                  letterSpacing: 0.6,
                                  fontWeight: FontWeight.w700,
                                  color: C.muted)),
                        ),
                        _big(
                          icon: Icons.gps_fixed,
                          title: 'Tips alert',
                          subtitle:
                              'Tips ready each morning, plus new tips and results for your followed teams',
                          value: settings.notifOn('tips'),
                          onChanged: (v) => settings.setNotif('tips', v),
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

  Widget _big({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 26, color: C.muted),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: C.ink)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: TextStyle(fontSize: 13, color: C.muted)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            AppToggle(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }

  Widget _small(String title, bool value, ValueChanged<bool> onChanged) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        constraints: const BoxConstraints(minHeight: 54),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: C.border)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(title,
                  style: TextStyle(fontSize: 15, color: C.ink)),
            ),
            AppToggle(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
