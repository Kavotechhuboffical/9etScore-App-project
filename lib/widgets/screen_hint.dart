import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';

/// A small animated how-to box, shown the first time a tab is opened.
const _hints = <String, (String, List<String>)>{
  'tips': (
    'Using Tips',
    [
      'Swipe left or right to change between Safe and Bold.',
      'Tap a match to see the analysis behind the tip.',
      'Tap “30 days” to see which past tips won or lost.',
    ]
  ),
  'highlights': (
    'Using Highlights',
    ['Swipe up for the next video.', 'Tap the picture to play it.']
  ),
  'tables': ('Follow a team', ['Press and hold a team to follow it.']),
};

bool _open = false;

/// Shows the box for [tab] once. Does nothing for tabs without one.
Future<void> maybeShowScreenHint(BuildContext context, String tab) async {
  if (_open || !_hints.containsKey(tab)) return;
  _open = true;
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('hint_$tab') ?? false) return;
    // Not over another page (for example a tip opened from a notification).
    if (!context.mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    await showDialog<void>(
        context: context, builder: (_) => _HintBox(tab: tab));
    await prefs.setBool('hint_$tab', true);
  } finally {
    _open = false;
  }
}

class _HintBox extends StatefulWidget {
  final String tab;
  const _HintBox({required this.tab});

  @override
  State<_HintBox> createState() => _HintBoxState();
}

class _HintBoxState extends State<_HintBox>
    with SingleTickerProviderStateMixin {
  late final int _count = _hints[widget.tab]!.$2.length;
  late final AnimationController _anim = AnimationController(
      vsync: this, duration: Duration(milliseconds: 2500 * _count));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _anim.stop();
    } else if (!_anim.isAnimating) {
      _anim.repeat();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (title, steps) = _hints[widget.tab]!;
    return Dialog(
      backgroundColor: C.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: AnimatedBuilder(
          animation: _anim,
          builder: (context, _) {
            final at = _anim.value * _count;
            final step = at.floor().clamp(0, _count - 1);
            // 0 to 1 inside the current step. A still picture shows the end.
            final t = _anim.isAnimating ? at - step : 0.8;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: C.ink)),
                const SizedBox(height: 14),
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                        width: 240,
                        height: 150,
                        child: ExcludeSemantics(child: _picture(step, t))),
                  ),
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < _count; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(steps[i],
                        style: TextStyle(
                            fontSize: 14,
                            height: 1.35,
                            fontWeight:
                                i == step ? FontWeight.w700 : FontWeight.w400,
                            color: i == step ? C.ink : C.muted)),
                  ),
                const SizedBox(height: 6),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Got it'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _text(String s, {Color? color}) => Text(s,
      style: TextStyle(
          fontSize: 14, fontWeight: FontWeight.w700, color: color ?? C.ink));

  Widget _box(Widget child, {Color? color}) => Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color ?? C.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C.border),
        ),
        child: child,
      );

  Widget _at(double left, double top, double width, double height, Widget c) =>
      Positioned(
          left: left, top: top, width: width, height: height, child: c);

  Widget _picture(int step, double t) {
    // How far the gesture has gone, and whether it has had its effect.
    final move = Curves.easeInOut.transform(((t - .2) / .4).clamp(0.0, 1.0));
    final done = t > .55;
    final children = <Widget>[];
    var finger = const Offset(110, 70);

    switch ('${widget.tab}$step') {
      case 'tips0': // swipe between Safe and Bold
        children.addAll([
          _at(40, 10, 70, 30,
              _text('Safe', color: done ? C.muted : C.primary)),
          _at(140, 10, 70, 30,
              _text('Bold', color: done ? C.primary : C.muted)),
          _at(0, 45, 240, 60,
              _box(_text(done ? 'Over 2.5 goals' : 'Over 1.5 goals'))),
        ]);
        finger = Offset(180 - 130 * move, 75);
      case 'tips1': // tap a match
        children.add(_at(0, 10, 240, 55, _box(_text('Arsenal  v  Chelsea'))));
        if (done) {
          children.add(_at(0, 75, 240, 70,
              _box(_text('Why this tip', color: C.primary),
                  color: C.primarySoft)));
        }
        finger = Offset(150, 110 - 80 * move);
      case 'tips2': // the record
        children.add(
            _at(60, 5, 120, 36, _box(_text('30 days  ›', color: C.primary))));
        if (done) {
          children.addAll([
            _at(0, 55, 240, 40, _box(_text('✓  Won', color: C.primary))),
            _at(0, 102, 240, 40, _box(_text('✕  Lost', color: C.muted))),
          ]);
        }
        finger = Offset(130, 100 - 78 * move);
      case 'highlights0': // swipe up
        children.add(_at(20, 10 - 130 * move, 200, 110,
            _box(_text('Video 1'))));
        children.add(_at(20, 140 - 130 * move, 200, 110,
            _box(_text('Video 2', color: C.primary))));
        finger = Offset(180, 95 - 70 * move);
      case 'highlights1': // tap to play
        children.add(_at(
            20,
            10,
            200,
            120,
            _box(Icon(done ? Icons.pause_circle : Icons.play_circle,
                size: done ? 64 : 48, color: C.primary))));
        finger = Offset(180 - 65 * move, 110 - 40 * move);
      default: // tables: press and hold a team
        children.add(_at(
            0,
            45,
            240,
            60,
            _box(
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _text('1   Arsenal   '),
                    Icon(done ? Icons.star : Icons.star_border,
                        color: done ? C.gold : C.muted),
                  ],
                ),
                color: move > .9 ? C.primarySoft : null)));
        finger = Offset(180 - 90 * move, 110 - 35 * move);
    }

    return Stack(clipBehavior: Clip.hardEdge, children: [
      ...children,
      Positioned(
          left: finger.dx,
          top: finger.dy,
          child: const Text('👆', style: TextStyle(fontSize: 36))),
    ]);
  }
}
