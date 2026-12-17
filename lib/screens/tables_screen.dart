import '../widgets/haptic_refresh.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../live_table.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets/tab_swipe.dart';
import '../widgets/league_logo.dart';
import '../widgets/match_tile.dart';
import '../widgets/skeleton.dart';
import '../widgets/slide_titles.dart';
import '../widgets/standings_table.dart';
import '../widgets/top_scorers.dart';
import 'team_screen.dart';

/// League tables. Picked competitions come first and the first one opens.
class TablesScreen extends StatefulWidget {
  const TablesScreen({super.key});

  @override
  State<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends State<TablesScreen> {
  String? _code;
  bool _scorers = false;
  final Map<String, List<StandingRow>> _data = {};
  bool _loading = false;
  String? _error;
  int _req = 0;
  final Map<String, List<MatchItem>> _matches = {};
  final GlobalKey _shot = GlobalKey();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    settings.addListener(_onSettings);
    _ensureSelection();
    // Keeps a live table moving; does nothing when no match is on.
    _timer = Timer.periodic(const Duration(seconds: 60), (_) {
      final code = _code;
      if (code != null &&
          TickerMode.of(context) &&
          (_matches[code]?.any((m) => m.isLive) ?? false)) {
        _load(code, force: true);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    settings.removeListener(_onSettings);
    super.dispose();
  }

  String _picksKey = settings.picks.join(',');

  void _onSettings() {
    if (!mounted) return;
    final before = _code;
    // When the picks change, jump to the first picked competition.
    final key = settings.picks.join(',');
    final picksChanged = key != _picksKey;
    _picksKey = key;
    setState(() {
      if (picksChanged) _code = null;
      _ensureSelection();
    });
    if (_code != before) _load(_code!);
  }

  List<LeagueInfo> get _options {
    final known = {
      for (final l in [...leagues, ...popularCompetitions]) l.code: l,
    };
    // Picked competitions first, then the usual ones.
    final picked = [
      for (final c in settings.picks)
        known[c] ?? LeagueInfo(c, api.leagueName(c), api.leagueName(c)),
    ];
    return [
      ...picked,
      for (final l in leagues)
        if (!settings.picks.contains(l.code)) l,
    ];
  }

  /// Keep the selected chip valid when the list of chips changes.
  void _ensureSelection() {
    final options = _options;
    if (options.isEmpty) return;
    if (_code == null || !options.any((l) => l.code == _code)) {
      _code = options.first.code;
      if (!_started) {
        _started = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _code != null) _load(_code!);
        });
      }
    }
  }

  bool _started = false;

  Future<void> _loadMatches(String code) async {
    try {
      final list = await api.leagueMatches(code, force: true);
      if (mounted) setState(() => _matches[code] = list);
    } catch (_) {
      // Without scores the normal table stays.
      if (mounted) setState(() => _matches.remove(code));
    }
  }

  Future<void> _share(String code) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final object = _shot.currentContext?.findRenderObject();
      if (object is! RenderRepaintBoundary) throw StateError('no table');
      final image = await object.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/9etscore_table_$code.png');
      await file.writeAsBytes(data!.buffer.asUint8List(), flush: true);
      await Share.shareXFiles([XFile(file.path, mimeType: 'image/png')],
          text: '${api.leagueName(code)} table on 9etScore');
    } catch (_) {
      messenger?.showSnackBar(
          const SnackBar(content: Text('Could not share right now. Try again.')));
    }
  }

  Future<void> _load(String code, {bool force = false}) async {
    unawaited(_loadMatches(code));
    final req = ++_req;
    var quiet = _data.containsKey(code);
    if (!quiet) {
      final saved = await api.cachedStandings(code);
      if (!mounted || req != _req) return;
      if (saved != null && saved.isNotEmpty) {
        setState(() => _data[code] = saved);
        quiet = true;
      }
    }
    setState(() {
      _loading = !quiet;
      _error = null;
    });
    try {
      final fresh = await api.standingsByCode(code, force: force);
      if (!mounted || req != _req) return;
      setState(() {
        _data[code] = fresh;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || req != _req) return;
      setState(() {
        _loading = false;
        if (!_data.containsKey(code)) _error = busyMessage;
      });
    }
  }

  void _showInfo() {
    final rows = _code == null ? null : _data[_code!];
    final zones = rows == null
        ? const <String, Color>{}
        : StandingsTable.zoneColors(rows);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Table guide',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800, color: C.ink)),
              const SizedBox(height: 14),
              for (final e in zones.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                            color: e.value, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(e.key,
                            style: TextStyle(fontSize: 14, color: C.ink)),
                      ),
                    ],
                  ),
                ),
              Text('Tap a team to open it. Long press to follow it.',
                  style: TextStyle(fontSize: 14, color: C.muted)),
            ],
          ),
        ),
      ),
    );
  }

  void _select(String code) {
    if (code == _code) return;
    setState(() => _code = code);
    _load(code);
  }

  @override
  Widget build(BuildContext context) {
    final options = _options;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: SlideTitles(
                    labels: const ['Table', 'Top scorers'],
                    big: 21,
                    small: 16,
                    index: _scorers ? 1 : 0,
                    onChanged: (i) => _setMode(i == 1),
                  ),
                ),
              ),
              if (!_scorers && (_data[_code]?.isNotEmpty ?? false))
                IconButton(
                  tooltip: 'Share table',
                  onPressed: () => _share(_code!),
                  icon: Icon(Icons.share_outlined, color: C.ink),
                ),
              IconButton(
                tooltip: 'Table guide',
                onPressed: _showInfo,
                icon: Icon(Icons.info_outline, color: C.ink),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 60,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            children: [
              for (final l in options) _chip(l),
            ],
          ),
        ),
        // Swipe left for Top scorers, right for the Table.
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() < 250) return;
              // Past Table or Top scorers, the swipe changes the bottom tab.
              if ((v < 0) == _scorers) {
                swipeBottomTab?.call(v < 0 ? 1 : -1);
              } else {
                _setMode(v < 0);
              }
            },
            child: _scorers && _code != null
                ? TopScorers(_code!, key: ValueKey(_code))
                : _body(),
          ),
        ),
      ],
    );
  }

  void _setMode(bool scorers) {
    if (_scorers != scorers) setState(() => _scorers = scorers);
  }

  Widget _chip(LeagueInfo l) {
    final on = l.code == _code;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => _select(l.code),
        child: Container(
          height: 36,
          padding: const EdgeInsets.only(left: 10, right: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? C.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? C.primary : C.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              LeagueLogo(l.code, size: 20),
              const SizedBox(width: 8),
              Text(l.shortName,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: on ? C.primary : C.ink,
                  )),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    final code = _code;
    if (code == null) {
      return Center(
        child: Text('Choose a competition in Settings.',
            style: TextStyle(color: C.muted, fontWeight: FontWeight.w600)),
      );
    }
    final rows = _data[code];
    if (rows == null) {
      if (_error != null) {
        return ErrorView(_error!, onRetry: () => _load(code, force: true));
      }
      return const TableSkeleton();
    }
    if (rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text('The table is not available for this competition.',
              textAlign: TextAlign.center,
              style: TextStyle(color: C.muted, fontWeight: FontWeight.w600)),
        ),
      );
    }
    final shown = liveTable(rows, _matches[code] ?? const []);
    final live = !identical(shown, rows);
    return HapticRefresh(
      onRefresh: () => _load(code, force: true),
      child: ListenableBuilder(
        listenable: favorites,
        builder: (context, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          children: [
            RepaintBoundary(
              key: _shot,
              child: Container(
                color: C.bg,
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                          live
                              ? '${api.leagueName(code)} · Live table'
                              : api.leagueName(code),
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: live ? C.primary : C.muted)),
                    ),
                    StandingsTable(
                      rows: shown,
                      highlight: favorites.teams.keys.toSet(),
                      showLegend: false,
                      onTap: (r) => openTeam(context, r.team, code),
                      onLongPress: (r) => favorites.toggle(r.team),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
