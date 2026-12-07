import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets/match_tile.dart';
import '../widgets/skeleton.dart';
import '../widgets/standings_table.dart';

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
///
/// [seed] is the list of matches the person was just looking at. They show
/// straight away and stay even if the competition's own feed has nothing.
void openCompetition(BuildContext context, String code,
    {List<MatchItem> seed = const []}) {
  if (code.isEmpty) return;
  Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => CompetitionScreen(code, seed: seed)),
  );
}

/// A competition: its matches from a week ago to a week ahead (live first,
/// then coming up, then recent results) and its table. Shows saved data first,
/// then refreshes quietly.
class CompetitionScreen extends StatefulWidget {
  final String code;
  final List<MatchItem> seed;
  const CompetitionScreen(this.code, {super.key, this.seed = const []});

  @override
  State<CompetitionScreen> createState() => _CompetitionScreenState();
}

class _CompetitionScreenState extends State<CompetitionScreen> {
  int _tab = 0; // 0 matches, 1 table

  List<MatchItem>? _matches;
  bool _matchesLoading = true;
  bool _matchesFailed = false;

  List<StandingRow>? _rows;
  bool _tableLoading = true;
  bool _tableFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.seed.isNotEmpty) {
      _matches = [...widget.seed]
        ..sort((a, b) => a.kickoff.compareTo(b.kickoff));
      _matchesLoading = false;
    }
    _loadMatches();
    _loadTable();
  }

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
      // Keep the matches the person came from if the feed does not list them.
      final ids = {for (final m in fresh) m.id};
      final merged = [
        ...fresh,
        for (final m in widget.seed)
          if (!ids.contains(m.id)) m,
      ]..sort((a, b) => a.kickoff.compareTo(b.kickoff));
      setState(() {
        _matches = merged;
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
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _tableLoading = false;
        _tableFailed = _rows == null;
      });
    }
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
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.arrow_back, color: C.ink),
                    ),
                    Expanded(
                      child: Text(api.leagueName(widget.code),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: C.ink)),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(child: _segment('Matches', 0)),
                    const SizedBox(width: 8),
                    Expanded(child: _segment('Table', 1)),
                  ],
                ),
              ),
              Expanded(child: _tab == 0 ? _matchesBody() : _tableBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _segment(String label, int index) {
    final on = _tab == index;
    return GestureDetector(
      onTap: () {
        if (_tab == index) return;
        HapticFeedback.selectionClick();
        setState(() => _tab = index);
      },
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? C.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? C.primary : C.border),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: on ? C.primary : C.ink)),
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

  // --------------------------------------------------------------- table

  Widget _tableBody() {
    final rows = _rows;
    if (rows == null) {
      if (_tableFailed) {
        return ErrorView(busyMessage, onRetry: () => _loadTable(force: true));
      }
      return _tableLoading
          ? const TableSkeleton()
          : const SizedBox.shrink();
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
      onRefresh: () => _loadTable(force: true),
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
          ],
        ),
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
}
