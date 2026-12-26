import 'package:flutter/material.dart';

import '../theme.dart';

/// Words on the cover: white on the night scene, dark on the day scene.
Color get coverInk => C.dark ? Colors.white : C.ink;
Color get coverMuted => C.dark ? const Color(0xFFD5DEEA) : const Color(0xFF45536B);

/// Stadium lights: a sky, two floodlights and a glow on the pitch. Night in
/// dark mode, day in light mode.
/// It is drawn in code, so it adds no picture to the app.
class MatchCoverPainter extends CustomPainter {
  final bool dark;
  const MatchCoverPainter({required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()
      ..color = dark ? const Color(0xFF071226) : const Color(0xFFDCEBFA));
    final beam = Paint()
      ..color = dark ? const Color(0x219CC4FF) : const Color(0x80FFFFFF);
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
            ..shader = RadialGradient(
                colors: dark
                    ? const [Color(0x99BFD9FF), Color(0x00BFD9FF)]
                    : const [Color(0xFFFFFFFF), Color(0x00FFFFFF)])
                .createShader(lamp));
    }
    final glow = Rect.fromCenter(
        center: Offset(w / 2, h), width: w * 1.3, height: h * .36);
    canvas.drawOval(
        glow,
        Paint()
          ..color = dark ? const Color(0x3819A796) : const Color(0x4022A86B));
    canvas.restore();
  }

  @override
  bool shouldRepaint(MatchCoverPainter old) => old.dark != dark;
}
