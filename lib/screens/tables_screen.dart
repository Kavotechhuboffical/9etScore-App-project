import 'package:flutter/material.dart';

import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets/match_tile.dart';
import '../widgets/skeleton.dart';
import '../widgets/standings_table.dart';

/// League tables. The chips follow "My picks" from Settings when it is on.
class TablesScreen extends StatefulWidget {
  const TablesScreen({super.key});

  @override
  State<TablesScreen> createState() => _TablesScreenState();
}

class _TablesScreenState extends State<TablesScreen> {
  String? _code;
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

  void _onSettings() {
    if (!mounted) return;
    final before = _code;
    setState(_ensureSelection);
    if (_code != before) _load(_code!);
  }

  List<LeagueInfo> get _options {
    if (settings.picksOnly && settings.picks.isNotEmpty) {
      final known = {
        for (final l in [...leagues, ...popularCompetitions]) l.code: l,
      };
      return [
        for (final c in settings.picks)
          known[c] ?? LeagueInfo(c, api.leagueName(c), api.leagueName(c)),
      ];
    }
    return [...leagues];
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
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Tables',
                style: TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w800, color: C.ink)),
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
        Expanded(child: _body()),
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
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? C.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? C.primary : C.border),
          ),
          child: Text(l.shortName,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: on ? C.primary : C.ink,
              )),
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
    return RefreshIndicator(
      onRefresh: () => _load(code, force: true),
      child: ListenableBuilder(
        listenable: favorites,
        builder: (context, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            StandingsTable(
              rows: rows,
              highlight: favorites.teams.keys.toSet(),
              onLongPress: (r) => favorites.toggle(r.team),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Long press a team to follow it.',
                  style: TextStyle(fontSize: 12, color: C.muted)),
            ),
          ],
        ),
      ),
    );
  }
}
