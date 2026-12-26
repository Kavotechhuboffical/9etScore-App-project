import 'package:flutter/material.dart';

import '../store.dart';
import '../theme.dart';

/// Covers the whole app when the owner has stopped this old version.
class UpdateRequired extends StatelessWidget {
  const UpdateRequired({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: C.bg,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.system_update, size: 56, color: C.primary),
                const SizedBox(height: 16),
                const Text('Please update 9etScore',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text('This version is too old. Update the app to keep using it.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: C.muted)),
                const SizedBox(height: 24),
                FilledButton(onPressed: openStore, child: const Text('Update')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
