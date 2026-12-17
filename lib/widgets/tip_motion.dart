import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Small, calm animations for the Tips screens. Each one plays once, and every
// one is skipped when the phone has "remove animations" turned on.

bool _reduceMotion(BuildContext context) =>
    MediaQuery.maybeOf(context)?.disableAnimations ?? false;

/// Tips that already had their Won pop in this session.
final Set<String> _celebrated = <String>{};

/// Tips that already slid in this session, so scrolling never replays it.
final Set<String> _slid = <String>{};

/// Stops two confetti bursts from landing on top of each other.
DateTime _lastConfetti = DateTime.fromMillisecondsSinceEpoch(0);

// ------------------------------------------------------------ 1. Won stamp

/// Wraps the status of a tip. When the tip turns Won, the green pill pops in
/// and a small burst of confetti flies once. A tip that was already Won when
/// the screen opened pops in the first time it is seen today, then stays still.
class WonStamp extends StatefulWidget {
  final String tipId;
  final bool won;

  /// True only for tips of today. Older Won tips are shown without a pop.
  final bool fresh;
  final Widget child;

  const WonStamp({
    super.key,
    required this.tipId,
    required this.won,
    required this.child,
    this.fresh = true,
  });

  @override
  State<WonStamp> createState() => _WonStampState();
}

class _WonStampState extends State<WonStamp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
    value: 1,
  );
  late final Animation<double> _scale = Tween<double>(begin: 0.4, end: 1)
      .animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack));
  late final Animation<double> _fade = CurvedAnimation(
      parent: _c, curve: const Interval(0, 0.35, curve: Curves.easeOut));

  @override
  void initState() {
    super.initState();
    if (widget.won && widget.fresh && _celebrated.add(widget.tipId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _play(confetti: true);
      });
    } else if (widget.won) {
      _celebrated.add(widget.tipId);
    }
  }

  @override
  void didUpdateWidget(WonStamp old) {
    super.didUpdateWidget(old);
    // The tip just turned Won while the person is looking at it.
    if (!old.won && widget.won && widget.tipId == old.tipId) {
      _celebrated.add(widget.tipId);
      _play(confetti: true);
    }
  }

  void _play({required bool confetti}) {
    if (_reduceMotion(context)) {
      _c.value = 1;
      return;
    }
    _c.forward(from: 0);
    if (!confetti) return;
    final now = DateTime.now();
    if (now.difference(_lastConfetti).inMilliseconds < 1500) return;
    _lastConfetti = now;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final origin = box.localToGlobal(box.size.center(Offset.zero));
    HapticFeedback.lightImpact();
    _burstConfetti(context, origin);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _fade.value.clamp(0.0, 1.0),
        child: Transform.scale(scale: _scale.value, child: child),
      ),
    );
  }
}

void _burstConfetti(BuildContext context, Offset origin) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  var removed = false;
  entry = OverlayEntry(
    builder: (_) => _Confetti(
      origin: origin,
      onDone: () {
        if (removed) return;
        removed = true;
        entry.remove();
        entry.dispose();
      },
    ),
  );
  overlay.insert(entry);
}

class _Bit {
  final double angle;
  final double speed;
  final double size;
  final double spin;
  final double phase;
  final Color color;
  final bool round;
  const _Bit(this.angle, this.speed, this.size, this.spin, this.phase,
      this.color, this.round);
}

class _Confetti extends StatefulWidget {
  final Offset origin;
  final VoidCallback onDone;
  const _Confetti({required this.origin, required this.onDone});

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti>
    with SingleTickerProviderStateMixin {
  static const _colors = [
    Color(0xFF3DD68C),
    Color(0xFFC89A3A),
    Color(0xFF1BB3A6),
    Color(0xFFF5D76E),
    Color(0xFFFFFFFF),
  ];

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final List<_Bit> _bits = () {
    final r = math.Random();
    return List<_Bit>.generate(30, (i) {
      // Mostly upward, a little sideways.
      final angle = -math.pi * (0.08 + 0.84 * r.nextDouble());
      return _Bit(
        angle,
        90 + 150 * r.nextDouble(),
        5 + 4 * r.nextDouble(),
        (r.nextDouble() - 0.5) * 14,
        r.nextDouble() * math.pi * 2,
        _colors[r.nextInt(_colors.length)],
        r.nextBool(),
      );
    });
  }();

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    });
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _ConfettiPainter(_c, widget.origin, _bits),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final Animation<double> t;
  final Offset origin;
  final List<_Bit> bits;
  _ConfettiPainter(this.t, this.origin, this.bits) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final p = t.value;
    final out = 1 - math.pow(1 - p, 3).toDouble(); // quick start, soft stop
    final alpha = p < 0.7 ? 1.0 : ((1 - p) / 0.3).clamp(0.0, 1.0);
    final paint = Paint();
    for (final b in bits) {
      final x = origin.dx + math.cos(b.angle) * b.speed * out;
      final y = origin.dy + math.sin(b.angle) * b.speed * out + 240 * p * p;
      paint.color = b.color.withValues(alpha: alpha);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(b.phase + b.spin * p);
      if (b.round) {
        canvas.drawCircle(Offset.zero, b.size / 2, paint);
      } else {
        canvas.drawRect(
            Rect.fromCenter(
                center: Offset.zero, width: b.size, height: b.size * 0.55),
            paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}

// ------------------------------------------------------ 2. Counting numbers

/// A whole number that counts up from 0 the first time it appears, and glides
/// from the old number to the new one when it changes.
class CountUp extends StatelessWidget {
  final int value;
  final String suffix;
  final TextStyle style;
  const CountUp(
      {super.key, required this.value, required this.style, this.suffix = ''});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: _reduceMotion(context)
          ? Duration.zero
          : const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text('${v.round()}$suffix', style: style),
    );
  }
}

// -------------------------------------------------------- 3. Cards slide in

/// A tip row that rises and fades in the first time it is seen. Only the first
/// few rows move, one after another, so the list never feels slow.
class SlideIn extends StatefulWidget {
  final String id;
  final int index;
  final Widget child;
  const SlideIn(
      {super.key, required this.id, required this.index, required this.child});

  @override
  State<SlideIn> createState() => _SlideInState();
}

class _SlideInState extends State<SlideIn>
    with SingleTickerProviderStateMixin {
  static const _step = 55; // ms between rows
  static const _move = 380; // ms for one row
  static const _maxRows = 7;

  late final AnimationController _c;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    final animate = widget.index < _maxRows && _slid.add(widget.id);
    final int delay = math.min(widget.index, _maxRows) * _step;
    _c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: delay + _move),
      value: animate ? 0 : 1,
    );
    _t = CurvedAnimation(
      parent: _c,
      curve: Interval(delay / (delay + _move), 1, curve: Curves.easeOutCubic),
    );
    if (animate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_reduceMotion(context)) {
          _c.value = 1;
        } else {
          _c.forward();
        }
      });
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
      builder: (context, child) => Opacity(
        opacity: _t.value.clamp(0.0, 1.0),
        child: Transform.translate(
            offset: Offset(0, 18 * (1 - _t.value)), child: child),
      ),
    );
  }
}

// ------------------------------------------------------------ 4. Soft press

/// A tappable row that shrinks a little while the finger is down, then opens.
class SoftPress extends StatefulWidget {
  final VoidCallback onTap;
  final double scale;
  final Widget child;
  const SoftPress(
      {super.key, required this.onTap, required this.child, this.scale = 0.975});

  @override
  State<SoftPress> createState() => _SoftPressState();
}

class _SoftPressState extends State<SoftPress> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _down && !_reduceMotion(context) ? widget.scale : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: InkWell(
        onTap: widget.onTap,
        onHighlightChanged: (v) {
          if (mounted && v != _down) setState(() => _down = v);
        },
        child: widget.child,
      ),
    );
  }
}

// ----------------------------------------------------------- 5. Card pop

/// Opens a dialog the smooth way: a dark backdrop fades in and the card rises
/// and grows into place. The dark backdrop also keeps the Close text readable.
Future<T?> showPopDialog<T>(BuildContext context, WidgetBuilder builder) {
  final reduce = _reduceMotion(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: const Color(0xE6000000),
    transitionDuration:
        reduce ? Duration.zero : const Duration(milliseconds: 340),
    pageBuilder: (ctx, _, __) => SafeArea(child: builder(ctx)),
    transitionBuilder: (ctx, anim, _, child) {
      final fade = anim.drive(CurveTween(curve: Curves.easeOutCubic));
      final pop = anim.drive(CurveTween(curve: Curves.easeOutBack));
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
              .animate(fade),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.88, end: 1).animate(pop),
            child: child,
          ),
        ),
      );
    },
  );
}
