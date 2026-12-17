import '../widgets/haptic_refresh.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../match_detail.dart';
import '../widgets/ad_banner.dart';
import '../models.dart';
import '../services.dart';
import 'team_screen.dart';
import '../theme.dart';
import '../widgets/extras.dart';
import '../widgets/goal_score.dart';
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

class _MatchScreenState extends State<MatchScreen> {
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
  bool _compact = false;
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
      value: overlayStyle(dark: C.dark),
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
          child: Column(
            children: [
              _topBar(),
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: _compact ? _compactHeader() : _scoreHeader(),
              ),
              _tabBar(),
              Expanded(
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: _body(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Header shrinks once the page is scrolled, but the score stays visible.
  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || n.depth != 0) return false;
    if (n is ScrollUpdateNotification) {
      final o = n.metrics.pixels;
      // Only collapse when there is plenty to scroll, so shrinking the
      // header can never make the page jump back and forth.
      if (!_compact && o > 48 && n.metrics.maxScrollExtent > 200) {
        setState(() => _compact = true);
      } else if (_compact && o < 8) {
        setState(() => _compact = false);
      }
    }
    return false;
  }

  Widget _compactHeader() {
    final started = !_m.notStarted;
    final big =
        started ? '${_m.homeScore ?? 0} - ${_m.awayScore ?? 0}' : _m.statusLabel;
    TextStyle name() => TextStyle(
        fontSize: 14, fontWeight: FontWeight.w600, color: C.ink);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
      child: Row(
        children: [
          TeamLogo(_m.home.logo, size: 28),
          const SizedBox(width: 8),
          Expanded(
              child: Text(_m.home.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: name())),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: PopScore(
              text: big,
              home: started ? _m.homeScore : null,
              away: started ? _m.awayScore : null,
              animate: _m.isLive,
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w800, color: C.ink),
              status: Text(_statusText,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1,
                    color: _m.isLive && !_m.isHalfTime ? C.danger : C.muted,
                  )),
            ),
          ),
          Expanded(
              child: Text(_m.away.name,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: name())),
          const SizedBox(width: 8),
          TeamLogo(_m.away.logo, size: 28),
        ],
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: Icon(Icons.arrow_back, color: C.ink),
          ),
          Expanded(
            child: Column(
              children: [
                Text(api.leagueName(_m.leagueCode),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: C.ink)),
                Text(_dateText,
                    style: TextStyle(fontSize: 12, color: C.muted)),
              ],
            ),
          ),
          ListenableBuilder(
            listenable: favorites,
            builder: (context, _) {
              final any = favorites.isFavorite(_m.home.id) ||
                  favorites.isFavorite(_m.away.id);
              return IconButton(
                tooltip: 'Follow teams',
                onPressed: () => showFollowSheet(context, _m),
                icon: Icon(any ? Icons.star : Icons.star_border,
                    color: any ? C.gold : C.ink),
              );
            },
          ),
          // Three dots after the star; the menu holds Share.
          PopupMenuButton<String>(
            tooltip: 'More',
            color: C.surface,
            icon: Icon(Icons.more_vert, color: C.ink),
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

  Widget _scoreHeader() {
    final started = !_m.notStarted;
    final big = started ? '${_m.homeScore ?? 0} - ${_m.awayScore ?? 0}' : _m.statusLabel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _teamColumn(_m.home),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
            child: PopScore(
              text: big,
              home: started ? _m.homeScore : null,
              away: started ? _m.awayScore : null,
              animate: _m.isLive,
              style: TextStyle(
                fontSize: big.length > 6 ? 22 : 38,
                fontWeight: FontWeight.w700,
                height: 1.1,
                color: C.ink,
              ),
              status: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(_statusText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: _m.isLive && !_m.isHalfTime ? C.danger : C.muted,
                  )),
                if (_m.state == 'pre') KickoffCountdown(_m.kickoff),
              ]),
            ),
          ),
          Expanded(
            child: _teamColumn(_m.away),
          ),
        ],
      ),
    );
  }

  Widget _teamColumn(Team t) {
    return Column(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openTeam(context, t, _m.leagueCode,
              heroTag: (_heroScope, t.id)),
          child: SizedBox(
            width: 56,
            height: 56,
            child: Center(
              child: Hero(
                  tag: (_heroScope, t.id), child: TeamLogo(t.logo, size: 52)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Hero(
          tag: ((_heroScope, t.id), 'name'),
          child: Material(
            type: MaterialType.transparency,
            child: Text(t.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
          ),
        ),
      ],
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
                onTap: () => setState(() {
                  _tab = name;
                  _compact = false;
                  if (name == 'Table' && !_tableStarted) {
                    _tableStarted = true;
                    _loadTable();
                  }
                }),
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

  Widget _body() {
    // The table has its own feed, so it works even without match details.
    if (_tab == 'Table') {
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
    switch (_tab) {
      case 'Lineups':
        tab = LineupsTab(match: _m, detail: d);
      case 'Form':
        // Form can vanish after a refresh: fall back to the summary.
        tab = d.hasFormTab
            ? FormTab(match: _m, detail: d)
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
