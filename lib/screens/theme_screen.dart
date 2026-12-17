import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services.dart';
import '../theme.dart';

/// Theme picker on its own screen: three cards (Light, Dark, Device) with a
/// radio mark on the chosen one. The choice applies at once.
class ThemeScreen extends StatelessWidget {
  const ThemeScreen({super.key});

  static const _options = <(ThemeMode, IconData, String, String)>[
    (ThemeMode.light, Icons.wb_sunny_outlined, 'Light',
        'Bright background, dark text — always on'),
    (ThemeMode.dark, Icons.nightlight_round, 'Dark',
        'The current navy look — always on'),
    (ThemeMode.system, Icons.smartphone, 'Device',
        'Follows your phone’s own light/dark setting'),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle(dark: C.dark),
        child: Scaffold(
          backgroundColor: C.bg,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: Icon(Icons.arrow_back, color: C.ink),
                      ),
                      Text('Theme',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: C.ink)),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    children: [
                      Text('Pick how 9etScore looks',
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: C.ink)),
                      const SizedBox(height: 4),
                      Text('Takes effect immediately, everywhere in the app.',
                          style: TextStyle(fontSize: 12.5, color: C.muted)),
                      const SizedBox(height: 16),
                      for (final o in _options)
                        _card(o.$1, o.$2, o.$3, o.$4),
                      _card(ThemeMode.dark, Icons.contrast, 'Black',
                          'Pure black, saves battery on some phones',
                          black: true),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Small match rows',
                            style: TextStyle(fontSize: 14, color: C.ink)),
                        subtitle: Text('See more matches at once',
                            style: TextStyle(fontSize: 12, color: C.muted)),
                        value: settings.compact,
                        onChanged: settings.setCompact,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(ThemeMode mode, IconData icon, String title, String note,
      {bool black = false}) {
    final on = settings.themeMode == mode && settings.pureBlack == black;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: C.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            HapticFeedback.selectionClick();
            settings.setThemeMode(mode, black: black);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: on ? C.primary : C.border, width: on ? 1.5 : 1),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: C.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: C.border),
                  ),
                  child: Icon(icon, color: C.primary, size: 18),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: C.ink)),
                      const SizedBox(height: 1),
                      Text(note,
                          style: TextStyle(fontSize: 12, color: C.muted)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(on ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: on ? C.primary : C.muted, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
