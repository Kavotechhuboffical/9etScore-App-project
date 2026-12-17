import 'package:flutter/material.dart';

/// Wraps the Scores list. When [dayKey] changes (another day was picked), the
/// new list slides in a little from the side it belongs to: from the right
/// when going to a later day, from the left when going to an earlier day.
class DaySlide extends StatefulWidget {
  final Object dayKey;

  /// 1 when the new day is later, -1 when it is earlier.
  final int direction;
  final Widget child;
  const DaySlide(
      {super.key,
      required this.dayKey,
      required this.direction,
      required this.child});

  @override
  State<DaySlide> createState() => _DaySlideState();
}

class _DaySlideState extends State<DaySlide>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );
  late final Animation<double> _t =
      CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void didUpdateWidget(DaySlide old) {
    super.didUpdateWidget(old);
    if (old.dayKey != widget.dayKey &&
        !(MediaQuery.maybeOf(context)?.disableAnimations ?? false)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) {
        final t = _t.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: 0.25 + 0.75 * t,
          child: FractionalTranslation(
            translation: Offset(widget.direction * 0.12 * (1 - t), 0),
            child: child,
          ),
        );
      },
    );
  }
}
