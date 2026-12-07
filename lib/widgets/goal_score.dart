import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

int _goals(String? s) => int.tryParse(s ?? '') ?? 0;

bool _reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Score digit on a small card that flips over like an airport board when the
/// number goes up. Used on the scores list.
///
/// It only flips when the same widget sees the number rise while [animate] is
/// true (live match), so a tile that appears for the first time never flips.
class FlipScore extends StatefulWidget {
  final String text;
  final TextStyle style;
  final bool animate;

  const FlipScore(this.text,
      {super.key, required this.style, this.animate = true});

  @override
  State<FlipScore> createState() => _FlipScoreState();
}

class _FlipScoreState extends State<FlipScore>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  );
  String _old = '';

  @override
  void initState() {
    super.initState();
    _old = widget.text;
  }

  @override
  void didUpdateWidget(FlipScore oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      _old = oldWidget.text;
      final up = _goals(widget.text) > _goals(oldWidget.text);
      if (widget.animate && up && !_reduceMotion(context)) {
        _c.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.text.isEmpty) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.isAnimating
            ? Curves.easeInOut.transform(_c.value)
            : 1.0;
        // First half: the old number tips away. Second half: the new one
        // tips in from the other side.
        final showOld = t < 0.5;
        final angle = showOld ? t * math.pi : (t - 1) * math.pi;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.004)
            ..rotateX(angle),
          child: Container(
            constraints: const BoxConstraints(minWidth: 26),
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: C.border,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(showOld ? _old : widget.text, style: widget.style),
                // Hairline across the middle, like a split-flap card.
                Positioned.fill(
                  child: Center(
                    child: Container(height: 1, color: Colors.black12),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Big score for the match page. When a goal goes in, the score pops up
/// and a gold GOAL tag takes the place of the status line for a few seconds.
class PopScore extends StatefulWidget {
  final String text;
  final String? home;
  final String? away;
  final TextStyle style;

  /// The status line under the score ("FULL TIME", "67'", ...).
  final Widget status;
  final bool animate;

  const PopScore({
    super.key,
    required this.text,
    required this.home,
    required this.away,
    required this.style,
    required this.status,
    this.animate = true,
  });

  @override
  State<PopScore> createState() => _PopScoreState();
}

class _PopScoreState extends State<PopScore>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void didUpdateWidget(PopScore oldWidget) {
    super.didUpdateWidget(oldWidget);
    final up = _goals(widget.home) > _goals(oldWidget.home) ||
        _goals(widget.away) > _goals(oldWidget.away);
    if (widget.animate && up) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = _reduceMotion(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.isAnimating ? _c.value : 1.0;
        final active = _c.isAnimating;

        // Pop: quick grow in the first 12 %, settle back by 35 %.
        double scale = 1;
        Color? color;
        if (active && !still) {
          scale = t < 0.12
              ? 1 + 0.4 * (t / 0.12)
              : t < 0.35
                  ? 1.4 - 0.4 * Curves.easeOut.transform((t - 0.12) / 0.23)
                  : 1;
          color = Color.lerp(C.gold, widget.style.color,
              Curves.easeOut.transform((t / 0.6).clamp(0.0, 1.0)));
        }

        // Tag: fades in fast, holds, fades out at the end.
        final tag = !active
            ? 0.0
            : t < 0.06
                ? t / 0.06
                : t > 0.88
                    ? (1 - t) / 0.12
                    : 1.0;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Transform.scale(
              scale: scale,
              child: Text(widget.text,
                  style: widget.style.copyWith(color: color)),
            ),
            const SizedBox(height: 4),
            Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Opacity(opacity: 1 - tag, child: widget.status),
                if (tag > 0)
                  Positioned.fill(
                    child: Center(
                      child: Opacity(
                        opacity: tag,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: C.gold,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.sports_soccer,
                                  size: 12, color: Colors.black87),
                              SizedBox(width: 4),
                              Text('GOAL',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1,
                                    color: Colors.black87,
                                  )),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}
