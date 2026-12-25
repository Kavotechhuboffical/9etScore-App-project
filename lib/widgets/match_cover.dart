import 'package:flutter/material.dart';

import '../theme.dart';

/// Our own cover behind the match header: a soft colour wash and pitch lines.
/// It is drawn in code, so it adds no picture to the app.
class MatchCoverPainter extends CustomPainter {
  final bool dark;
  const MatchCoverPainter({required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.save();
    canvas.clipRect(box);
    canvas.drawRect(
        box,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              C.primary.withAlpha(dark ? 80 : 45),
              C.primary.withAlpha(8),
              C.gold.withAlpha(dark ? 60 : 40),
            ],
          ).createShader(box));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = C.primary.withAlpha(dark ? 60 : 40);
    final mid = size.center(Offset.zero);
    final h = size.height;
    canvas.drawLine(Offset(mid.dx, 0), Offset(mid.dx, h), line);
    canvas.drawCircle(mid, h * 0.36, line);
    for (final x in [0.0, size.width - 46]) {
      canvas.drawRect(Rect.fromLTWH(x, h * 0.2, 46, h * 0.6), line);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(MatchCoverPainter old) => old.dark != dark;
}
