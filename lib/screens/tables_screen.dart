import '../widgets/haptic_refresh.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets/league_logo.dart';
import '../widgets/match_tile.dart';
import '../widgets/skeleton.dart';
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

  @override
  void initState() {
    super.initState();
    settings.addListener(_onSettings);
    _ensureSelection();
  }

  @override
  void dispose() {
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

  Future<void> _load(String code, {bool force = false}) async {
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
                  child: _titles(),
                ),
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
              _setMode(v < 0);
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

  /// "Table" and "Top scorers" as big words, with a line that slides under
  /// the chosen one.
  Widget _titles() {
    const gap = 28.0;
    const slide = Duration(milliseconds: 280);
    TextStyle style(bool on) => DefaultTextStyle.of(context).style.merge(
        TextStyle(
            fontSize: on ? 26 : 19,
            fontWeight: FontWeight.w800,
            color: on ? C.ink : C.muted));

    double width(String text, bool on) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style(on)),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final w = painter.width.ceilToDouble();
      painter.dispose();
      return w;
    }

    Widget word(String text, bool scorers) {
      final on = _scorers == scorers;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _setMode(scorers),
        child: AnimatedContainer(
          duration: slide,
          curve: Curves.easeOut,
          width: width(text, on) + 1,
          child: AnimatedDefaultTextStyle(
            duration: slide,
            curve: Curves.easeOut,
            style: style(on),
            softWrap: false,
            overflow: TextOverflow.visible,
            child: Text(text),
          ),
        ),
      );
    }

    final tableWidth = width('Table', !_scorers) + 1;
    final scorersWidth = width('Top scorers', _scorers) + 1;
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              word('Table', false),
              const SizedBox(width: gap),
              word('Top scorers', true),
            ],
          ),
        ),
        AnimatedPositioned(
          duration: slide,
          curve: Curves.easeOut,
          left: _scorers ? tableWidth + gap : 0,
          width: _scorers ? scorersWidth : tableWidth,
          bottom: 0,
          height: 4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: C.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ],
    );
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
    return HapticRefresh(
      onRefresh: () => _load(code, force: true),
      child: ListenableBuilder(
        listenable: favorites,
        builder: (context, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          children: [
            StandingsTable(
              rows: rows,
              highlight: favorites.teams.keys.toSet(),
              showLegend: false,
              onTap: (r) => openTeam(context, r.team, code),
              onLongPress: (r) => favorites.toggle(r.team),
            ),
          ],
        ),
      ),
    );
  }
}
