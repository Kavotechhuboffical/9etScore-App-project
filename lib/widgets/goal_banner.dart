import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../goal_watch.dart';
import '../screens/match_screen.dart';
import '../services.dart';
import '../theme.dart';
import 'match_tile.dart';

/// Lays a small "GOAL" banner over [child] when a followed team scores while
/// the app is open. It slides in from the top, stays about 5 seconds, and goes
/// when tapped (opens the match) or swiped up. Several goals wait in line.
class GoalBannerHost extends StatefulWidget {
  final Widget child;
  const GoalBannerHost({super.key, required this.child});

  @override
  State<GoalBannerHost> createState() => _GoalBannerHostState();
}

class _GoalBannerHostState extends State<GoalBannerHost> {
  GoalEvent? _shown;
  bool _visible = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    goalWatch.addListener(_onGoal);
  }

  @override
  void dispose() {
    _timer?.cancel();
    goalWatch.removeListener(_onGoal);
    super.dispose();
  }

  void _onGoal() {
    final e = goalWatch.current;
    if (e == null || !mounted) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _shown = e;
      _visible = true;
    });
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 5), _hide);
  }

  /// Slides the banner away, then lets the next waiting goal show.
  void _hide() {
    _timer?.cancel();
    if (!mounted || !_visible) return;
    setState(() => _visible = false);
    Future<void>.delayed(const Duration(milliseconds: 280), () {
      if (mounted && !_visible) setState(() => _shown = null);
      goalWatch.dismiss();
    });
  }

  void _open() {
    final e = _shown;
    _hide();
    if (e == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MatchScreen(e.match)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = _shown;
    return Stack(
      children: [
        widget.child,
        if (e != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: AnimatedSlide(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  offset: _visible ? Offset.zero : const Offset(0, -1.6),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: _visible ? 1 : 0,
                    child: GestureDetector(
                      onTap: _open,
                      onVerticalDragEnd: (d) {
                        if ((d.primaryVelocity ?? 0) < 0) _hide();
                      },
                      child: _card(e),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _card(GoalEvent e) {
    final m = e.match;
    final minute = m.statusLabel;
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
        decoration: BoxDecoration(
          color: C.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.gold, width: 1.5),
          boxShadow: const [
            BoxShadow(
                color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 6)),
          ],
        ),
        child: Row(
          children: [
            TeamLogo(e.scorer.logo, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text('GOAL',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                              color: C.gold)),
                      const SizedBox(width: 8),
                      Text(minute,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: C.muted)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(e.scorer.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: C.ink)),
                  Text(
                      '${m.home.name} ${m.homeScore ?? 0} - ${m.awayScore ?? 0} ${m.away.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: C.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
