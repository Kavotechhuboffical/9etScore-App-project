import 'package:flutter/material.dart';

import '../theme.dart';

/// Friendly empty screen: a small round illustration, a title and one line.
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
          SizedBox(
            width: 112,
            height: 112,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 112,
                  height: 112,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: C.border),
                  ),
                ),
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: C.primarySoft,
                  ),
                  child: Icon(icon, size: 38, color: C.primary),
                ),
                Positioned(
                  top: 10,
                  right: 12,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration:
                        BoxDecoration(shape: BoxShape.circle, color: C.gold),
                  ),
                ),
                Positioned(
                  bottom: 14,
                  left: 8,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle, color: C.primaryDisabled),
                  ),
                ),
              ],
            ),
          ),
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
