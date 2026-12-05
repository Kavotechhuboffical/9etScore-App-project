import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Shown for a moment when the app opens: the FT logo, the name and a thin
/// loading bar (same layout as the Grabit splash).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bar = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(dark: C.dark),
      child: Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          // Full width, so the column is centred on the screen.
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Spacer(flex: 5),
                Container(
                  width: 104,
                  height: 104,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D2D42),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: C.border, width: 2),
                  ),
                  child: const CustomPaint(painter: _LogoPainter()),
                ),
                const SizedBox(height: 22),
                Text(
                  'Fulltime',
                  style: TextStyle(
                    color: C.ink,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Live scores, tables and highlights',
                  style: TextStyle(color: C.muted, fontSize: 14),
                ),
                const Spacer(flex: 6),
                SizedBox(
                  width: 160,
                  height: 3,
                  child: AnimatedBuilder(
                    animation: _bar,
                    builder: (context, _) => CustomPaint(
                      painter: _BarPainter(_bar.value),
                    ),
                  ),
                ),
                const SizedBox(height: 56),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A thin track with a bright piece sliding along it.
class _BarPainter extends CustomPainter {
  const _BarPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(2)),
      Paint()..color = C.border,
    );
    final w = size.width * 0.35;
    final x = (size.width + w) * t - w;
    final left = x.clamp(0.0, size.width).toDouble();
    final right = (x + w).clamp(0.0, size.width).toDouble();
    if (right > left) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(left, 0, right, size.height),
          const Radius.circular(2),
        ),
        Paint()..color = C.primary,
      );
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.t != t;
}

/// The app icon (teal FT with a gold underline), drawn on a 1024 grid so no
/// image file is needed.
class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 1024, size.height / 1024);
    final teal = Paint()..color = const Color(0xFF1BB3A6);

    // F
    canvas.drawRect(const Rect.fromLTRB(237, 264, 324, 631), teal);
    canvas.drawRect(const Rect.fromLTRB(237, 264, 486, 335), teal);
    canvas.drawRect(const Rect.fromLTRB(324, 428, 470, 497), teal);
    // T
    canvas.drawRect(const Rect.fromLTRB(505, 264, 814, 335), teal);
    canvas.drawRect(const Rect.fromLTRB(616, 264, 703, 631), teal);

    // Gold underline
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(296, 721, 728, 757),
        const Radius.circular(18),
      ),
      Paint()..color = const Color(0xFFC89A3A),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LogoPainter old) => false;
}
