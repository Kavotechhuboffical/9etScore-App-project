import 'dart:async';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'match_tile.dart';

/// The strongest colour of a club badge. Null when it cannot be read.
Future<Color?> badgeColour(String url) async {
  try {
    final done = Completer<ui.Image>();
    final stream = CachedNetworkImageProvider(url, maxWidth: 80)
        .resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener((info, _) {
      if (!done.isCompleted) done.complete(info.image.clone());
      stream.removeListener(listener);
    }, onError: (e, _) {
      if (!done.isCompleted) done.completeError(e);
      stream.removeListener(listener);
    });
    stream.addListener(listener);
    final image = await done.future.timeout(const Duration(seconds: 12));
    final data = await image.toByteData();
    image.dispose();
    if (data == null) return null;
    // Sort the colourful pixels into 12 groups and take the biggest group.
    final count = List<int>.filled(12, 0);
    final sum = List.generate(12, (_) => [0, 0, 0]);
    for (var i = 0; i + 3 < data.lengthInBytes; i += 4) {
      final r = data.getUint8(i), g = data.getUint8(i + 1);
      final b = data.getUint8(i + 2);
      if (data.getUint8(i + 3) < 200) continue;
      final hsv = HSVColor.fromColor(Color.fromARGB(255, r, g, b));
      // White, black, grey and gold trim do not make a good cover.
      if (hsv.saturation < 0.45 || hsv.value < 0.25) continue;
      if (hsv.hue > 35 && hsv.hue < 65) continue;
      final k = (hsv.hue / 30).floor() % 12;
      count[k]++;
      sum[k][0] += r;
      sum[k][1] += g;
      sum[k][2] += b;
    }
    var best = 0;
    for (var k = 1; k < 12; k++) {
      if (count[k] > count[best]) best = k;
    }
    final n = count[best];
    if (n == 0) return null;
    return Color.fromARGB(
        255, sum[best][0] ~/ n, sum[best][1] ~/ n, sum[best][2] ~/ n);
  } catch (_) {
    return null;
  }
}

/// Behind the team header: a wash of the club colour, a dot matrix that fades
/// downwards, and the badge large and faint on both sides.
class TeamCover extends StatelessWidget {
  final Color top;
  final Color bottom;
  final Color dot;
  final String? logo;
  final Animation<double> intro;
  final Widget child;
  const TeamCover(
      {super.key,
      required this.top,
      required this.bottom,
      required this.dot,
      required this.logo,
      required this.intro,
      required this.child});

  Widget _side(bool left) {
    final move = CurvedAnimation(parent: intro, curve: Curves.easeOutCubic);
    return Positioned(
      left: left ? -76 : null,
      right: left ? null : -76,
      top: 90,
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0, end: 0.05).animate(move),
          child: SlideTransition(
            position:
                Tween(begin: Offset(left ? -0.35 : 0.35, 0), end: Offset.zero)
                    .animate(move),
            child: TeamLogo(logo, size: 170),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ),
      ),
      child: ClipRect(
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _Dots(dot))),
            if (logo != null) ...[_side(true), _side(false)],
            SizedBox(width: double.infinity, child: child),
          ],
        ),
      ),
    );
  }
}

class _Dots extends CustomPainter {
  final Color color;
  const _Dots(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (var y = 6.0; y < size.height; y += 14) {
      final fade = 1 - y / size.height;
      paint.color = color.withAlpha((90 * fade).round());
      for (var x = 6.0; x < size.width; x += 14) {
        canvas.drawCircle(Offset(x, y), 1.3, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.color != color;
}
