import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../models.dart';
import '../news.dart';
import '../services.dart';
import '../table_split.dart';
import '../theme.dart';
import '../widgets/league_logo.dart';
import '../widgets/match_tile.dart';
import '../widgets/news_list.dart';
import '../widgets/skeleton.dart';
import '../widgets/standings_table.dart';
import 'team_screen.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _day(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final that = DateTime(d.year, d.month, d.day);
  final diff = that.difference(today).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  if (diff == -1) return 'Yesterday';
  return '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
}

/// Opens a competition page. Ignored when the code is unknown.
void openCompetition(BuildContext context, String code) {
  if (code.isEmpty) return;
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: CompetitionHost(
              initialCode: code, showBack: true, initialTab: 0),
        ),
      ),
    ),
  );
}

/// Holds which competition is selected and keeps the list for the dropdown.
/// Used by the Tables tab (no back button, opens on Table) and by the pushed
/// competition page (back button, opens on Matches).
class CompetitionHost extends StatefulWidget {
  final String? initialCode;
  final bool showBack;
  final int initialTab;
  const CompetitionHost({
    super.key,
    this.initialCode,
    this.showBack = false,
    this.initialTab = 1,
  });

  @override
  State<CompetitionHost> createState() => _CompetitionHostState();
}

class _CompetitionHostState extends State<CompetitionHost> {
  String? _code;

  @override
  void initState() {
    super.initState();
    _code = widget.initialCode;
    settings.addListener(_onSettings);
    _ensure();
  }

  @override
  void dispose() {
    settings.removeListener(_onSettings);
    super.dispose();
  }

  void _onSettings() {
    if (!mounted) return;
    setState(_ensure);
  }

  List<LeagueInfo> get _options {
    final list = <LeagueInfo>[];
    if (settings.picksOnly && settings.picks.isNotEmpty) {
      final known = {
        for (final l in [...leagues, ...popularCompetitions]) l.code: l,
      };
      for (final c in settings.picks) {
        list.add(known[c] ?? LeagueInfo(c, api.leagueName(c), api.leagueName(c)));
      }
    } else {
      list.addAll(leagues);
    }
    final c = _code;
    if (widget.showBack && c != null && !list.any((l) => l.code == c)) {
      list.insert(0, LeagueInfo(c, api.leagueName(c), api.leagueName(c)));
    }
    return list;
  }

  void _ensure() {
    final options = _options;
    if (options.isEmpty) return;
    if (_code == null || !options.any((l) => l.code == _code)) {
      _code = options.first.code;
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = _code;
    if (code == null) {
      return Center(
        child: Text('Choose a competition in Settings.',
            style: TextStyle(color: C.muted, fontWeight: FontWeight.w600)),
      );
    }
    return CompetitionView(
      key: ValueKey(code),
      code: code,
      options: _options,
      showBack: widget.showBack,
      initialTab: widget.initialTab,
      onPick: (c) => setState(() => _code = c),
    );
  }
}

/// A competition: header with logo, then Matches, Table and News.
class CompetitionView extends StatefulWidget {
  final String code;
  final List<LeagueInfo> options;
  final bool showBack;
  final int initialTab;
  final void Function(String code) onPick;

  const CompetitionView({
    super.key,
    required this.code,
    required this.options,
    required this.showBack,
    required this.initialTab,
    required this.onPick,
  });

  @override
  State<CompetitionView> createState() => _CompetitionViewState();
}

class _CompetitionViewState extends State<CompetitionView> {
  late int _tab = widget.initialTab; // 0 matches, 1 table, 2 news
  int _split = 0; // 0 all, 1 home, 2 away

  List<MatchItem>? _matches;
  bool _matchesLoading = true;
  bool _matchesFailed = false;

  List<StandingRow>? _rows;
  bool _tableLoading = true;
  bool _tableFailed = false;
  String? _slug;

  List<NewsItem>? _news;
  bool _newsLoading = false;
  bool _newsFailed = false;

  List<MatchItem>? _season;
  bool _seasonLoading = false;
  bool _seasonFailed = false;

  @override
  void initState() {
    super.initState();
    api.resolveLeagueNames([widget.code]);
    if (_tab == 0) _loadMatches();
    _loadTable();
  }

  // ------------------------------------------------------------ loading

  Future<void> _loadMatches({bool force = false, int attempt = 0}) async {
    if (_matches == null) {
      final saved = await api.cachedLeagueMatches(widget.code);
      if (!mounted) return;
      if (saved != null && saved.isNotEmpty) setState(() => _matches = saved);
    }
    setState(() {
      _matchesLoading = _matches == null;
      _matchesFailed = false;
    });
    try {
      final fresh = await api.leagueMatches(widget.code, force: force);
      if (!mounted) return;
      setState(() {
        _matches = fresh;
        _matchesLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      if (_matches == null && attempt < 1) {
        await Future<void>.delayed(const Duration(seconds: 3));
        if (!mounted) return;
        return _loadMatches(force: true, attempt: attempt + 1);
      }
      setState(() {
        _matchesLoading = false;
        _matchesFailed = _matches == null;
      });
    }
  }

  Future<void> _loadTable({bool force = false}) async {
    if (force) {
      setState(() {
        _tableFailed = false;
        _tableLoading = _rows == null;
      });
    }
    try {
      final code = await api.resolveLeagueSlug(widget.code);
      _slug = code;
      if (_rows == null) {
        final saved = await api.cachedStandings(code);
        if (!mounted) return;
        if (saved != null && saved.isNotEmpty) setState(() => _rows = saved);
      }
      final fresh = await api.standingsByCode(code, force: force);
      if (!mounted) return;
      setState(() {
        _rows = fresh;
        _tableLoading = false;
        _tableFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _tableLoading = false;
        _tableFailed = _rows == null;
      });
    }
  }

  Future<void> _loadNews({bool force = false, int attempt = 0}) async {
    if (_news == null) {
      final saved = await api.cachedNews(widget.code);
      if (!mounted) return;
      if (saved != null) setState(() => _news = saved);
    }
    setState(() {
      _newsLoading = _news == null;
      _newsFailed = false;
    });
    try {
      final fresh = await api.news(widget.code, force: force);
      if (!mounted) return;
      setState(() {
        _news = fresh;
        _newsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      if (_news == null && attempt < 1) {
        await Future<void>.delayed(const Duration(seconds: 3));
        if (!mounted) return;
        return _loadNews(force: true, attempt: attempt + 1);
      }
      setState(() {
        _newsLoading = false;
        _newsFailed = _news == null;
      });
    }
  }

  Future<void> _loadSeason({bool force = false}) async {
    setState(() {
      _seasonLoading = _season == null;
      _seasonFailed = false;
    });
    try {
      final list = await api.seasonResults(widget.code, force: force);
      if (!mounted) return;
      setState(() {
        _season = list;
        _seasonLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _seasonLoading = false;
        _seasonFailed = _season == null;
      });
    }
  }

  void _setTab(int i) {
    if (_tab == i) return;
    HapticFeedback.selectionClick();
    setState(() => _tab = i);
    if (i == 0 && _matches == null && !_matchesFailed) _loadMatches();
    if (i == 2 && _news == null && !_newsLoading) _loadNews();
  }

  void _setSplit(int i) {
    if (_split == i) return;
    HapticFeedback.selectionClick();
    setState(() => _split = i);
    if (i != 0 && _season == null && !_seasonLoading) _loadSeason();
  }

  // -------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _header(),
        _tabs(),
        Expanded(
          child: switch (_tab) {
            0 => _matchesBody(),
            1 => _tableBody(),
            _ => _newsBody(),
          },
        ),
      ],
    );
  }

  Widget _header() {
    final country = countryOf(widget.code);
    const onDark = Color(0xFFFFFFFF);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 18),
      decoration: BoxDecoration(
        color: C.thumb,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Row(
            children: [
              widget.showBack
                  ? IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back, color: onDark),
                    )
                  : const SizedBox(width: 48, height: 48),
              const Spacer(),
              IconButton(
                tooltip: 'Table guide',
                onPressed: _showInfo,
                icon: const Icon(Icons.info_outline, color: onDark),
              ),
            ],
          ),
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
                color: Color(0xFFFFFFFF), shape: BoxShape.circle),
            child: LeagueLogo(widget.code, size: 48),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(api.leagueName(widget.code),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w800, color: onDark)),
          ),
          if (country.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(country,
                  style: const TextStyle(
                      fontSize: 13, color: Color(0xB3FFFFFF))),
            ),
        ],
      ),
    );
  }

  Widget _tabs() {
    const labels = ['Matches', 'Table', 'News'];
    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration:
          BoxDecoration(border: Border(bottom: BorderSide(color: C.border))),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => _setTab(i),
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Spacer(),
                      Text(labels[i],
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: _tab == i ? C.ink : C.muted)),
                      const Spacer(),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        height: 3,
                        width: _tab == i ? 44 : 0,
                        decoration: BoxDecoration(
                            color: C.primary,
                            borderRadius: BorderRadius.circular(3)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- info

  void _showInfo() {
    final zones = _rows == null
        ? const <String, Color>{}
        : StandingsTable.zoneColors(_rows!);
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

  // ----------------------------------------------------------- dropdown

  void _showLeagues() {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 16),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Text('Choose competition',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: C.ink)),
              ),
              for (final l in widget.options)
                ListTile(
                  leading: LeagueLogo(l.code, size: 30),
                  title: Text(
                      '${api.leagueName(l.code)} ${seasonLabel(l.code)}',
                      style: TextStyle(
                          fontWeight: FontWeight.w600, color: C.ink)),
                  trailing: l.code == widget.code
                      ? Icon(Icons.check, color: C.primary)
                      : null,
                  onTap: () {
                    Navigator.of(sheet).pop();
                    if (l.code != widget.code) widget.onPick(l.code);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------- matches

  Widget _matchesBody() {
    final all = _matches;
    if (all == null) {
      if (_matchesLoading) return const MatchListSkeleton();
      if (_matchesFailed) {
        return ErrorView(busyMessage, onRetry: () => _loadMatches(force: true));
      }
    }
    final list = all ?? const <MatchItem>[];
    final live = list.where((m) => m.isLive).toList();
    final coming = list.where((m) => m.notStarted).take(15).toList();
    final recent = (list.where((m) => m.isFinished).toList()
          ..sort((a, b) => b.kickoff.compareTo(a.kickoff)))
        .take(15)
        .toList();

    if (live.isEmpty && coming.isEmpty && recent.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadMatches(force: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text('No matches to show right now.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: C.muted, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadMatches(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (live.isNotEmpty) ...[
            _band('Live now'),
            for (final m in live) MatchTile(m, key: ValueKey('cl-${m.id}')),
          ],
          if (coming.isNotEmpty) ...[
            _band('Coming up'),
            for (final m in coming)
              MatchTile(m,
                  key: ValueKey('cc-${m.id}'), caption: _day(m.kickoff)),
          ],
          if (recent.isNotEmpty) ...[
            _band('Recent results'),
            for (final m in recent)
              MatchTile(m,
                  key: ValueKey('cr-${m.id}'), caption: _day(m.kickoff)),
          ],
        ],
      ),
    );
  }

  Widget _band(String text) {
    return Container(
      width: double.infinity,
      color: C.adBg,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(text,
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700, color: C.ink)),
    );
  }

  // --------------------------------------------------------------- table

  Widget _tableBody() {
    final rows = _rows;
    if (rows == null) {
      if (_tableFailed) {
        return ErrorView(busyMessage, onRetry: () => _loadTable(force: true));
      }
      return _tableLoading ? const TableSkeleton() : const SizedBox.shrink();
    }
    return RefreshIndicator(
      onRefresh: () async {
        await _loadTable(force: true);
        if (_split != 0) await _loadSeason(force: true);
      },
      child: ListenableBuilder(
        listenable: favorites,
        builder: (context, _) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            _dropdown(),
            const SizedBox(height: 12),
            _pills(),
            const SizedBox(height: 14),
            ..._tableContent(rows),
          ],
        ),
      ),
    );
  }

  List<Widget> _tableContent(List<StandingRow> base) {
    if (base.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.all(32),
          child: Text('The table is not available for this competition.',
              textAlign: TextAlign.center,
              style: TextStyle(color: C.muted, fontWeight: FontWeight.w600)),
        ),
      ];
    }
    List<StandingRow> shown = base;
    if (_split != 0) {
      if (_seasonFailed) {
        return [
          SizedBox(
            height: 320,
            child: ErrorView(busyMessage,
                onRetry: () => _loadSeason(force: true)),
          ),
        ];
      }
      final season = _season;
      if (season == null) {
        return [const SizedBox(height: 420, child: TableSkeleton())];
      }
      shown = splitTable(base, season, home: _split == 1);
    }
    final code = _slug ?? widget.code;
    return [
      StandingsTable(
        rows: shown,
        highlight: favorites.teams.keys.toSet(),
        showLegend: false,
        onTap: (r) => openTeam(context, r.team, code),
        onLongPress: (r) => favorites.toggle(r.team),
      ),
    ];
  }

  Widget _dropdown() {
    return InkWell(
      onTap: _showLeagues,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: C.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.border),
        ),
        child: Row(
          children: [
            LeagueLogo(widget.code, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                  '${api.leagueName(widget.code)} ${seasonLabel(widget.code)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: C.ink,
                      fontFeatures: const [FontFeature.tabularFigures()])),
            ),
            Icon(Icons.keyboard_arrow_down, color: C.muted),
          ],
        ),
      ),
    );
  }

  Widget _pills() {
    const labels = ['All', 'Home', 'Away'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => _setSplit(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _split == i ? C.ink : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _split == i ? C.ink : C.border),
                ),
                child: Text(labels[i],
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _split == i ? C.bg : C.ink)),
              ),
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------- news

  Widget _newsBody() {
    final list = _news;
    if (list == null) {
      if (_newsFailed) {
        return ErrorView(busyMessage, onRetry: () => _loadNews(force: true));
      }
      return const NewsSkeleton();
    }
    if (list.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadNews(force: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Icon(Icons.newspaper_outlined, size: 44, color: C.muted),
                  const SizedBox(height: 12),
                  Text('No stories yet',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: C.ink)),
                  const SizedBox(height: 6),
                  Text('Check back soon for the latest football news.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: C.muted)),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => _loadNews(force: true),
      child: NewsList(list),
    );
  }
}
