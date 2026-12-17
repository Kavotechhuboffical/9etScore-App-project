import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';

/// Set by the home screen. 1 moves to the next bottom tab, -1 to the one before.
void Function(int step)? swipeBottomTab;

/// A one time guide that shows people they can swipe between the tabs.
class SwipeGuide extends StatefulWidget {
  const SwipeGuide({super.key});

  @override
  State<SwipeGuide> createState() => _SwipeGuideState();
}

class _SwipeGuideState extends State<SwipeGuide>
    with SingleTickerProviderStateMixin {
  static const _key = 'swipe_guide_seen';
  late final AnimationController _hand = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat(reverse: true);
  bool _show = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted && !(p.getBool(_key) ?? false)) setState(() => _show = true);
    });
  }

  @override
  void dispose() {
    _hand.dispose();
    super.dispose();
  }

  void _done() {
    HapticFeedback.selectionClick();
    setState(() => _show = false);
    SharedPreferences.getInstance().then((p) => p.setBool(_key, true));
  }

  @override
  Widget build(BuildContext context) {
    if (!_show) return const SizedBox.shrink();
    // Material gives the words their normal style outside the home screen.
    return Material(
        type: MaterialType.transparency,
        child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _done,
      onHorizontalDragEnd: (_) => _done(),
      child: Container(
        color: const Color(0xD9000000),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SlideTransition(
              position: Tween(
                      begin: const Offset(0.8, 0), end: const Offset(-0.8, 0))
                  .animate(CurvedAnimation(
                      parent: _hand, curve: Curves.easeInOut)),
              child: const Icon(Icons.swipe, size: 72, color: Colors.white),
            ),
            const SizedBox(height: 24),
            const Text('Swipe left or right',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
            const SizedBox(height: 8),
            const Text('Move between Scores, Tables, Tips and more.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: Colors.white70)),
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.primary),
              onPressed: _done,
              child: const Text('Got it'),
            ),
          ],
        ),
      ),
    ));
  }
}
