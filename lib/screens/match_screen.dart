import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../match_detail.dart';
import '../models.dart';
import '../services.dart';
import 'team_screen.dart';
import '../theme.dart';
import '../widgets/match_tabs.dart';
import '../widgets/match_tile.dart';
import '../widgets/share_card.dart';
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
        body: SafeArea(
          child: Column(
            children: [
              _topBar(),
              _scoreHeader(),
              _tabBar(),
              Expanded(child: _body()),
            ],
          ),
        ),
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
            child: _teamColumn(_m.home, C.primary),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
            child: Column(
              children: [
                Text(big,
                    style: TextStyle(
                      fontSize: big.length > 6 ? 22 : 38,
                      fontWeight: FontWeight.w700,
                      height: 1.1,
                      color: C.ink,
                    )),
                const SizedBox(height: 4),
                Text(_statusText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.2,
                      color: _m.isLive && !_m.isHalfTime ? C.danger : C.muted,
                    )),
              ],
            ),
          ),
          Expanded(
            child: _teamColumn(_m.away, C.gold),
          ),
        ],
      ),
    );
  }

  Widget _teamColumn(Team t, Color ring) {
    return Column(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openTeam(context, t, _m.leagueCode),
          child: Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: C.surface,
              border: Border.all(color: ring, width: 2),
            ),
            child: TeamLogo(t.logo, size: 30),
          ),
        ),
        const SizedBox(height: 8),
        Text(t.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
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
      return RefreshIndicator(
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
    return RefreshIndicator(
      onRefresh: () => _load(force: true),
      child: tab,
    );
  }
}
