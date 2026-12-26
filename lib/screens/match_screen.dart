import '../widgets/haptic_refresh.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../match_detail.dart';
import '../widgets/ad_banner.dart';
import '../models.dart';
import '../push_sync.dart';
import '../services.dart';
import 'team_screen.dart';
import '../theme.dart';
import '../widgets/match_cover.dart';
import '../widgets/extras.dart';
import '../widgets/goal_score.dart';
import '../widgets/live_pulse.dart';
import '../widgets/match_tabs.dart';
import '../widgets/match_tile.dart';
import '../tips.dart' show tipsStore;
import '../widgets/share_card.dart';
import 'match_analysis_screen.dart';
import '../widgets/skeleton.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Match page: score header and tabs (Summary, Lineups, Form, Table, Stats).
/// The Form tab (recent form and last meetings) only shows when the feed has
/// something for this match.
class MatchScreen extends StatefulWidget {
  final MatchItem match;
  const MatchScreen(this.match, {super.key});

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen>
    with SingleTickerProviderStateMixin {
  static const _notReady =
      'Match details are not available right now. Pull down or tap Try again in a moment.';

  /// Tabs on show. Form is left out when there is nothing to show in it.
  List<String> get _tabs => [
        'Summary',
        'Lineups',
        if (_detail?.hasFormTab ?? false) 'Form',
        'Table',
        'Stats',
      ];

  late MatchItem _m;
  MatchDetail? _detail;
  bool _loading = true;
  String? _error;
  String _tab = 'Summary';
  int _req = 0;
  Timer? _timer;
  List<StandingRow>? _rows;
  String? _tableError;
  bool _tableStarted = false;
  /// 0 is the big header, 1 is the small one. It follows the finger.
  late final AnimationController _shrink =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 250));

  /// Which part of the Form tab is open, and which way the last move went.
  int _part = 0;
  final PageController _pages = PageController();
  int _slotCount = 0;
  final Object _heroScope = Object();

  @override
  void initState() {
    super.initState();
    _m = widget.match;
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && _m.isLive && settings.liveRefresh) {
        _load(force: true, silent: true);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _shrink.dispose();
    _pages.dispose();
    super.dispose();
  }

  Future<void> _load({bool force = false, bool silent = false}) async {
    final req = ++_req;
    var quiet = silent;
    // Saved details first: the page fills in at once, then refreshes quietly.
    if (!silent && _detail == null) {
      final saved = await api.cachedSummary(widget.match.id,
          leagueCode: widget.match.leagueCode);
      if (!mounted || req != _req) return;
      if (saved != null) {
        try {
          final d = MatchDetail.fromEspn(saved, widget.match);
          setState(() {
            _detail = d;
            _m = d.match;
            _loading = false;
            _error = null;
          });
          quiet = true;
        } catch (_) {
          // Unreadable saved copy: load fresh below.
        }
      }
    }
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final json = await api.summary(widget.match.id,
          leagueCode: widget.match.leagueCode, force: force);
      if (!mounted || req != _req) return;
      if (json == null) {
        setState(() {
          _loading = false;
          if (_detail == null) {
            _error = 'No details for this match yet. Please check back later.';
          }
        });
        return;
      }
      final d = MatchDetail.fromEspn(json, widget.match);
      setState(() {
        _detail = d;
        _m = d.match;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || req != _req) return;
      setState(() {
        _loading = false;
        if (_detail == null) _error = _notReady;
      });
    }
  }

  Future<void> _loadTable({bool force = false}) async {
    final code = _m.leagueCode;
    if (code.isEmpty) {
      setState(() => _rows = const []);
      return;
    }
    if (_rows == null) {
      final saved = await api.cachedStandings(code);
      if (!mounted) return;
      if (saved != null && saved.isNotEmpty) setState(() => _rows = saved);
    }
    try {
      final fresh = await api.standingsByCode(code, force: force);
      if (!mounted) return;
      setState(() {
        _rows = fresh;
        _tableError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        // A missing table is not a system problem: show the calm note.
        _rows ??= const [];
      });
    }
  }

  String get _dateText {
    final k = _m.kickoff;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(k.year, k.month, k.day);
    if (day == today) return 'Today';
    return '${_weekdays[k.weekday - 1]} ${k.day} ${_months[k.month - 1]}';
  }

  String get _statusText {
    if (_m.isHalfTime) return 'HALF TIME';
    if (_m.isLive) return _m.statusLabel;
    if (_m.isFinished) {
      final s = _m.statusLabel;
      return s == 'FT' ? 'FULL TIME' : s.toUpperCase();
    }
    return _dateText.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // A clear status bar, so the cover shows behind it.
      // White status bar icons over the night cover, the rest as usual.
      value: overlayStyle(dark: C.dark).copyWith(
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark),
      child: Scaffold(
        backgroundColor: C.bg,
        // Banner under the match details. It takes no space until it loads.
        bottomNavigationBar: Container(
          width: double.infinity,
          color: C.nav,
          // A Column that shrinks to the ad. (A Center here would grow to the
          // whole screen and cover the match page.)
          child: const SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [AdBanner()],
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              CustomPaint(
                painter: const MatchCoverPainter(),
                child: Padding(
                  padding:
                      EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
                  child: Column(children: [_topBar(), _header()]),
                ),
              ),
              _tabBar(),
              if (_tab == 'Form' && _parts.isNotEmpty) _partBar(),
              Expanded(
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: _pager(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Every page in order. The Form tab has one page for each of its parts.
  List<(String, int)> get _slots => [
        for (final name in _tabs)
          if (name == 'Form' && _parts.isNotEmpty)
            for (var i = 0; i < _parts.length; i++) (name, i)
          else
            (name, 0),
      ];

  int _slotOf(String name, int part) {
    final i = _slots.indexOf((name, part));
    return i < 0 ? 0 : i;
  }

  /// The page moves with the finger and stays where it is held.
  Widget _pager() {
    final slots = _slots;
    // A tab can appear after the details load, which moves the others along.
    if (_slotCount != slots.length) {
      _slotCount = slots.length;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pages.hasClients) {
          _pages.jumpToPage(_slotOf(_tab, _part));
        }
      });
    }
    return PageView.builder(
      controller: _pages,
      itemCount: slots.length,
      onPageChanged: (i) {
        final (name, part) = _slots[i];
        if (name == _tab && part == _part) return;
        _show(name, part);
      },
      itemBuilder: (_, i) => _body(slots[i].$1, slots[i].$2),
    );
  }

  /// The header shrinks little by little as the page is scrolled up, and
  /// grows again on the way down.
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || n.depth != 1) return false;
    if (n is ScrollUpdateNotification) {
      // Short pages keep the big header, so the page can never jump.
      final room = n.metrics.maxScrollExtent + _shrink.value * 80;
      if (room > 260 || _shrink.value > 0) {
        _shrink.value = (n.metrics.pixels / 160).clamp(0.0, 1.0).toDouble();
      }
    }
    return false;
  }

  void _select(String name, {int? part}) {
    final from = _tabs.indexOf(_tab);
    final to = _tabs.indexOf(name);
    final next = part ?? (name == 'Form' && to < from ? _parts.length - 1 : 0);
    if (name == _tab && next == _part) return;
    final old = _slotOf(_tab, _part);
    _show(name, next);
    if (!_pages.hasClients) return;
    final target = _slotOf(name, next);
    if ((target - old).abs() == 1) {
      _pages.animateToPage(target,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic);
    } else {
      _pages.jumpToPage(target);
    }
  }

  void _show(String name, int part) {
    HapticFeedback.selectionClick();
    setState(() {
      _tab = name;
      _part = part;
      if (name == 'Table' && !_tableStarted) {
        _tableStarted = true;
        _loadTable();
      }
    });
    _shrink.animateTo(0, curve: Curves.easeOut);
  }

  /// The parts of the Form tab: home team, away team, meetings.
  List<String> get _parts {
    final d = _detail;
    if (d == null) return const [];
    return [
      if (d.hasForm) ...[_m.home.name, _m.away.name],
      if (d.hasMeetings) 'Meetings',
    ];
  }

  Widget _partBar() {
    final parts = _parts;
    final n = parts.length;
    return Stack(
      children: [
        Positioned.fill(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(height: 1, color: C.border),
          ),
        ),
        // The line under the chosen name stretches toward the next one.
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 2,
          child: _StretchLine(index: _part, count: n, color: C.primary),
        ),
        Row(
          children: [
            for (var i = 0; i < n; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _select('Form', part: i),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 12, 6, 12),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 220),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                _part == i ? FontWeight.w700 : FontWeight.w500,
                            color: _part == i ? C.primary : C.muted),
                        child: Text(parts[i]),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// One header that slides from the big shape to the small one.
  Widget _header() {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          animation: _shrink,
          builder: (context, _) {
            final t = _shrink.value;
            final w = box.maxWidth;
            double mix(double a, double b, [double? at]) =>
                a + (b - a) * (at ?? t);
            final early = 1 - (1 - t) * (1 - t);
            final slow = t * t;
            final started = !_m.notStarted;
            final big = started
                ? '${_m.homeScore ?? 0} - ${_m.awayScore ?? 0}'
                : _m.statusLabel;
            final scoreW = mix(124, 100);
            final bigCol = (w - 40 - 124) / 2;
            final smallName = (w - 40 - 100) / 2 - 34;
            final logo = mix(52, 28);
            final logoX = mix(20 + bigCol / 2, 34);
            final nameW = mix(bigCol, smallName, early);
            final nameX = mix(20, 54, early);

            List<Widget> side(Team team, bool home) => [
                  Positioned(
                    left: home ? logoX - logo / 2 : null,
                    right: home ? null : logoX - logo / 2,
                    top: mix(10, 9),
                    width: logo,
                    height: logo,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => openTeam(context, team, _m.leagueCode,
                          heroTag: (_heroScope, team.id)),
                      child: Hero(
                          tag: (_heroScope, team.id),
                          child: TeamLogo(team.logo, size: logo)),
                    ),
                  ),
                  Positioned(
                    left: home ? nameX : null,
                    right: home ? null : nameX,
                    top: mix(70, 14, slow),
                    width: nameW,
                    child: Hero(
                      tag: ((_heroScope, team.id), 'name'),
                      child: Material(
                        type: MaterialType.transparency,
                        child: Align(
                          alignment: Alignment(
                              mix(0, home ? -1 : 1, early), 0),
                          // Smaller text for a long name, so a word is never
                          // split across two lines.
                          child: Builder(builder: (context) {
                            final style = DefaultTextStyle.of(context)
                                .style
                                .merge(TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: coverInk));
                            return Text(team.name,
                                textAlign: t < 0.5
                                    ? TextAlign.center
                                    : (home ? TextAlign.start : TextAlign.end),
                                maxLines: t < 0.5 ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                style: style.copyWith(
                                    fontSize: _nameSize(
                                        context, team.name, style, nameW,
                                        wholeName: t >= 0.5)));
                          }),
                        ),
                      ),
                    ),
                  ),
                ];

            return SizedBox(
              width: w,
              height: mix(132, 52),
              child: Stack(
                children: [
                  ...side(_m.home, true),
                  ...side(_m.away, false),
                  Positioned(
                    left: (w - scoreW) / 2,
                    width: scoreW,
                    top: mix(14, 5),
                    // Shrinks to fit, so a long time like 5:00pm never breaks.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topCenter,
                      child: PopScore(
                        text: big,
                        home: started ? _m.homeScore : null,
                        away: started ? _m.awayScore : null,
                        animate: _m.isLive,
                        style: TextStyle(
                          fontSize: mix(started ? 38 : 28, 20),
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                          color: coverInk,
                        ),
                        status: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // The date is already under the league name.
                              if (_m.state != 'pre')
                                LivePulse(
                                active: _m.isLive && !_m.isHalfTime,
                                child: Text(_statusText,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: mix(12, 10),
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: mix(1.2, 1),
                                      color: _m.isLive && !_m.isHalfTime
                                          ? C.danger
                                          : coverMuted,
                                    )),
                              ),
                              if (_m.state == 'pre' && t < 0.3)
                                KickoffCountdown(_m.kickoff),
                            ]),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// The text size at which the longest word of [name] (or the whole name,
  /// when it has one line) fits in [width]. Never above 14 or below 10.
  double _nameSize(
      BuildContext context, String name, TextStyle style, double width,
      {required bool wholeName}) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    var widest = 0.0;
    for (final part in wholeName ? [name] : name.split(RegExp(r'[\s-]+'))) {
      painter.text = TextSpan(text: part, style: style);
      painter.layout();
      if (painter.width > widest) widest = painter.width;
    }
    painter.dispose();
    if (widest <= width - 2) return 14;
    return (14 * (width - 2) / widest).clamp(10.0, 14.0).toDouble();
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back, color: coverInk),
          ),
          Expanded(
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(api.leagueName(_m.leagueCode),
                      maxLines: 1,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: coverInk)),
                ),
                Text(_dateText,
                    style: TextStyle(fontSize: 12, color: coverMuted)),
              ],
            ),
          ),
          if (!_m.isFinished)
            ValueListenableBuilder<Map<String, int>>(
              valueListenable: matchBells,
              builder: (context, bells, _) {
                final on = bells.containsKey(_m.id);
                return IconButton(
                  tooltip: on ? 'Turn off match alerts' : 'Alert me for this match',
                  onPressed: () => toggleMatchBell(_m.id),
                  icon: Icon(
                      on ? Icons.notifications : Icons.notifications_none,
                      color: on ? C.gold : coverInk),
                );
              },
            ),
          // Three dots after the bell; the menu holds Share.
          PopupMenuButton<String>(
            tooltip: 'More',
            color: C.surface,
            icon: const Icon(Icons.more_vert, color: coverInk),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: C.border),
            ),
            onSelected: (v) {
              if (v == 'share') {
                showShareCard(
                  context,
                  _m,
                  homeScorers: _detail?.scorersFor(_m.home.id) ?? const [],
                  awayScorers: _detail?.scorersFor(_m.away.id) ?? const [],
                );
              } else if (v == 'analysis') {
                final d = _detail;
                if (d == null || !d.hasFormTab) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text(
                          'Analysis is not available for this match yet.')));
                  return;
                }
                Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => MatchAnalysisScreen(_m, d)));
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                value: 'share',
                child: Row(
                  children: [
                    Icon(Icons.ios_share, size: 20, color: C.ink),
                    const SizedBox(width: 12),
                    Text('Share',
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: C.ink)),
                  ],
                ),
              ),
              // Follows the Tips switch: if Tips is turned off, so is this.
              if (tipsStore.enabled)
                PopupMenuItem<String>(
                  value: 'analysis',
                  child: Row(
                    children: [
                      Icon(Icons.insights_outlined, size: 20, color: C.ink),
                      const SizedBox(width: 12),
                      Text('Match analysis',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: C.ink)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tabBar() {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: C.border)),
      ),
      child: Row(
        children: [
          for (final name in _tabs)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _select(name),
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: _tab == name ? C.primary : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(name,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _tab == name ? C.primary : C.muted,
                      )),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _body(String name, int part) {
    // The table has its own feed, so it works even without match details.
    if (name == 'Table') {
      return HapticRefresh(
        onRefresh: () => _loadTable(force: true),
        child: TableTab(
          match: _m,
          rows: _rows,
          error: _tableError,
          onRetry: () {
            setState(() => _tableError = null);
            _loadTable(force: true);
          },
        ),
      );
    }
    final d = _detail;
    if (d == null) {
      if (_loading) return const MatchPageSkeleton();
      return ErrorView(_error ?? _notReady,
          onRetry: () => _load(force: true));
    }
    final Widget tab;
    switch (name) {
      case 'Lineups':
        tab = LineupsTab(match: _m, detail: d);
      case 'Form':
        // Form can vanish after a refresh: fall back to the summary.
        tab = d.hasFormTab
            ? FormTab(match: _m, detail: d, part: part)
            : SummaryTab(match: _m, detail: d);
      case 'Stats':
        tab = StatsTab(match: _m, detail: d);
      default:
        tab = SummaryTab(match: _m, detail: d);
    }
    return HapticRefresh(
      onRefresh: () => _load(force: true),
      child: tab,
    );
  }
}


/// The line under the chosen name. The edge that leads moves quickly and the
/// edge behind follows slowly, so the line stretches and then shrinks.
class _StretchLine extends StatefulWidget {
  final int index;
  final int count;
  final Color color;
  const _StretchLine(
      {required this.index, required this.count, required this.color});

  @override
  State<_StretchLine> createState() => _StretchLineState();
}

class _StretchLineState extends State<_StretchLine> {
  bool _toRight = true;

  @override
  void didUpdateWidget(_StretchLine old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _toRight = widget.index > old.index;
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.count;
    final left = widget.index / n;
    final right = (n - 1 - widget.index) / n;
    const fast = Duration(milliseconds: 180);
    const slow = Duration(milliseconds: 340);
    return LayoutBuilder(
      builder: (context, box) => TweenAnimationBuilder<double>(
        tween: Tween<double>(end: left),
        duration: _toRight ? slow : fast,
        curve: _toRight ? Curves.easeInOut : Curves.easeOut,
        builder: (context, l, _) => TweenAnimationBuilder<double>(
          tween: Tween<double>(end: right),
          duration: _toRight ? fast : slow,
          curve: _toRight ? Curves.easeOut : Curves.easeInOut,
          builder: (context, r, _) => Padding(
            padding: EdgeInsets.only(
                left: l * box.maxWidth, right: r * box.maxWidth),
            child: ColoredBox(color: widget.color),
          ),
        ),
      ),
    );
  }
}
