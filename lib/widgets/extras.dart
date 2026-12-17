import 'dart:async';

import 'package:flutter/material.dart';

import '../theme.dart';

/// Asks the Scores tab to show live matches (from the app icon shortcut).
final ValueNotifier<int> liveRequest = ValueNotifier<int>(0);

/// Fades its child in gently each time [value] changes. The child keeps its state.
class FadeOnChange extends StatefulWidget {
  final Object value;
  final Widget child;
  const FadeOnChange({super.key, required this.value, required this.child});

  @override
  State<FadeOnChange> createState() => _FadeOnChangeState();
}

class _FadeOnChangeState extends State<FadeOnChange>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 220), value: 1);

  @override
  void didUpdateWidget(FadeOnChange old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && !MediaQuery.of(context).disableAnimations) {
      _c.forward(from: 0.2);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _c, child: widget.child);
}

/// A follow star that jumps when it is switched on.
class BounceStar extends StatefulWidget {
  final bool on;
  final Color off;
  const BounceStar({super.key, required this.on, required this.off});

  @override
  State<BounceStar> createState() => _BounceStarState();
}

class _BounceStarState extends State<BounceStar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 450), value: 1);

  @override
  void didUpdateWidget(BounceStar old) {
    super.didUpdateWidget(old);
    if (!old.on && widget.on && !MediaQuery.of(context).disableAnimations) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
        scale: Tween<double>(begin: 0.4, end: 1)
            .animate(CurvedAnimation(parent: _c, curve: Curves.elasticOut)),
        child: Icon(widget.on ? Icons.star : Icons.star_border,
            color: widget.on ? C.gold : widget.off),
      );
}

/// "Starts in 2h 15m", shown in the last 24 hours before kick-off.
class KickoffCountdown extends StatefulWidget {
  final DateTime kickoff;
  const KickoffCountdown(this.kickoff, {super.key});

  @override
  State<KickoffCountdown> createState() => _KickoffCountdownState();
}

class _KickoffCountdownState extends State<KickoffCountdown> {
  late final Timer _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 15), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.kickoff.difference(DateTime.now());
    if (left.isNegative || left.inHours >= 24) return const SizedBox.shrink();
    final m = (left.inSeconds / 60).ceil();
    final text = m >= 60 ? '${m ~/ 60}h ${m % 60}m' : '${m}m';
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text('Starts in $text',
          style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w700, color: C.primary)),
    );
  }
}
