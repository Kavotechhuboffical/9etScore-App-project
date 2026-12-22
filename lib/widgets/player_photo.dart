import 'package:flutter/material.dart';

/// A player's round photo, or a plain head and shoulders avatar when there is
/// no photo (also shown while the photo is loading).
class PlayerPhoto extends StatelessWidget {
  final String id;
  final double size;

  /// A photo address from the feed. Without one, ESPN's standard headshot
  /// address for [id] is used.
  final String? url;
  final Color? ring;
  const PlayerPhoto(this.id,
      {super.key, this.size = 40, this.url, this.ring});

  @override
  Widget build(BuildContext context) {
    final avatar = CustomPaint(
        size: Size.square(size), painter: const _AvatarPainter());
    final src = url ??
        (id.isEmpty
            ? null
            : 'https://a.espncdn.com/i/headshots/soccer/players/full/$id.png');
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
          shape: BoxShape.circle, color: Color(0xFFE3E5EA)),
      foregroundDecoration: ring == null
          ? null
          : BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: ring!, width: 2)),
      child: src == null
          ? avatar
          : Image.network(
              src,
              width: size,
              height: size,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (_, __, ___) => avatar,
              frameBuilder: (_, child, frame, sync) =>
                  sync || frame != null ? child : avatar,
            ),
    );
  }
}

class _AvatarPainter extends CustomPainter {
  const _AvatarPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    // Head.
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(w * 0.5, w * 0.40),
            width: w * 0.40,
            height: w * 0.46),
        Paint()..color = const Color(0xFFFFFFFF));
    // Shoulders in a dark shirt.
    final body = Path()
      ..moveTo(w * 0.10, w)
      ..quadraticBezierTo(w * 0.14, w * 0.68, w * 0.38, w * 0.65)
      ..lineTo(w * 0.50, w * 0.76)
      ..lineTo(w * 0.62, w * 0.65)
      ..quadraticBezierTo(w * 0.86, w * 0.68, w * 0.90, w)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFF3F434C));
  }

  @override
  bool shouldRepaint(covariant _AvatarPainter old) => false;
}
