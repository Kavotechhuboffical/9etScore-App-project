import 'package:flutter/material.dart';

import '../theme.dart';

/// Makes everything inside gently pulse, like a loading placeholder.
class Pulse extends StatefulWidget {
  final Widget child;
  const Pulse({super.key, required this.child});

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(
        CurvedAnimation(parent: _c, curve: Curves.easeInOut),
      ),
      child: widget.child,
    );
  }
}

Color get _boneColor =>
    Color.alphaBlend(C.muted.withValues(alpha: 0.22), C.surface);

/// A grey placeholder shape.
Widget bone({double? width, double height = 12, double radius = 6}) {
  return Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: _boneColor,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

Widget _circle(double size) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: _boneColor, shape: BoxShape.circle),
    );

/// Placeholder for the Scores list.
class MatchListSkeleton extends StatelessWidget {
  const MatchListSkeleton({super.key});

  Widget _row(double a, double b) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: C.border)),
      ),
      child: Row(
        children: [
          SizedBox(width: 52, child: bone(width: 32, height: 12)),
          Expanded(
            child: Column(
              children: [
                Row(children: [
                  _circle(24),
                  const SizedBox(width: 10),
                  bone(width: a, height: 14),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  _circle(24),
                  const SizedBox(width: 10),
                  bone(width: b, height: 14),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _band(double w) => Container(
        width: double.infinity,
        color: C.adBg,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Align(
            alignment: Alignment.centerLeft, child: bone(width: w, height: 12)),
      );

  @override
  Widget build(BuildContext context) {
    return Pulse(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _band(120),
          _row(150, 120),
          _row(110, 140),
          _row(160, 100),
          _band(90),
          _row(130, 150),
          _row(100, 120),
          _row(140, 110),
          _row(120, 130),
        ],
      ),
    );
  }
}

/// Placeholder for a tab of the match page.
class MatchPageSkeleton extends StatelessWidget {
  const MatchPageSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Pulse(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          bone(height: 170, radius: 16),
          const SizedBox(height: 20),
          bone(width: 90, height: 14),
          const SizedBox(height: 14),
          for (var i = 0; i < 5; i++) ...[
            Row(
              children: [
                bone(width: 30, height: 12),
                const SizedBox(width: 16),
                _circle(20),
                const SizedBox(width: 14),
                Expanded(child: bone(height: 14)),
              ],
            ),
            const SizedBox(height: 22),
          ],
        ],
      ),
    );
  }
}

/// Placeholder for a standings table.
class TableSkeleton extends StatelessWidget {
  const TableSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Pulse(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          for (var i = 0; i < 10; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(
                children: [
                  bone(width: 18, height: 12),
                  const SizedBox(width: 18),
                  _circle(22),
                  const SizedBox(width: 12),
                  Expanded(child: bone(height: 14)),
                  const SizedBox(width: 24),
                  bone(width: 60, height: 12),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Placeholder for the Highlights pager.
class HighlightsSkeleton extends StatelessWidget {
  const HighlightsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Pulse(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: bone(radius: 18, height: double.infinity),
          ),
          const SizedBox(height: 16),
          bone(width: 220, height: 16),
          const SizedBox(height: 10),
          bone(width: 120, height: 12),
          const SizedBox(height: 30),
          bone(height: 220, radius: 18),
        ],
      ),
    );
  }
}

/// Placeholder rows while search results load (crest and a name).
class SearchRowsSkeleton extends StatelessWidget {
  final int rows;
  const SearchRowsSkeleton({super.key, this.rows = 4});

  @override
  Widget build(BuildContext context) {
    return Pulse(
      child: Column(
        children: [
          for (var i = 0; i < rows; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  _circle(28),
                  const SizedBox(width: 12),
                  Expanded(child: bone(height: 14)),
                  const SizedBox(width: 60),
                ],
              ),
            ),
        ],
      ),
    );
  }
}


/// Placeholder for the News tab.
class NewsSkeleton extends StatelessWidget {
  const NewsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Pulse(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          bone(height: 190, radius: 16),
          const SizedBox(height: 12),
          bone(height: 16),
          const SizedBox(height: 8),
          bone(width: 200, height: 16),
          const SizedBox(height: 22),
          for (var i = 0; i < 4; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        bone(height: 14),
                        const SizedBox(height: 8),
                        bone(width: 150, height: 14),
                        const SizedBox(height: 12),
                        bone(width: 70, height: 11),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  bone(width: 92, height: 70, radius: 12),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
