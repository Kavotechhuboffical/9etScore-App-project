import 'package:flutter/material.dart';

import '../theme.dart';

/// Friendly empty screen: the whistle, a title and one line. [icon] is kept
/// for callers but no longer drawn.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? line;
  const EmptyState({super.key, required this.icon, required this.title, this.line});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Only the whistle from the app icon, on a transparent background.
          Image.asset('assets/icon/whistle.png',
              width: 96, fit: BoxFit.contain),
          const SizedBox(height: 16),
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w700, color: C.ink)),
          if (line != null) ...[
            const SizedBox(height: 4),
            Text(line!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: C.muted)),
          ],
        ],
      ),
    );
  }
}
