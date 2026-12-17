import '../widgets/empty_state.dart';
import '../widgets/haptic_refresh.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../widgets/extras.dart';
import '../widgets/date_sheet.dart';
import '../widgets/day_slide.dart';
import '../widgets/league_logo.dart';
import 'competition_screen.dart';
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

enum _Status { all, live, ft, ht }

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
  Timer? _timer;

  // Search
  bool _searching = false;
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
      // Live and HT only make sense today; FT only today and on past days.
      if (d != _today() && (_status == _Status.live || _status == _Status.ht)) {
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
      case _Status.ht:
        return m.isHalfTime;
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
      case _Status.ht:
        return 'No matches at half time right now';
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
          if (_searching) _searchBar() else _filterRow(),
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

  Widget _header() {
    final today = _today();
    final picked = _day != today;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('9etScore',
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800, color: C.ink)),
          if (!_searching)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Today: the calendar icon stays here, because the row below
                // is full. On another day the icon slides down into that row
                // (with the date on it) and nothing is left here.
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) {
                    final icon = child.key == const ValueKey('cal-icon');
                    return FadeTransition(
                      opacity: anim,
                      child: icon
                          // Leaving: moves down toward the row below.
                          ? SlideTransition(
                              position: Tween<Offset>(
                                      begin: const Offset(0, 0.9),
                                      end: Offset.zero)
                                  .animate(anim),
                              child: child)
                          : ScaleTransition(
                              scale: Tween<double>(begin: 0.85, end: 1)
                                  .animate(anim),
                              child: child),
                    );
                  },
                  child: picked
                      ? const SizedBox.shrink(key: ValueKey('cal-none'))
                      : KeyedSubtree(
                          key: const ValueKey('cal-icon'),
                          child: _roundButton(
                              'Pick a date',
                              Icons.calendar_today_outlined,
                              _openCalendar),
                        ),
                ),
                const SizedBox(width: 2),
                // Search
                _roundButton('Search', Icons.search, _openSearch),
                const SizedBox(width: 2),
                // Settings
                _roundButton('Settings', Icons.tune, _openSettings),
              ],
            ),
        ],
      ),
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

  /// The row under the title, all packed to the left. First the status tags
  /// (today: All, Live, FT, HT. Past days: All, FT. Future days: none), then
  /// the day buttons, then the calendar button last. On Today the calendar
  /// stays in the header (the row is full); it drops down here on other days.
  Widget _filterRow() {
    final today = _today();
    final isToday = _day == today;
    final future = _day.isAfter(today);
    final away = _daysFromToday(_day);
    final prev = _shiftDay(_day, -1);
    final next = _shiftDay(_day, 1);
    // The app only goes 30 days back and 30 days ahead.
    final canBack = _daysFromToday(prev) >= -30;
    final canFwd = _daysFromToday(next) <= 30;

    String name(DateTime d) =>
        d == today ? 'Today' : _weekdays[d.weekday - 1];

    final back = _dayButton(name(prev),
        back: true,
        strong: prev == today,
        label: prev == today ? 'Go to today' : 'Go to ${_dayLabel(prev)}',
        onTap: canBack ? () => _goDay(prev) : null);
    final fwd = _dayButton(name(next),
        strong: next == today,
        label: next == today ? 'Go to today' : 'Go to ${_dayLabel(next)}',
        onTap: canFwd ? () => _goDay(next) : null);
    // Two or more days away: a Today button in the middle, to get home fast.
    // It has no arrow, because it jumps back to today from either side.
    final mid = away.abs() >= 2
        ? _dayButton('Today',
            strong: true,
            chevron: false,
            label: 'Go to today',
            onTap: () => _goDay(today))
        : null;

    final items = <Widget>[
      if (!future) ...[
        _pill('All', _Status.all),
        if (isToday) ...[
          const SizedBox(width: 6),
          _pill('Live', _Status.live, dot: true),
        ],
        const SizedBox(width: 6),
        _pill('FT', _Status.ft),
        if (isToday) ...[
          const SizedBox(width: 6),
          _pill('HT', _Status.ht),
        ],
        const SizedBox(width: 10),
      ],
      back,
      const SizedBox(width: 6),
      if (mid != null) ...[mid, const SizedBox(width: 6)],
      fwd,
      // Not today: the calendar button slides down into the row.
      AnimatedSize(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        alignment: Alignment.centerLeft,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 240),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(
                      begin: const Offset(0, -0.9), end: Offset.zero)
                  .animate(anim),
              child: child,
            ),
          ),
          child: isToday
              ? const SizedBox.shrink(key: ValueKey('row-cal-off'))
              : Row(
                  key: const ValueKey('row-cal-on'),
                  mainAxisSize: MainAxisSize.min,
                  children: [const SizedBox(width: 6), _calendarButton()],
                ),
        ),
      ),
    ];

    // Everything sits at the left. On a narrow phone the whole row shrinks a
    // little instead of running out of the screen.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(mainAxisSize: MainAxisSize.min, children: items),
        ),
      ),
    );
  }

  /// The calendar, as a small thin teal button with the date of the open day,
  /// like "Wed 16 Dec". It only shows on days other than today.
  Widget _calendarButton() {
    return Semantics(
      button: true,
      label: 'Pick a date. Open day is ${_dayLabel(_day)}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _openCalendar,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: C.primarySoft,
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: C.primary),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.calendar_today_outlined, size: 13, color: C.primary),
                const SizedBox(width: 5),
                Text(_dayLabel(_day),
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.2,
                        fontWeight: FontWeight.w600,
                        color: C.primary)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _goDay(DateTime d) {
    HapticFeedback.selectionClick();
    _pickDay(d);
  }

  /// A day button, the same thin shape as the status tags. [back] puts the
  /// arrow on the left, otherwise it is on the right. [strong] is the teal
  /// "Today" look. A button with no [onTap] is greyed out.
  Widget _dayButton(String text,
      {required VoidCallback? onTap,
      required String label,
      bool back = false,
      bool chevron = true,
      bool strong = false}) {
    final enabled = onTap != null;
    final color = !enabled
        ? C.muted.withValues(alpha: 0.4)
        : (strong ? C.primary : C.ink);
    final arrow = Icon(back ? Icons.chevron_left : Icons.chevron_right,
        size: 15, color: color);
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Container(
            padding: !chevron
                ? const EdgeInsets.symmetric(horizontal: 8, vertical: 3)
                : EdgeInsets.fromLTRB(back ? 3 : 8, 3, back ? 8 : 3, 3),
            decoration: BoxDecoration(
              color: strong && enabled ? C.primarySoft : Colors.transparent,
              borderRadius: BorderRadius.circular(3),
              border: Border.all(
                  color: strong && enabled ? C.primary : C.border, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (back && chevron) arrow,
                Text(text,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: color,
                    )),
                if (!back && chevron) arrow,
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Thin rectangular status tag, tight around its text (small corners, no
  /// capsule). The tap area is larger than the tag so it stays easy to hit.
  Widget _pill(String label, _Status s, {bool dot = false}) {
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
              Text(label,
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
          _leagueChip('All', selected == null, () => setState(() => _league = null)),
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
                        hintText: 'Search teams or leagues',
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
    return q.isEmpty ? _searchStart() : _searchResults(q);
  }

  Widget _searchStart() {
    final today = _todayPool.where((m) => settings.allows(m.leagueCode));
    final teams = <String, Team>{};
    for (final m in today) {
      teams.putIfAbsent(m.home.id, () => m.home);
      teams.putIfAbsent(m.away.id, () => m.away);
    }
    final teamList = teams.values.take(12).toList();
    final comps = _orderedCodes([
      ...leagues.map((l) => l.code),
      ..._pool
          .where((m) => settings.allows(m.leagueCode))
          .map((m) => m.leagueCode),
    ]).where(settings.allows).toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 8),
      children: [
        if (settings.recents.isNotEmpty) ...[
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
        _sectionTitle('Playing today'),
        if (_poolLoading && teamList.isEmpty)
          const SearchRowsSkeleton()
        else if (teamList.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('No teams playing today',
                style: TextStyle(color: C.muted, fontSize: 14)),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in teamList)
                  GestureDetector(
                    onTap: () => _setQuery(t.name),
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.only(left: 8, right: 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(19),
                        border: Border.all(color: C.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TeamLogo(t.logo, size: 22),
                          const SizedBox(width: 8),
                          Text(t.name,
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: C.ink)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        _sectionTitle('Competitions'),
        // One full-width row per competition: logo and name on the left,
        // chevron on the right. Long names are cut with "..." inside the box.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              for (final c in comps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _setQuery(api.leagueName(c)),
                    child: Container(
                      height: 44,
                      width: double.infinity,
                      padding: const EdgeInsets.only(left: 12, right: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: C.border),
                      ),
                      child: Row(
                        children: [
                          LeagueLogo(c, size: 22),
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
                ),
            ],
          ),
        ),
      ],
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

    final matchHits = pool.where((m) {
      return m.home.name.toLowerCase().contains(needle) ||
          m.away.name.toLowerCase().contains(needle) ||
          _leagueMatches(m.leagueCode, needle);
    }).toList();

    if (_poolLoading && teamHits.isEmpty && matchHits.isEmpty) {
      return const SingleChildScrollView(
        physics: NeverScrollableScrollPhysics(),
        child: SearchRowsSkeleton(rows: 6),
      );
    }
    if (_poolFailed && teamHits.isEmpty && matchHits.isEmpty) {
      // The matches could not be loaded at all: say so, never "nothing found".
      return ErrorView(busyMessage, onRetry: _loadPool);
    }
    if (teamHits.isEmpty && matchHits.isEmpty) {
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
      listenable: favorites,
      builder: (context, _) {
        final fav = favorites.isFavorite(hit.team.id);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
