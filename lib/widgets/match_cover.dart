import 'package:flutter/material.dart';

/// Words on the cover. It is a night scene in light and dark mode alike.
const Color coverInk = Colors.white;
const Color coverMuted = Color(0xFFD5DEEA);

/// Stadium lights: a night sky, two floodlights and a teal glow on the pitch.
/// It is drawn in code, so it adds no picture to the app.
class MatchCoverPainter extends CustomPainter {
  const MatchCoverPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF071226));
    final beam = Paint()..color = const Color(0x219CC4FF);
    canvas.drawPath(
        Path()..addPolygon([Offset(w * .08, 0), Offset(-w * .10, h), Offset(w * .44, h)], true),
        beam);
    canvas.drawPath(
        Path()..addPolygon([Offset(w * .92, 0), Offset(w * .56, h), Offset(w * 1.10, h)], true),
        beam);
    for (final x in [w * .08, w * .92]) {
      final lamp = Rect.fromCircle(center: Offset(x, 4), radius: 48);
      canvas.drawCircle(
          lamp.center,
          48,
          Paint()
            ..shader = const RadialGradient(
                    colors: [Color(0x99BFD9FF), Color(0x00BFD9FF)])
                .createShader(lamp));
    }
    final glow = Rect.fromCenter(
        center: Offset(w / 2, h), width: w * 1.3, height: h * .36);
    canvas.drawOval(glow, Paint()..color = const Color(0x3819A796));
    canvas.restore();
  }

  @override
  bool shouldRepaint(MatchCoverPainter old) => false;
}
