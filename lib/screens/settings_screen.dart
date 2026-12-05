import 'package:flutter/material.dart';

import '../theme.dart';

/// Placeholder. Competitions, live refresh and theme are built in a later step.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text('Settings coming soon',
          style: TextStyle(color: C.muted, fontWeight: FontWeight.w600)),
    );
  }
}
