import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Three animated pages shown once, before the first-run team picker.
class TutorialScreen extends StatefulWidget {
  final VoidCallback onDone;
  const TutorialScreen({super.key, required this.onDone});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

const _pages = [
  (
    'Follow from any match',
    'Press and hold a match to follow either team.'
  ),
  ('See any day', 'Tap a date, or the calendar, to see matches from another day.'),
  (
    'Scores on your home screen',
    'Press and hold your home screen, tap Widgets, then choose 9etScore.'
  ),
];

/// Value at time [t] (0 to 1), moving smoothly between (time, value) points.
double _at(double t, List<(double, double)> points) {
  for (var i = 1; i < points.length; i++) {
    final (t0, v0) = points[i - 1];
    final (t1, v1) = points[i];
    if (t <= t1) {
      final p = Curves.easeInOut.transform(((t - t0) / (t1 - t0)).clamp(0.0, 1.0));
      return v0 + (v1 - v0) * p;
    }
  }
  return points.last.$2;
}

class _TutorialScreenState extends State<TutorialScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim =
      AnimationController(vsync: this, duration: const Duration(seconds: 6));
  final _pager = PageController();
  int _page = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // With animations switched off on the phone, show one still picture.
    if (MediaQuery.of(context).disableAnimations) {
      _anim
        ..stop()
        ..value = 0.8;
    } else if (!_anim.isAnimating) {
      _anim.repeat();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    _pager.dispose();
    super.dispose();
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_page == _pages.length - 1) {
      widget.onDone();
    } else {
      _pager.nextPage(
          duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(dark: dark),
      child: Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: widget.onDone,
                  child: Text('Skip', style: TextStyle(color: C.muted)),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _pager,
                  onPageChanged: (i) {
                    setState(() => _page = i);
                    if (_anim.isAnimating) {
                      _anim
                        ..reset()
                        ..repeat();
                    }
                  },
                  children: [for (var i = 0; i < _pages.length; i++) _slide(i)],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _pages.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _page ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _page ? C.primary : C.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: _next,
                    child: Text(
                        _page == _pages.length - 1 ? 'Get started' : 'Next',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _slide(int i) {
    final (title, text) = _pages[i];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: 342,
                  height: 400,
                  child: AnimatedBuilder(
                    animation: _anim,
                    builder: (context, _) => switch (i) {
                      0 => _follow(_anim.value),
                      1 => _day(_anim.value),
                      _ => _widgetDemo(_anim.value),
                    },
                  ),
                ),
              ),
            ),
          ),
          Text(title,
              style: TextStyle(
                  fontSize: 28, fontWeight: FontWeight.w800, color: C.ink)),
          const SizedBox(height: 8),
          Text(text,
              style: TextStyle(fontSize: 16, height: 1.45, color: C.muted)),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- pictures

  Widget _card(double top, List<Widget> children, {Color? color}) => Positioned(
        left: 0,
        right: 0,
        top: top,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: color ?? C.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.border),
          ),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children),
        ),
      );

  Widget _line(String name, Widget end) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [_label(name), end],
        ),
      );

  Widget _label(String text, {Color? color}) => Text(text,
      style: TextStyle(
          fontSize: 16, fontWeight: FontWeight.w600, color: color ?? C.ink));

  List<Widget> _match(String home, String h, String away, String a) => [
        _line(home, _label(h, color: C.primary)),
        _line(away, _label(a)),
      ];

  Widget _finger(double left, double top) => Positioned(
        left: left,
        top: top,
        child: const ExcludeSemantics(
            child: Text('👆', style: TextStyle(fontSize: 44))),
      );

  /// Hold a match, the sheet slides up, tap the star.
  Widget _follow(double t) {
    final held = _at(t, [(0, 0), (.18, 0), (.28, 1), (.85, 1), (.95, 0)]);
    final sheet = _at(t, [(0, 0), (.35, 0), (.45, 1), (.9, 1), (1, 0)]);
    Widget star(bool on) => Icon(on ? Icons.star : Icons.star_border,
        size: 26, color: on ? C.gold : C.muted);
    return Stack(children: [
      _card(20, _match('Manchester City', '5', 'Bradford City', '0'),
          color: Color.lerp(C.surface, C.primarySoft, held)),
      Positioned.fill(
        child: Opacity(
          opacity: sheet,
          child: Transform.translate(
            offset: Offset(0, 60 * (1 - sheet)),
            child: Stack(children: [
              _card(190, [
                _label('Follow a team'),
                const SizedBox(height: 10),
                _line('Manchester City', star(t > .64)),
                _line('Bradford City', star(false)),
              ]),
            ]),
          ),
        ),
      ),
      _finger(
        _at(t, [(0, 260), (.15, 150), (.4, 150), (.58, 290), (.85, 290), (1, 260)]),
        _at(t, [(0, 300), (.15, 60), (.4, 60), (.58, 260), (.85, 260), (1, 300)]),
      ),
    ]);
  }

  /// Tap the calendar, pick a day, the date row and the matches change.
  Widget _day(double t) {
    final calendar = _at(t, [(0, 0), (.22, 0), (.28, 1), (.62, 1), (.7, 0)]);
    final changed = t > .65 && t < .96;
    final days = changed
        ? const ['Tomorrow', 'Thu 24', 'Fri 25']
        : const ['Yesterday', 'Today', 'Tomorrow'];
    Widget date(String name, bool on) => Expanded(
          child: Center(
            child: Container(
              padding: const EdgeInsets.fromLTRB(2, 6, 2, 5),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                      color: on ? C.primary : Colors.transparent, width: 2.5),
                ),
              ),
              child: _label(name, color: on ? C.ink : C.muted),
            ),
          ),
        );
    return Stack(children: [
      Positioned(
        top: 8,
        left: 0,
        right: 0,
        height: 44,
        child: Row(children: [
          for (var i = 0; i < days.length; i++) date(days[i], i == 1),
          SizedBox(
            width: 48,
            child: Icon(Icons.calendar_today_outlined,
                size: 22, color: C.ink),
          ),
        ]),
      ),
      _card(
          250,
          changed
              ? _match('Arsenal', '2', 'Chelsea', '1')
              : _match('Manchester City', '5', 'Bradford City', '0')),
      Positioned.fill(
        child: Opacity(
          opacity: calendar,
          child: Stack(children: [
            _card(75, [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var d = 20; d < 27; d++)
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: d == 24 && t > .53
                            ? C.primary
                            : Colors.transparent,
                      ),
                      child: _label('$d',
                          color: d == 24 && t > .53 ? C.onPrimary : C.ink),
                    ),
                ],
              ),
            ]),
          ]),
        ),
      ),
      _finger(
        _at(t, [(0, 250), (.15, 296), (.3, 296), (.5, 196), (.7, 196), (1, 250)]),
        _at(t, [(0, 320), (.15, 30), (.3, 30), (.5, 110), (.7, 110), (1, 320)]),
      ),
    ]);
  }

  /// Hold the home screen and the widget appears.
  Widget _widgetDemo(double t) {
    final shown = _at(t, [(0, 0), (.35, 0), (.48, 1), (.92, 1), (1, 0)]);
    return Stack(children: [
      for (final top in const [240.0, 320.0])
        for (var i = 0; i < 4; i++)
          Positioned(
            left: 20 + i * 84,
            top: top,
            width: 52,
            height: 52,
            child: DecoratedBox(
              decoration: BoxDecoration(
                  color: C.border, borderRadius: BorderRadius.circular(14)),
            ),
          ),
      Positioned.fill(
        child: Opacity(
          opacity: shown,
          child: Transform.scale(
            scale: 0.6 + 0.4 * shown,
            child: Stack(children: [
              _card(30, [
                _label('9etScore', color: C.primary),
                const SizedBox(height: 8),
                ..._match('Manchester City', '5', 'Bradford City', '0'),
              ]),
            ]),
          ),
        ),
      ),
      _finger(
        _at(t, [(0, 260), (.2, 150), (.45, 150), (.65, 260)]),
        _at(t, [(0, 330), (.2, 100), (.45, 100), (.65, 330)]),
      ),
    ]);
  }
}
