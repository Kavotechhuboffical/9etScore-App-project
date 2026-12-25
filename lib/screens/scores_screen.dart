import '../widgets/empty_state.dart';
import '../widgets/haptic_refresh.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../api.dart' show PlayerHit;
import '../theme.dart';
import '../widgets/extras.dart';
import '../widgets/date_sheet.dart';
import '../widgets/day_slide.dart';
import '../widgets/league_logo.dart';
import '../widgets/player_photo.dart';
import 'competition_screen.dart';
import 'player_screen.dart';
import 'settings_screen.dart';
import 'team_screen.dart';
import '../widgets/match_tile.dart';
import '../widgets/skeleton.dart';
import '../widget_sync.dart';


/// Other names people type for a competition (lower case).
const Map<String, String> _leagueAliases = {
  'eng.1': 'english premier league epl england',
  'eng.2': 'english championship efl england',
  'eng.fa': 'english fa cup england',
  'eng.league_cup': 'english efl cup carabao league cup england',
  'esp.1': 'spanish la liga laliga primera division spain',
  'esp.copa_del_rey': 'spanish copa del rey spain',
  'ita.1': 'italian serie a italy',
  'ger.1': 'german bundesliga germany',
  'fra.1': 'french ligue 1 france',
  'ned.1': 'dutch eredivisie netherlands holland',
  'por.1': 'portuguese primeira liga portugal',
  'usa.1': 'major league soccer mls america usa',
  'nga.1': 'nigerian npfl nigeria professional football league',
  'uefa.champions': 'uefa champions league ucl europe',
  'uefa.europa': 'uefa europa league uel europe',
  'uefa.europa.conf': 'uefa conference league uecl europe',
  'caf.champions': 'caf champions league africa',
  'caf.nations': 'africa cup of nations afcon caf',
  'fifa.world': 'fifa world cup',
};

enum _Status { all, live, ft }

/// The tabs under the search box.
enum _SearchTab { all, teams, players, leagues }

/// A team found by search, with the competition it was seen in.
class _TeamHit {
  final Team team;
  final String league;
  final String code;
  const _TeamHit(this.team, this.league, this.code);
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

/// The day before or after [d] (safe across clock changes).
DateTime _shiftDay(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// How many days [d] is from today. Negative means the past.
int _daysFromToday(DateTime d) => DateTime.utc(d.year, d.month, d.day)
    .difference(DateTime.utc(_today().year, _today().month, _today().day))
    .inDays;

String _dayLabel(DateTime d) {
  final day = DateTime(d.year, d.month, d.day);
  if (day == _today()) return 'Today';
  return '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
}

/// Scores, fixtures and results for a chosen day, with status pills, league
/// chips, a draggable search button and live auto refresh.
class ScoresScreen extends StatefulWidget {
  const ScoresScreen({super.key});

  @override
  State<ScoresScreen> createState() => _ScoresScreenState();
}

class _ScoresScreenState extends State<ScoresScreen> {
  late DateTime _day;
  int _dir = 1; // 1 when the last day change went forward, -1 backward
  _Status _status = _Status.all;
  String? _league; // league code, null = all

  List<MatchItem> _matches = [];
  // The last refresh failed, so the list on screen is a saved one.
  bool _old = false;
  DateTime? _updatedAt;
  bool _loading = true;
  String? _error;
  int _req = 0;
  int _autoRetries = 0;
  // Days the server said have no matches. Their buttons are faded.
  final Set<DateTime> _emptyDays = {};
  Timer? _timer;

  // Search
  bool _searching = false;
  _SearchTab _searchTab = _SearchTab.all;
  String _playersFor = '';
  Future<List<PlayerHit>>? _playersFuture;
  final TextEditingController _query = TextEditingController();
  final FocusNode _focus = FocusNode();
  List<MatchItem> _pool = [];
  List<MatchItem> _todayPool = [];
  bool _poolLoading = false;
  bool _poolFailed = false;
  int _poolErrors = 0;
  int _poolReq = 0;

  @override
  void initState() {
    super.initState();
    liveRequest.addListener(_showLive);
    _day = _today();
    settings.addListener(_onSettings);
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted || _searching) return;
      if (settings.liveRefresh && _day == _today()) {
        _load(force: true, silent: true);
      }
    });
  }

  @override
  void dispose() {
    liveRequest.removeListener(_showLive);
    _timer?.cancel();
    settings.removeListener(_onSettings);
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onSettings() {
    if (mounted) setState(() {});
  }

  List<DateTime> get _days =>
      List.generate(7, (i) => _today().add(Duration(days: i - 3)));

  Future<void> _load({bool force = false, bool silent = false}) async {
    final req = ++_req;
    var quiet = silent;
    // Saved matches first, so the screen is never empty while we wait.
    if (!silent && _matches.isEmpty) {
      final saved = await api.cachedFixtures(_day);
      if (!mounted || req != _req) return;
      if (saved != null && saved.isNotEmpty) {
        setState(() {
          _matches = saved;
          _loading = false;
          _error = null;
        });
        quiet = true;
      }
    }
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final list = await api.fixturesByDate(_day, forceRefresh: force);
      if (!mounted || req != _req) return;
      setState(() {
        _matches = list;
        _old = false;
        _updatedAt = DateTime.now();
        _loading = false;
        _error = null;
        _autoRetries = 0;
      });
      // Keeps the home-screen widget fresh (throttled, quiet).
      unawaited(syncHomeWidget());
      if (list.isEmpty) {
        unawaited(_skipEmptyDay(req));
      } else {
        _emptyDays.remove(_day);
      }
      // A goal by a followed team while the app is open shows a banner.
      if (_day == _today()) {
        goalWatch.observe(list, favorites.teams.keys.toSet());
      }
    } catch (e) {
      if (!mounted || req != _req) return;
      // Nothing to show yet: try again by itself a couple of times (slow
      // networks often work on the second go) before showing an error.
      if (_matches.isEmpty && !silent && _autoRetries < 2) {
        _autoRetries++;
        await Future.delayed(const Duration(seconds: 3));
        if (!mounted || req != _req) return;
        return _load(force: true);
      }
      setState(() {
        _loading = false;
        if (_matches.isEmpty) _error = busyMessage;
        _old = _matches.isNotEmpty;
      });
    }
  }

  /// The day has no matches: move to the nearest day that has some, going
  /// the same way the person was going.
  Future<void> _skipEmptyDay(int req) async {
    final from = _day;
    setState(() => _emptyDays.add(from));
    for (var i = 1; i <= 7; i++) {
      final d = _shiftDay(from, i * _dir);
      List<MatchItem> list;
      try {
        list = await api.fixturesByDate(d);
      } catch (_) {
        return;
      }
      // The person picked something else while we were looking.
      if (!mounted || req != _req || _searching) return;
      if (list.isNotEmpty) return _pickDay(d);
      setState(() => _emptyDays.add(d));
    }
  }

  String get _oldText {
    final at = _updatedAt;
    if (at == null) return 'These are saved scores. Pull down to refresh.';
    final m = DateTime.now().difference(at).inMinutes;
    return 'These are saved scores. Updated ${m < 1 ? 'just now' : '$m min ago'}.';
  }

  void _showLive() {
    _pickDay(_today());
    setState(() => _status = _Status.live);
  }

  void _pickDay(DateTime d) {
    if (d == _day) return;
    _old = false;
    _updatedAt = null;
    _dir = d.isAfter(_day) ? 1 : -1;
    setState(() {
      _day = d;
      // Live only makes sense today; FT only today and on past days.
      if (d != _today() && _status == _Status.live) {
        _status = _Status.all;
      }
      if (d.isAfter(_today()) && _status == _Status.ft) {
        _status = _Status.all;
      }
      _matches = [];
      _league = null;
      _autoRetries = 0;
    });
    _load();
  }

  // ---------------------------------------------------------------- search

  Future<List<MatchItem>> _safeDay(DateTime d) async {
    try {
      return await api.fixturesByDate(d);
    } catch (_) {
      _poolErrors++;
      // Weak network: use what was saved on the phone for that day.
      try {
        return await api.cachedFixtures(d) ?? <MatchItem>[];
      } catch (_) {
        return <MatchItem>[];
      }
    }
  }

  Future<void> _loadPool() async {
    final req = ++_poolReq;
    _poolErrors = 0;
    setState(() => _poolLoading = true);
    final days = _days;
    final results = await Future.wait(days.map(_safeDay));
    if (!mounted || req != _poolReq) return;
    final seen = <String>{};
    final all = <MatchItem>[];
    for (final list in results) {
      for (final m in list) {
        if (seen.add(m.id)) all.add(m);
      }
    }
    all.sort((a, b) => a.kickoff.compareTo(b.kickoff));
    final todayIndex = days.indexOf(_today());
    setState(() {
      _pool = all;
      _todayPool = todayIndex >= 0 ? results[todayIndex] : <MatchItem>[];
      _poolLoading = false;
      _poolFailed = all.isEmpty && _poolErrors > 0;
    });
  }

  void _openSearch() {
    setState(() {
      _searching = true;
      _searchTab = _SearchTab.all;
      _query.clear();
    });
    _loadPool();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _closeSearch() {
    _focus.unfocus();
    setState(() {
      _searching = false;
      _query.clear();
    });
  }

  void _setQuery(String text) {
    _query.text = text;
    _query.selection = TextSelection.collapsed(offset: text.length);
    settings.addRecent(text);
    _focus.unfocus();
    setState(() {});
  }

  // --------------------------------------------------------------- helpers

  bool _passesStatus(MatchItem m) {
    switch (_status) {
      case _Status.all:
        return true;
      case _Status.live:
        return m.isLive;
      case _Status.ft:
        return m.isFinished;
    }
  }

  String _chipName(String code) {
    final known = leagueByCode(code);
    return known != null ? known.shortName : api.leagueName(code);
  }

  /// Picked competitions first, then known leagues (config order), then the
  /// rest by name.
  List<String> _orderedCodes(Iterable<String> codes) {
    final set = codes.toSet();
    final known = [
      for (final l in leagues)
        if (set.contains(l.code)) l.code,
    ];
    final others = set.where((c) => leagueByCode(c) == null).toList()
      ..sort((a, b) => api.leagueName(a).compareTo(api.leagueName(b)));
    final all = [...known, ...others];
    return [
      for (final c in all)
        if (settings.picks.contains(c)) c,
      for (final c in all)
        if (!settings.picks.contains(c)) c,
    ];
  }

  String _emptyText() {
    switch (_status) {
      case _Status.all:
        return 'No matches for this day';
      case _Status.live:
        return 'No live matches right now';
      case _Status.ft:
        return 'No finished matches yet';
    }
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _searching) _closeSearch();
      },
      child: Column(
        children: [
          _header(),
          if (_searching) ...[
            _searchBar(),
            _searchTabs(),
          ]
          else
            _DateStrip(
              selected: _day,
              empty: _emptyDays,
              onDay: _goDay,
              onCalendar: _openCalendar,
            ),
          if (!_searching) _leagueChips(),
          if (_old)
              Container(
                width: double.infinity,
                color: C.primarySoft,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Text(_oldText,
                    style: TextStyle(fontSize: 12, color: C.ink)),
              ),
            Expanded(
            child: DaySlide(
              dayKey: _day,
              direction: _dir,
              child: _searching
                  ? _searchBody()
                  : ListenableBuilder(
                      listenable: favorites,
                      builder: (context, _) => _matchesBody(),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  /// Small title on the left; status tags, search and settings on the right.
  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
      child: Row(
        children: [
          Text('9etScore',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w800, color: C.ink)),
          const SizedBox(width: 10),
          // The tags shrink a little on a narrow phone instead of overflowing.
          Expanded(
            child: _searching
                ? const SizedBox(height: 44)
                : Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: _statusTags(),
                    ),
                  ),
          ),
          if (!_searching) ...[
            _roundButton('Search', Icons.search, _openSearch),
            _roundButton('Settings', Icons.tune, _openSettings),
          ],
        ],
      ),
    );
  }

  /// Today: All, Live, FT. Past days: All, FT. Future days: none.
  Widget _statusTags() {
    final today = _today();
    if (_day.isAfter(today)) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _pill('All', _Status.all),
        if (_day == today) ...[
          const SizedBox(width: 5),
          _pill('Live', _Status.live,
              dot: true, count: _visible.where((m) => m.isLive).length),
        ],
        const SizedBox(width: 5),
        _pill('FT', _Status.ft),
      ],
    );
  }

  Widget _roundButton(String label, IconData icon, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          child: Icon(icon, size: 24, color: C.ink),
        ),
      ),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  Future<void> _openCalendar() async {
    final today = _today();
    final d = await showDateSheet(
      context,
      selected: _day,
      today: today,
      first: today.subtract(const Duration(days: 30)),
      last: today.add(const Duration(days: 30)),
    );
    if (d != null && mounted) _pickDay(d);
  }

  void _goDay(DateTime d) {
    HapticFeedback.selectionClick();
    _pickDay(d);
  }

  /// Thin rectangular status tag, tight around its text (small corners, no
  /// capsule). The tap area is larger than the tag so it stays easy to hit.
  Widget _pill(String label, _Status s, {bool dot = false, int count = 0}) {
    final on = _status == s;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _status = s),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: on ? C.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: on ? C.primary : C.border, width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dot) ...[
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: on ? C.onPrimary : C.danger,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
              ],
              // The number of live matches, only when there are any.
              Text(count > 0 ? '$label $count' : label,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: on ? C.onPrimary : C.ink,
                  )),
            ],
          ),
        ),
      ),
    );
  }

  List<MatchItem> get _visible =>
      _matches.where((m) => settings.allows(m.leagueCode)).toList();

  Widget _leagueChips() {
    final codes = _orderedCodes(_visible.map((m) => m.leagueCode));
    // A chip that is no longer there (day changed) must not keep filtering.
    final selected = codes.contains(_league) ? _league : null;
    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        children: [
          _leagueChip('All leagues', selected == null, () => setState(() => _league = null)),
          for (final c in codes)
            _leagueChip(_chipName(c), selected == c,
                () => setState(() => _league = c),
                code: c),
        ],
      ),
    );
  }

  Widget _leagueChip(String label, bool on, VoidCallback onTap,
      {String? code}) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 36,
          padding: EdgeInsets.only(left: code != null ? 10 : 14, right: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? C.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: on ? C.primary : C.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (code != null) ...[
                LeagueLogo(code, size: 20),
                const SizedBox(width: 8),
              ],
              Text(label,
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

  Widget _matchesBody() {
    if (_loading && _matches.isEmpty) {
      return const MatchListSkeleton();
    }
    if (_error != null && _matches.isEmpty) {
      return ErrorView(_error!, onRetry: () => _load(force: true));
    }

    final codes = _orderedCodes(_visible.map((m) => m.leagueCode));
    final selected = codes.contains(_league) ? _league : null;
    final list = _visible
        .where(_passesStatus)
        .where((m) => selected == null || m.leagueCode == selected)
        .toList();

    if (list.isEmpty) {
      return HapticRefresh(
        onRefresh: () => _load(force: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 80),
            Center(
              child: EmptyState(
                  icon: Icons.sports_soccer,
                  title: _emptyText(),
                  line: 'Pull down to check again.'),
            ),
          ],
        ),
      );
    }

    // Matches of followed teams go first, under "My teams" (only on the All
    // chip; choosing a competition shows that competition as usual).
    final mine = selected == null
        ? list
            .where((m) =>
                favorites.isFavorite(m.home.id) ||
                favorites.isFavorite(m.away.id))
            .toList()
        : <MatchItem>[];
    final pinned = mine.map((m) => m.id).toSet();

    final byLeague = <String, List<MatchItem>>{};
    for (final m in list) {
      if (pinned.contains(m.id)) continue;
      byLeague.putIfAbsent(m.leagueCode, () => []).add(m);
    }
    final ordered = _orderedCodes(byLeague.keys);

    return HapticRefresh(
      onRefresh: () => _load(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 8),
        children: [
          if (mine.isNotEmpty) ...[
            _myTeamsBand(),
            for (final m in mine)
              MatchTile(m,
                  key: ValueKey('mine-${m.id}'),
                  caption: api.leagueName(m.leagueCode)),
          ],
          for (final code in ordered) ...[
            _leagueBand(api.leagueName(code), code, byLeague[code]!),
            for (final m in byLeague[code]!)
              MatchTile(m, key: ValueKey('m-${m.id}')),
          ],
        ],
      ),
    );
  }

  Widget _myTeamsBand() {
    return Container(
      width: double.infinity,
      color: C.adBg,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(Icons.star, size: 16, color: C.gold),
          const SizedBox(width: 6),
          Text('My teams',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w700, color: C.ink)),
        ],
      ),
    );
  }

  /// The competition name above its matches. Tap it to open the competition.
  Widget _leagueBand(String name, String code, List<MatchItem> shown) {
    final canOpen = code.isNotEmpty;
    return InkWell(
      onTap: canOpen
          ? () => openCompetition(context, code, seed: shown)
          : null,
      child: Container(
        width: double.infinity,
        color: C.adBg,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            if (canOpen) ...[
              LeagueLogo(code, size: 20),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(name,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: C.muted)),
            ),
            if (canOpen)
              Icon(Icons.chevron_right, size: 18, color: C.muted),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- search

  Widget _searchTabs() {
    const labels = {
      _SearchTab.all: 'All',
      _SearchTab.teams: 'Teams',
      _SearchTab.players: 'Players',
      _SearchTab.leagues: 'Leagues',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Row(
        children: [
          for (final e in labels.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => setState(() => _searchTab = e.key),
                child: Container(
                  height: 34,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(
                    color: _searchTab == e.key ? C.primary : C.surface,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                        color: _searchTab == e.key ? C.primary : C.border),
                  ),
                  child: Text(e.value,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color:
                              _searchTab == e.key ? Colors.white : C.ink)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _searchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: C.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: C.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.search, size: 20, color: C.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _query,
                      focusNode: _focus,
                      textInputAction: TextInputAction.search,
                      style: TextStyle(fontSize: 15, color: C.ink),
                      cursorColor: C.primary,
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: 'Search teams, players, leagues',
                        hintStyle: TextStyle(color: C.muted, fontSize: 15),
                      ),
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (v) => settings.addRecent(v),
                    ),
                  ),
                  if (_query.text.isNotEmpty)
                    GestureDetector(
                      onTap: () => setState(() => _query.clear()),
                      child: Icon(Icons.cancel, size: 18, color: C.muted),
                    ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Close search',
            onPressed: _closeSearch,
            icon: Icon(Icons.close, color: C.ink),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(text,
          style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700, color: C.muted)),
    );
  }

  Widget _searchBody() {
    final q = _query.text.trim();
    if (_searchTab == _SearchTab.players) return _playerResults(q);
    return q.isEmpty ? _searchStart() : _searchResults(q);
  }

  /// Waits for typing to pause before asking for players.
  Future<List<PlayerHit>> _findPlayers(String q) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (q != _playersFor) return const [];
    return api.searchPlayers(q);
  }

  Widget _playerNote(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(color: C.muted, fontWeight: FontWeight.w600)),
        ),
      );

  Widget _playerResults(String q) {
    if (q.length < 2) return _playerNote('Type a name to find a player');
    if (q != _playersFor) {
      _playersFor = q;
      _playersFuture = _findPlayers(q);
    }
    return FutureBuilder<List<PlayerHit>>(
      key: ValueKey(q),
      future: _playersFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SingleChildScrollView(
            physics: NeverScrollableScrollPhysics(),
            child: SearchRowsSkeleton(rows: 6),
          );
        }
        if (snap.hasError) {
          return ErrorView(busyMessage,
              onRetry: () => setState(() => _playersFor = ''));
        }
        final hits = snap.data ?? const <PlayerHit>[];
        if (hits.isEmpty) return _playerNote('Nothing found for "$q"');
        return ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          children: [for (final p in hits) _playerRow(p)],
        );
      },
    );
  }

  Widget _playerRow(PlayerHit p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _focus.unfocus();
          openPlayer(context,
              code: p.code, id: p.id, name: p.name, team: p.team);
        },
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: C.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: C.border),
          ),
          child: Row(
            children: [
              PlayerPhoto(p.id, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, color: C.ink)),
                    if (p.team.isNotEmpty)
                      Text(p.team,
                          style: TextStyle(fontSize: 12, color: C.muted)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 22, color: C.muted),
            ],
          ),
        ),
      ),
    );
  }

  /// Every competition the search can show.
  List<String> _searchLeagues() => _orderedCodes([
        ...leagues.map((l) => l.code),
        ..._pool
            .where((m) => settings.allows(m.leagueCode))
            .map((m) => m.leagueCode),
      ]).where(settings.allows).toList();

  Widget _searchStart() {
    final tab = _searchTab;
    final teams = <String, _TeamHit>{};
    for (final m in _todayPool.where((m) => settings.allows(m.leagueCode))) {
      for (final t in [m.home, m.away]) {
        teams.putIfAbsent(t.id,
            () => _TeamHit(t, api.leagueName(m.leagueCode), m.leagueCode));
      }
    }
    final teamList =
        teams.values.take(tab == _SearchTab.all ? 8 : 60).toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        if (tab == _SearchTab.all && settings.recents.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Recent',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: C.muted)),
                GestureDetector(
                  onTap: settings.clearRecents,
                  child: Text('Clear',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: C.primary)),
                ),
              ],
            ),
          ),
          for (final r in settings.recents)
            InkWell(
              onTap: () => _setQuery(r),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Icon(Icons.history, size: 20, color: C.muted),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(r,
                          style: TextStyle(fontSize: 15, color: C.ink)),
                    ),
                    Icon(Icons.north_west, size: 16, color: C.muted),
                  ],
                ),
              ),
            ),
        ],
        if (tab != _SearchTab.leagues) ...[
          _sectionTitle('Playing today'),
          if (_poolLoading && teamList.isEmpty)
            const SearchRowsSkeleton()
          else if (teamList.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                  _poolFailed ? busyMessage : 'No teams playing today',
                  style: TextStyle(color: C.muted, fontSize: 14)),
            )
          else
            for (final hit in teamList) _teamResult(hit, ''),
        ],
        if (tab != _SearchTab.teams) ...[
          _sectionTitle('Competitions'),
          for (final c in _searchLeagues()) _leagueResult(c),
        ],
      ],
    );
  }

  Widget _leagueResult(String c) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          _searchTab = _SearchTab.all;
          _setQuery(api.leagueName(c));
          setState(() {});
        },
        child: Container(
          height: 52,
          padding: const EdgeInsets.only(left: 12, right: 8),
          decoration: BoxDecoration(
            color: C.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: C.border),
          ),
          child: Row(
            children: [
              LeagueLogo(c, size: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Text(api.leagueName(c),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: C.ink)),
              ),
              Icon(Icons.chevron_right, size: 22, color: C.muted),
            ],
          ),
        ),
      ),
    );
  }

  /// A search like "english premier league" or "la liga" finds a competition
  /// by its short name, ESPN's full name or a common nickname. Every word that
  /// was typed has to be in there somewhere.
  bool _leagueMatches(String code, String needle) {
    final hay = [
      api.leagueName(code),
      api.fullLeagueNames[code] ?? '',
      _leagueAliases[code] ?? '',
    ].join(' ').toLowerCase();
    final words = needle.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    return words.isNotEmpty && words.every((w) => hay.contains(w));
  }

  Widget _searchResults(String q) {
    final needle = q.toLowerCase();
    final pool = _pool.where((m) => settings.allows(m.leagueCode)).toList();

    final teamHits = <String, _TeamHit>{};
    for (final m in pool) {
      final league = api.leagueName(m.leagueCode);
      for (final t in [m.home, m.away]) {
        if (t.name.toLowerCase().contains(needle)) {
          teamHits.putIfAbsent(t.id, () => _TeamHit(t, league, m.leagueCode));
        }
      }
    }

    final tab = _searchTab;
    final leagueHits = tab == _SearchTab.teams
        ? <String>[]
        : _searchLeagues().where((c) => _leagueMatches(c, needle)).toList();
    final matchHits = tab != _SearchTab.all
        ? <MatchItem>[]
        : pool.where((m) {
            return m.home.name.toLowerCase().contains(needle) ||
                m.away.name.toLowerCase().contains(needle) ||
                _leagueMatches(m.leagueCode, needle);
          }).toList();
    if (tab == _SearchTab.leagues) teamHits.clear();

    if (_poolLoading && teamHits.isEmpty && matchHits.isEmpty && leagueHits.isEmpty) {
      return const SingleChildScrollView(
        physics: NeverScrollableScrollPhysics(),
        child: SearchRowsSkeleton(rows: 6),
      );
    }
    if (_poolFailed && teamHits.isEmpty && matchHits.isEmpty && leagueHits.isEmpty) {
      // The matches could not be loaded at all: say so, never "nothing found".
      return ErrorView(busyMessage, onRetry: _loadPool);
    }
    if (teamHits.isEmpty && matchHits.isEmpty && leagueHits.isEmpty) {
      return Center(
        child: Text('Nothing found for "$q"',
            style: TextStyle(color: C.muted, fontWeight: FontWeight.w600)),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        if (teamHits.isNotEmpty) ...[
          _sectionTitle('Teams'),
          for (final hit in teamHits.values) _teamResult(hit, q),
        ],
        if (leagueHits.isNotEmpty) ...[
          _sectionTitle('Competitions'),
          for (final c in leagueHits) _leagueResult(c),
        ],
        if (matchHits.isNotEmpty) ...[
          _sectionTitle('Matches'),
          for (final m in matchHits)
            MatchTile(
              m,
              caption:
                  '${api.leagueName(m.leagueCode)} · ${_dayLabel(m.kickoff)}',
            ),
        ],
      ],
    );
  }

  Widget _teamResult(_TeamHit hit, String q) {
    return ListenableBuilder(
      key: ValueKey(hit.team.id),
      listenable: favorites,
      builder: (context, _) {
        final fav = favorites.isFavorite(hit.team.id);
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          decoration: BoxDecoration(
            color: C.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: C.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => openTeam(context, hit.team, hit.code),
                  child: Row(
                    children: [
                      TeamLogo(hit.team.logo, size: 36),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _highlighted(hit.team.name, q),
                            const SizedBox(height: 2),
                            Text(hit.league,
                                style:
                                    TextStyle(fontSize: 12, color: C.muted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: fav
                    ? 'Unfollow ${hit.team.name}'
                    : 'Follow ${hit.team.name}',
                onPressed: () => favorites.toggle(hit.team),
                icon: BounceStar(on: fav, off: C.muted),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Team name with the part that matches the search in bold.
  Widget _highlighted(String name, String q) {
    final i = name.toLowerCase().indexOf(q.toLowerCase());
    final base = TextStyle(fontSize: 15, color: C.ink);
    if (i < 0) return Text(name, style: base);
    return Text.rich(
      TextSpan(
        style: base,
        children: [
          TextSpan(text: name.substring(0, i)),
          TextSpan(
            text: name.substring(i, i + q.length),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          TextSpan(text: name.substring(i + q.length)),
        ],
      ),
    );
  }
}

/// The scrolling row of days (30 back to 30 ahead) with the calendar button
/// fixed at the right. Four days fit the row, and the open day is underlined
/// in the second place (by default: Yesterday, Today, Tomorrow, the day after).
class _DateStrip extends StatefulWidget {
  final DateTime selected;
  final Set<DateTime> empty;
  final ValueChanged<DateTime> onDay;
  final VoidCallback onCalendar;

  const _DateStrip({
    required this.selected,
    required this.empty,
    required this.onDay,
    required this.onCalendar,
  });

  @override
  State<_DateStrip> createState() => _DateStripState();
}

class _DateStripState extends State<_DateStrip> {
  static const int _range = 30;
  static const int _shown = 4;

  ScrollController? _scroll;
  double _width = 0;

  double get _itemWidth => _width / _shown;

  /// Scrolls so that the day before [d] is first in the row.
  double _offsetFor(DateTime d) {
    final first = _daysFromToday(d) + _range - 1;
    return first.clamp(0, _range * 2 + 1 - _shown) * _itemWidth;
  }

  @override
  void didUpdateWidget(_DateStrip old) {
    super.didUpdateWidget(old);
    final scroll = _scroll;
    if (old.selected != widget.selected &&
        scroll != null &&
        scroll.hasClients) {
      scroll.animateTo(_offsetFor(widget.selected),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  String _name(DateTime d) {
    switch (_daysFromToday(d)) {
      case -1:
        return 'Yesterday';
      case 0:
        return 'Today';
      case 1:
        return 'Tomorrow';
      default:
        // "Thu 24"; the month is added only for another month.
        final short = '${_weekdays[d.weekday - 1]} ${d.day}';
        return d.month == _today().month ? short : _dayLabel(d);
    }
  }

  Widget _day(DateTime d) {
    final on = d == widget.selected;
    final off = !on && widget.empty.contains(d);
    return Semantics(
      button: true,
      selected: on,
      enabled: !off,
      label: _name(d),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: off ? null : () => widget.onDay(d),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Container(
              padding: const EdgeInsets.fromLTRB(2, 6, 2, 5),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                      color: on ? C.primary : Colors.transparent, width: 2.5),
                ),
              ),
              child: Text(_name(d),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                    color: on
                        ? C.ink
                        : (off ? C.muted.withAlpha(90) : C.muted),
                  )),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = _today();
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                _width = box.maxWidth;
                _scroll ??= ScrollController(
                    initialScrollOffset: _offsetFor(widget.selected));
                return ListView.builder(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  itemExtent: _itemWidth,
                  itemCount: _range * 2 + 1,
                  itemBuilder: (context, i) =>
                      _day(_shiftDay(today, i - _range)),
                );
              },
            ),
          ),
          Semantics(
            button: true,
            label: 'Pick a date',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onCalendar,
              child: SizedBox(
                width: 48,
                height: 44,
                child: Icon(Icons.calendar_today_outlined,
                    size: 20, color: C.ink),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
