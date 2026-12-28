import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../services.dart';
import '../theme.dart';
import '../tips.dart';
import '../widgets/ad_banner.dart';
import '../widgets/date_sheet.dart';
import '../widgets/haptic_refresh.dart';
import '../widgets/match_tile.dart' show TeamLogo;
import '../widgets/slide_titles.dart';
import '../widgets/tab_swipe.dart';
import '../widgets/tip_motion.dart';
import '../widgets/tip_share_card.dart';
import 'match_screen.dart';
import 'team_screen.dart' show openTeam;

const _kFooter = 'Analysis from past results, not a promise. 18+ only.';
const _kTeal = Color(0xFF1BB3A6);
const _kGold = Color(0xFFC89A3A);
const _kNavy = Color(0xFF0D2D42);

Color get _green => C.dark ? const Color(0xFF3DD68C) : const Color(0xFF1F9D55);
Color get _red => C.dark ? const Color(0xFFFF6B6B) : const Color(0xFFD64545);
Color get _amber => C.dark ? const Color(0xFFE0A93B) : const Color(0xFFB7791F);

Color _liveColor(TipLiveKind k) => switch (k) {
      TipLiveKind.onTrack => _green,
      TipLiveKind.danger => _amber,
      TipLiveKind.lost => _red,
      TipLiveKind.fullTime => C.muted,
    };

/// "Locked before kick-off" with the time the tip was saved, when known.
String _lockText(TipItem t) => t.locked == null
    ? 'Locked before kick-off'
    : 'Locked before kick-off · ${formatClock(t.locked!)}';

const _kMonths = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
String _shortDate(DateTime d) => '${d.day} ${_kMonths[d.month - 1]}';

void _openRecord(BuildContext context, int tab) {
  Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => TipRecordScreen(initialTab: tab)));
}

/// The round middle button of the bottom bar: teal fill, gold ring, navy target.
class TipsNavIcon extends StatelessWidget {
  final bool selected;
  const TipsNavIcon({super.key, this.selected = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _kTeal,
        border: Border.all(color: _kGold, width: selected ? 2.5 : 2),
      ),
      child: const Icon(Icons.gps_fixed, size: 18, color: _kNavy),
    );
  }
}

// ---------------------------------------------------------- finding the match

/// Real matches (from the app's own fixtures) by id. A tip only knows the ESPN
/// match id, but the team page and match page need the full match with its
/// competition code, so it is looked up here.
final Map<String, MatchItem> _matches = {};

Future<MatchItem?> _matchFor(TipItem t) async {
  final hit = _matches[t.id];
  if (hit != null) return hit;
  final k = t.kick;
  final base = DateTime(k.year, k.month, k.day);
  for (final off in const [0, -1, 1]) {
    final day = base.add(Duration(days: off));
    List<MatchItem>? list;
    try {
      list = await api.fixturesByDate(day);
    } catch (_) {
      list = await api.cachedFixtures(day);
    }
    for (final m in list ?? const <MatchItem>[]) {
      _matches[m.id] = m;
    }
    final found = _matches[t.id];
    if (found != null) return found;
  }
  return null;
}

Future<void> _openMatch(BuildContext context, TipItem t) async {
  final m = await _matchFor(t);
  if (m == null || !context.mounted) return;
  Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => MatchScreen(m)));
}

/// Opens the team page of one side of the tip, the same page the Scores and
/// Favorites screens open.
Future<void> _openTeam(BuildContext context, TipItem t, bool home) async {
  final m = await _matchFor(t);
  if (m == null || !context.mounted) return;
  openTeam(context, home ? m.home : m.away, m.leagueCode);
}

void _openAnalysis(BuildContext context, TipItem t) {
  Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => TipAnalysisScreen(t)));
}

// ------------------------------------------------------------------- screen

/// The Tips tab: a fixed header (title, record, Safe or Bold), then the tips
/// as plain rows grouped by day, like the Scores screen.
class TipsScreen extends StatefulWidget {
  const TipsScreen({super.key});

  @override
  State<TipsScreen> createState() => _TipsScreenState();
}

class _TipsScreenState extends State<TipsScreen> {
  /// Lists already celebrated since the app opened ("day-tier").
  final Set<String> _rained = {};

  int _tab = 0; // 0 Safe, 1 Bold, 2 Big Teams
  bool get _bold => _tab == 1;
  bool _hasBig = false;

  /// A past day picked with the calendar (yyyy-mm-dd). Null means today.
  String? _pickedDay;

  @override
  void initState() {
    super.initState();
    tipsStore.addListener(_onStore);
    tipOpenRequest.addListener(_maybeOpen);
    tipsStore.load();
    tipLive.start();
  }

  @override
  void dispose() {
    tipsStore.removeListener(_onStore);
    tipOpenRequest.removeListener(_maybeOpen);
    tipLive.stop();
    super.dispose();
  }

  void _onStore() {
    if (!mounted) return;
    setState(() {});
    _warm();
    _maybeOpen();
    // New tips may already be playing: look at the live scores now.
    tipLive.refresh();
  }

  /// The calendar: pick a day of the last 30 days that has tips.
  Future<void> _pickDay(TipsData d) async {
    final today = DateTime.tryParse(d.today);
    if (today == null) return;
    final have = <String>{for (final t in d.tips) t.day, d.today};
    // The same bottom sheet as the Scores calendar. Days without tips are grey.
    final picked = await showDateSheet(
      context,
      selected: DateTime.tryParse(_pickedDay ?? d.today) ?? today,
      today: today,
      first: DateTime(today.year, today.month, today.day - 29),
      last: today,
      enabled: (x) => have.contains(tipDayText(x)),
    );
    if (picked == null || !mounted) return;
    final text = tipDayText(picked);
    setState(() => _pickedDay = text == d.today ? null : text);
  }

  Future<void> _reload() async {
    await tipsStore.load();
    await tipLive.refresh(force: true);
  }

  /// Looks up today's matches quietly, so a tap on a team opens at once.
  void _warm() {
    final d = tipsStore.data;
    if (d == null) return;
    var n = 0;
    for (final t in d.tips) {
      if (t.day != d.today || _matches.containsKey(t.id)) continue;
      if (++n > 8) break;
      _matchFor(t).then<void>((_) {}, onError: (_) {});
    }
  }

  /// A tapped push asks for one tip's analysis. Wait until the list has it.
  void _maybeOpen() {
    final id = tipOpenRequest.value;
    if (id == null) return;
    final d = tipsStore.data;
    if (d == null) return;
    TipItem? found;
    for (final t in d.tips) {
      if (t.id == id) found = t;
    }
    if (found == null) {
      if (!tipsStore.loading) tipOpenRequest.value = null;
      return;
    }
    tipOpenRequest.value = null;
    final tip = found;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openAnalysis(context, tip);
    });
  }

  static String _prevDay(String day) {
    final d = DateTime.tryParse(day);
    if (d == null) return '';
    return DateTime.utc(d.year, d.month, d.day - 1)
        .toIso8601String()
        .substring(0, 10);
  }

  static String _dayLabel(String day, String today) {
    if (day == today) return 'Today';
    if (day == _prevDay(today)) return 'Yesterday';
    final dt = DateTime.tryParse(day);
    return dt == null ? day : _shortDate(dt);
  }

  @override
  Widget build(BuildContext context) {
    final d = tipsStore.data;
    _hasBig = d != null &&
        d.tips.any((t) => t.tier == 'big' && t.day == (_pickedDay ?? d.today));
    if (_tab == 2 && !_hasBig) _tab = 0;
    final tier = const ['safe', 'bold', 'big'][_tab];

    // The header stays fixed. Only the list below it scrolls.
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Text('Tips',
                  style: TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800, color: C.ink)),
              const Spacer(),
              if (d != null)
                _RecordPill(
                  record: [d.safe, d.bold, d.big][_tab],
                  onTap: () {
                    _openRecord(context, _tab);
                  },
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(
            children: [
              SlideTitles(
                labels: ['Safe', 'Bold', if (_hasBig) 'Big Teams'],
                index: _tab,
                onChanged: (i) => setState(() => _tab = i),
                big: 20,
                small: 16,
              ),
              const Spacer(),
              if (d != null)
                _DayButton(
                  label: _pickedDay == null
                      ? null
                      : _shortDate(DateTime.parse(_pickedDay!)),
                  onTap: () => _pickDay(d),
                ),
            ],
          ),
        ),
      ],
    );

    final children = <Widget>[];
    if (d == null) {
      if (tipsStore.failed && !tipsStore.loading) {
        children.add(const _Message(
            title: 'Tips could not load',
            line: 'Check your internet and pull down to try again.'));
      } else {
        children.add(const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        ));
      }
    } else {
      if (_bold) {
        children.add(Container(
          width: double.infinity,
          color: _amber.withValues(alpha: 0.12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 18, color: _amber),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Bold tips are riskier and lose more often.',
                    style: TextStyle(fontSize: 13, color: C.ink)),
              ),
            ],
          ),
        ));
      }

      final byDay = <String, List<TipItem>>{};
      for (final t in d.tips.where((t) => t.tier == tier)) {
        byDay.putIfAbsent(t.day, () => []).add(t);
      }
      // One day at a time: today, or the day picked with the calendar. An
      // empty day always has a section, so it can say why.
      final shown = _pickedDay ?? d.today;
      // Confetti only when this list of today is all Won, and only while the
      // Tips tab is the one on screen.
      final mine = byDay[d.today]?.where((t) => t.market != 'none') ?? const [];
      if (shown == d.today &&
          TickerMode.of(context) &&
          mine.isNotEmpty &&
          mine.every((t) => t.status == 'won') &&
          _rained.add('${d.today}-$tier')) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) rainConfetti(context);
        });
      }
      final List<String> days;
      if (shown.isEmpty) {
        days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
      } else {
        byDay.putIfAbsent(shown, () => []);
        days = [shown];
      }
      // The strongest Safe tip of today goes at the top.
      final featured = tier == 'safe' ? tipOfDay(d.tips, d.today) : null;
      for (final day in days) {
        final list = byDay[day]!..sort((a, b) => a.kick.compareTo(b.kick));
        children.add(_Band(_dayLabel(day, d.today)));
        if (list.isEmpty && day != d.today) {
          children.add(_Message(
              title: 'No ${const ['Safe', 'Bold', 'Big Teams'][_tab]} tips this day',
              line: 'Pick another day with the calendar.'));
        } else if (list.isEmpty) {
          children.add(_Message(
              title: d.published
                  ? 'No strong tip today'
                  : 'Tips are coming',
              line: d.published
                  ? 'We only show a tip when the numbers are strong enough.'
                  : 'Check back soon. New tips are made after 12:00am.'));
        } else {
          final star = day == d.today ? featured : null;
          var slot = 0;
          if (star != null) {
            children.add(SlideIn(
                key: ValueKey('in-${star.id}'),
                id: star.id,
                index: slot++,
                child: _FeaturedTip(tip: star)));
          }
          for (final t in list) {
            if (star != null && t.id == star.id) continue;
            children.add(SlideIn(
                key: ValueKey('in-${t.id}'),
                id: t.id,
                index: slot++,
                child: _TipRow(tip: t)));
          }
        }
      }
    }

    children.add(Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      child: Text(_kFooter,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: C.muted)),
    ));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        // Swipe left for Bold, right for Safe.
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragEnd: (d) {
              final v = d.primaryVelocity ?? 0;
              if (v.abs() < 250) return;
              final next = _tab + (v < 0 ? 1 : -1);
              // Past the first or last title, the swipe changes the bottom tab.
              if (next < 0 || next > (_hasBig ? 2 : 1)) {
                swipeBottomTab?.call(v < 0 ? 1 : -1);
              } else {
                setState(() => _tab = next);
              }
            },
            child: HapticRefresh(
              onRefresh: _reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                children: children,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- pieces

/// A thin record button for the header: the last 30 days, won and lost.
/// The calendar button next to Safe and Bold. Looks exactly like the one on
/// Scores: a plain icon, and a small tinted tag with the date once another
/// day is picked.
class _DayButton extends StatelessWidget {
  final String? label;
  final VoidCallback onTap;
  const _DayButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final picked = label != null;
    return Semantics(
      button: true,
      label: 'Pick a day',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          height: picked ? 32 : 40,
          width: picked ? null : 44,
          padding: picked
              ? const EdgeInsets.symmetric(horizontal: 10)
              : EdgeInsets.zero,
          decoration: picked
              ? BoxDecoration(
                  color: C.primarySoft,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: C.primary),
                )
              : null,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.calendar_today_outlined,
                  size: picked ? 15 : 22, color: picked ? C.primary : C.ink),
              if (picked) ...[
                const SizedBox(width: 5),
                Text(label!,
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: C.primary)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordPill extends StatelessWidget {
  final TipRecord record;
  final VoidCallback onTap;
  const _RecordPill({required this.record, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: _pill(),
    );
  }

  Widget _pill() {
    return Container(
      height: 28,
      padding: const EdgeInsets.only(left: 12, right: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: C.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('30 days',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: C.muted)),
          const SizedBox(width: 10),
          Icon(Icons.check, size: 14, color: _green),
          const SizedBox(width: 2),
          Text('${record.won}',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: _green)),
          const SizedBox(width: 10),
          Icon(Icons.close, size: 14, color: _red),
          const SizedBox(width: 2),
          Text('${record.lost}',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: _red)),
          const SizedBox(width: 2),
          Icon(Icons.chevron_right, size: 16, color: C.muted),
        ],
      ),
    );
  }
}

/// The grey band above a group, like the competition name on Scores.
class _Band extends StatelessWidget {
  final String text;
  const _Band(this.text);

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: C.adBg,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(text,
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: C.muted)),
      );
}

class _Message extends StatelessWidget {
  final String title;
  final String line;
  const _Message({required this.title, required this.line});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: C.border)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          children: [
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700, color: C.ink)),
            const SizedBox(height: 4),
            Text(line,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: C.muted)),
          ],
        ),
      );
}

class _StatusPill extends StatelessWidget {
  final String status;
  const _StatusPill(this.status);

  @override
  Widget build(BuildContext context) {
    late final Color color;
    late final IconData icon;
    late final String text;
    switch (status) {
      case 'won':
        color = _green;
        icon = Icons.check;
        text = 'Won';
        break;
      case 'lost':
        color = _red;
        icon = Icons.close;
        text = 'Lost';
        break;
      case 'void':
        color = C.muted;
        icon = Icons.remove;
        text = 'Void';
        break;
      default:
        color = C.muted;
        icon = Icons.schedule;
        text = 'Pending';
    }
    return _PillBox(color: color, icon: icon, text: text);
  }
}

/// How a tip is doing while its match is on: On track, In danger, and so on.
class _LivePill extends StatelessWidget {
  final TipLive live;
  const _LivePill(this.live);

  @override
  Widget build(BuildContext context) {
    final icon = switch (live.kind) {
      TipLiveKind.onTrack => Icons.trending_up,
      TipLiveKind.danger => Icons.warning_amber_rounded,
      TipLiveKind.lost => Icons.trending_down,
      TipLiveKind.fullTime => Icons.schedule,
    };
    return _PillBox(
        color: _liveColor(live.kind), icon: icon, text: live.pill);
  }
}

class _PillBox extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String text;
  const _PillBox({required this.color, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(text,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

/// A small lock line: the tip was saved before kick-off and cannot change.
class _LockLine extends StatelessWidget {
  final TipItem tip;
  const _LockLine(this.tip);

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(Icons.lock_outline, size: 13, color: C.muted),
          const SizedBox(width: 5),
          Expanded(
            child: Text(_lockText(tip),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: C.muted)),
          ),
        ],
      );
}

/// One team: crest, name and the score once the match is over. Tapping the
/// crest or name opens the team page, like on Scores and Favorites.
class _TeamLine extends StatelessWidget {
  final TipTeam team;
  final int? score;
  final double crest;
  final VoidCallback onTap;
  const _TeamLine(
      {required this.team,
      required this.onTap,
      this.score,
      this.crest = 24});

  @override
  Widget build(BuildContext context) {
    final fav = favorites.isFavorite(team.id);
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Row(
              children: [
                TeamLogo(team.logo, size: crest),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(team.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: fav ? FontWeight.w700 : FontWeight.w500,
                          color: C.ink)),
                ),
              ],
            ),
          ),
        ),
        if (fav)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Icon(Icons.star, size: 16, color: C.gold),
          ),
        if (score != null)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text('$score',
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700, color: C.ink)),
          ),
      ],
    );
  }
}

/// One tip as a plain row: kick-off time on the left, both teams, then the
/// tip and its status. Tap the row for the analysis.
class _TipRow extends StatelessWidget {
  final TipItem tip;
  const _TipRow({required this.tip});

  @override
  Widget build(BuildContext context) {
    // A match with no tip is closed as void: it still shows FT and its score.
    final finished = tip.isSettled ||
        (tip.market == 'none' && !tip.isPending && tip.hasScore);
    return ListenableBuilder(
      listenable: Listenable.merge([favorites, tipLive]),
      builder: (context, _) {
        final live = tip.isPending ? tipLive.of(tip) : null;
        return SoftPress(
        onTap: () => _openAnalysis(context, tip),
        child: Container(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: C.border)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 64,
                child: Padding(
                  padding: const EdgeInsets.only(top: 3, right: 4),
                  // One line always: with large phone text it shrinks to fit.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                        live != null
                            ? live.minute
                            : (finished ? 'FT' : formatClock(tip.kick)),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: live != null ? C.primary : C.muted)),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (tip.leagueName.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(tip.leagueName,
                            style: TextStyle(fontSize: 12, color: C.muted)),
                      ),
                    _TeamLine(
                        team: tip.home,
                        score: live?.home ?? tip.scoreHome,
                        onTap: () => _openTeam(context, tip, true)),
                    const SizedBox(height: 8),
                    _TeamLine(
                        team: tip.away,
                        score: live?.away ?? tip.scoreAway,
                        onTap: () => _openTeam(context, tip, false)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(children: [
                              TextSpan(
                                  text: tip.label,
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: C.ink)),
                              TextSpan(
                                  text:
                                      tip.market == 'none' ? '' : '  ${tip.strengthName}',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: tip.isRisky
                                          ? C.danger
                                          : (tip.isStrong ? _kGold : C.muted))),
                            ]),
                          ),
                        ),
                        const SizedBox(width: 8),
                        WonStamp(
                          key: ValueKey('won-${tip.id}'),
                          tipId: tip.id,
                          won: tip.status == 'won',
                          fresh: tipsStore.data?.today == tip.day,
                          child: tip.market == 'none'
                              ? const SizedBox.shrink()
                              : live != null
                                  ? _LivePill(live)
                                  : _StatusPill(tip.status),
                        ),
                      ],
                    ),
                    if (tip.market != 'none') const SizedBox(height: 6),
                    if (tip.market == 'none')
                      const SizedBox.shrink()
                    else if (live != null)
                      Text(live.note,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _liveColor(live.kind)))
                    else
                      _LockLine(tip),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      },
    );
  }
}

/// Tip of the day: the strongest Safe tip, at the top of Today with a star.
class _FeaturedTip extends StatelessWidget {
  final TipItem tip;
  const _FeaturedTip({required this.tip});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              Icon(Icons.star_rounded, size: 18, color: _kGold),
              SizedBox(width: 6),
              Text('Tip of the day',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                      color: _kGold)),
            ],
          ),
        ),
        _TipRow(tip: tip),
      ],
    );
  }
}

// ---------------------------------------------------------------- analysis

/// Why one tip was picked. Plain full-width rows and grey bands, like the
/// match page: the match (tap for details), the tip, the checks, the goals.
class TipAnalysisScreen extends StatelessWidget {
  final TipItem tip;
  const TipAnalysisScreen(this.tip, {super.key});

  @override
  Widget build(BuildContext context) {
    final goalsHome = tip.goalsHome;
    final goalsAway = tip.goalsAway;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(dark: C.dark),
      child: Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 16, 4),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.arrow_back, color: C.ink),
                    ),
                    Expanded(
                      child: Text('Tip analysis',
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: C.ink)),
                    ),
                    IconButton(
                      tooltip: 'Share tip',
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        showTipShareCard(context, tip);
                      },
                      icon: Icon(Icons.ios_share, color: C.ink),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListenableBuilder(
                  listenable: tipLive,
                  builder: (context, _) {
                    final live = tip.isPending ? tipLive.of(tip) : null;
                    final banner = _banner(live);
                    return ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _matchRow(context, live),
                    _tipRow(live),
                    if (banner != null) banner,
                    const _Band('Why we picked it'),
                    ..._reasons(),
                    if (goalsHome != null && goalsAway != null) ...[
                      const _Band('Goals in the last 5 matches'),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                        child: Text('Total goals in each match, newest first.',
                            style: TextStyle(fontSize: 12, color: C.muted)),
                      ),
                      _goalsRow(context, tip.home, goalsHome, true),
                      _goalsRow(context, tip.away, goalsAway, false),
                    ],
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 28),
                      child: Text('$_kFooter Play responsibly.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: C.muted)),
                    ),
                  ],
                );
                  },
                ),
              ),
              // A small banner ad stays at the bottom. It takes no space until
              // an ad has loaded.
              Container(
                width: double.infinity,
                color: C.nav,
                child: const Center(child: AdBanner()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The match, with a chevron: tap it for the full match details.
  Widget _matchRow(BuildContext context, TipLive? live) {
    final finished = tip.isSettled;
    final stage = live != null
        ? live.minute
        : (finished ? 'Full time' : formatClock(tip.kick));
    final when = tip.leagueName.isEmpty ? stage : '${tip.leagueName} · $stage';
    return InkWell(
      onTap: () => _openMatch(context, tip),
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: C.border)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(when, style: TextStyle(fontSize: 12, color: C.muted)),
                  const SizedBox(height: 8),
                  _TeamLine(
                      team: tip.home,
                      score: live?.home ?? tip.scoreHome,
                      crest: 28,
                      onTap: () => _openTeam(context, tip, true)),
                  const SizedBox(height: 8),
                  _TeamLine(
                      team: tip.away,
                      score: live?.away ?? tip.scoreAway,
                      crest: 28,
                      onTap: () => _openTeam(context, tip, false)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: C.muted),
          ],
        ),
      ),
    );
  }

  /// The tip itself: its name, how many checks passed, and the status.
  Widget _tipRow(TipLive? live) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: C.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tip.label,
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: C.ink)),
                const SizedBox(height: 2),
                Text(
                    tip.market == 'none' ? 'No tip for this match' : (tip.isRisky ? 'Risky · hard to call' : 'Passed ${tip.passed} of ${tip.total} checks · ${tip.strengthName}'),
                    style: TextStyle(fontSize: 13, color: C.muted)),
                const SizedBox(height: 6),
                _LockLine(tip),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (tip.market != 'none')
            WonStamp(
              key: ValueKey('won-${tip.id}'),
              tipId: tip.id,
              won: tip.status == 'won',
              fresh: tipsStore.data?.today == tip.day,
              child: live != null ? _LivePill(live) : _StatusPill(tip.status),
            ),
        ],
      ),
    );
  }

  Widget? _banner(TipLive? live) {
    if (live != null) {
      final icon = switch (live.kind) {
        TipLiveKind.onTrack => Icons.trending_up,
        TipLiveKind.danger => Icons.warning_amber_rounded,
        TipLiveKind.lost => Icons.trending_down,
        TipLiveKind.fullTime => Icons.schedule,
      };
      return _bannerBox(_liveColor(live.kind), icon,
          'Live now. ${live.pill}. ${live.minute}, score ${live.home} - ${live.away}. ${live.note}.');
    }
    if (tip.status == 'void') {
      return _bannerBox(C.muted, Icons.remove_circle_outline,
          'Void. The match did not finish, so this tip is not counted.');
    }
    if (tip.isSettled && tip.hasScore) {
      final won = tip.status == 'won';
      final goals = tip.scoreHome! + tip.scoreAway!;
      return _bannerBox(
          won ? _green : _red,
          won ? Icons.check_circle_outline : Icons.cancel_outlined,
          '${won ? 'Won' : 'Lost'}. Final score ${tip.scoreHome} - ${tip.scoreAway}, $goals ${goals == 1 ? 'goal' : 'goals'}.');
    }
    return null;
  }

  Widget _bannerBox(Color color, IconData icon, String text) => Container(
        width: double.infinity,
        color: color.withValues(alpha: 0.12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
            ),
          ],
        ),
      );

  List<Widget> _reasons() {
    final reasons = tip.reasons;
    if (reasons == null || reasons.isEmpty) {
      return [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          child: Text('The reasons are kept for 2 days after the match.',
              style: TextStyle(fontSize: 13, color: C.muted)),
        ),
      ];
    }
    return [
      for (final r in reasons)
        Container(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: C.border)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(r.ok ? Icons.check_circle : Icons.remove_circle_outline,
                  size: 22, color: r.ok ? _green : C.muted),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.title,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: C.ink)),
                    const SizedBox(height: 2),
                    Text(r.text,
                        style: TextStyle(fontSize: 13, color: C.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
    ];
  }

  /// One team and its last 5 totals in a row, like a table line.
  Widget _goalsRow(
      BuildContext context, TipTeam team, List<int> goals, bool home) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: C.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openTeam(context, tip, home),
              child: Row(
                children: [
                  TeamLogo(team.logo, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(team.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: C.ink)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          for (final g in goals)
            SizedBox(
              width: 28,
              child: Text('$g',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700, color: C.ink)),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ track record

/// Every finished tip of one kind, with the win percent, the current winning
/// streak and a dot for each of the last 20 tips. Losses are shown too.
class TipRecordScreen extends StatefulWidget {
  final int initialTab;
  const TipRecordScreen({super.key, this.initialTab = 0});

  @override
  State<TipRecordScreen> createState() => _TipRecordScreenState();
}

class _TipRecordScreenState extends State<TipRecordScreen> {
  late int _tab = widget.initialTab; // 0 Safe, 1 Bold, 2 Big Teams
  bool _risky = false; // Big Teams only: show the Risky record

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle(dark: C.dark),
      child: Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 16, 4),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.arrow_back, color: C.ink),
                    ),
                    Expanded(
                      child: Row(children: [
                    Flexible(
                      child: Text('Track record',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: C.ink)),
                    ),
                    // Only Big Teams has Risky tips.
                    if (_tab == 2) ...[
                      const SizedBox(width: 8),
                      _recordChoice('Main', false),
                      _recordChoice('Risky', true),
                    ],
                      ]),
                    ),
                    IconButton(
                      tooltip: 'About this record',
                      onPressed: _showInfo,
                      icon: Icon(Icons.info_outline, color: C.ink),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListenableBuilder(
                  listenable: tipsStore,
                  builder: (context, _) => _body(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The picked word is green and bolder.
  Widget _recordChoice(String label, bool risky) {
    final on = _risky == risky;
    return Semantics(
      selected: on,
      child: TextButton(
        style: TextButton.styleFrom(
            minimumSize: const Size(44, 48),
            padding: const EdgeInsets.symmetric(horizontal: 7)),
        onPressed: () {
          if (on) return;
          HapticFeedback.selectionClick();
          setState(() => _risky = risky);
        },
        child: Text(label,
            style: TextStyle(
                fontSize: 15,
                fontWeight: on ? FontWeight.w800 : FontWeight.w500,
                color: on ? C.primary : C.muted)),
      ),
    );
  }

  void _showInfo() {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('About this record',
                  style: TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700, color: C.ink)),
              const SizedBox(height: 12),
              Text(
                  'Every tip is saved before kick-off. Nobody can change or delete it afterwards, and wins and losses both show here.',
                  style: TextStyle(fontSize: 14, height: 1.4, color: C.ink)),
              const SizedBox(height: 10),
              Text(_kFooter,
                  style: TextStyle(fontSize: 14, height: 1.4, color: C.muted)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabs(bool hasBig) => SlideTitles(
        labels: ['Safe', 'Bold', if (hasBig) 'Big Teams'],
        index: _tab,
        onChanged: (i) => setState(() => _tab = i),
        big: 20,
        small: 16,
      );

  Widget _body() {
    final d = tipsStore.data;
    if (d == null) {
      return const _Message(
          title: 'No record to show yet',
          line: 'Go back to Tips and pull down to load it.');
    }
    final hasBig = d.tips.any((t) => t.tier == 'big');
    if (_tab == 2 && !hasBig) _tab = 0;
    final tier = const ['safe', 'bold', 'big'][_tab];
    final risky = _tab == 2 && _risky;
    final st = tipStats(d.tips, tier, risky: risky);
    final listed = d.tips
        .where((t) =>
            t.tier == tier &&
            !t.isPending &&
            t.isRisky == risky &&
            t.market != 'none')
        .toList()
      ..sort((a, b) => b.kick.compareTo(a.kick));

    return HapticRefresh(
      onRefresh: tipsStore.load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPersistentHeader(
              pinned: true, delegate: _RecordHeader(_tabs(hasBig), st, risky)),
          SliverList(
            delegate: SliverChildListDelegate([
              if (listed.isNotEmpty) ...[
                const _Band('Every finished tip, last 30 days'),
                for (final t in listed) _RecordRow(tip: t),
              ],
              const SizedBox(height: 28),
            ]),
          ),
        ],
      ),
    );
  }
}

/// Tabs plus the numbers. While the list scrolls up, the percent and the three
/// counts slide and shrink into the empty space beside Safe and Bold.
class _RecordHeader extends SliverPersistentHeaderDelegate {
  final Widget tabs;
  final TipStats st;
  final bool risky;
  _RecordHeader(this.tabs, this.st, this.risky);

  @override
  double get minExtent => 100;

  @override
  double get maxExtent => st.played < 10 ? 224 : 190;

  @override
  bool shouldRebuild(_RecordHeader old) => true;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final m = Curves.easeInOut.transform(t);
    double mix(double a, double b) => a + (b - a) * m;
    final fade = (1 - t * 2.5).clamp(0.0, 1.0);

    Widget stat(int i, double w, String label, int value, Color color) {
      return Positioned(
        key: ValueKey('rec-$label'),
        left: mix(16 + i * (w - 32) / 3, 16 + i * 80),
        top: mix(116, 55),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CountUp(
                value: value,
                style: TextStyle(
                    fontSize: mix(22, 16),
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    color: color)),
            Text(label,
                style: TextStyle(fontSize: mix(12, 10), color: C.muted)),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: C.bg,
        border: Border(bottom: BorderSide(color: C.border)),
      ),
      // Fixed text size here, so large phone fonts cannot make items overlap.
      child: MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.noScaling),
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(left: 16, top: 8, child: tabs),
              if (st.played == 0)
                Positioned(
                  left: 16,
                  right: 16,
                  top: 80,
                  child: Opacity(
                    opacity: fade,
                    child: Text(
                        'No finished tips yet. Results show here after the matches end.',
                        style: TextStyle(fontSize: 13, color: C.muted)),
                  ),
                )
              else ...[
                Positioned(
                  key: const ValueKey('rec-percent'),
                  left: mix(16, w - 68),
                  top: mix(58, 13),
                  child: CountUp(
                      value: st.percent ?? 0,
                      suffix: '%',
                      style: TextStyle(
                          fontSize: mix(40, 21),
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                          color: C.ink)),
                ),
                if (fade > 0)
                  Positioned(
                    left: 122,
                    right: 16,
                    top: 66 - shrinkOffset,
                    child: Opacity(
                      opacity: fade,
                      child: Text(
                          'won, ${st.won} of ${st.played} finished ${risky ? 'risky ' : ''}tips in the last 30 days',
                          style: TextStyle(fontSize: 13, color: C.muted)),
                    ),
                  ),
                stat(0, w, 'Won', st.won, _green),
                stat(1, w, 'Lost', st.lost, _red),
                stat(2, w, 'Win streak', st.streak, C.ink),
                if (st.played < 10 && fade > 0)
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 176 - shrinkOffset,
                    child: Opacity(
                      opacity: fade,
                      child: Text(
                          'Early days. With only a few tips the percent can change a lot.',
                          style: TextStyle(fontSize: 12, color: C.muted)),
                    ),
                  ),
              ],
            ],
          );
        }),
      ),
    );
  }
}

/// One finished tip in the track record. Tap for the analysis.
class _RecordRow extends StatelessWidget {
  final TipItem tip;
  const _RecordRow({required this.tip});

  @override
  Widget build(BuildContext context) {
    return SoftPress(
      onTap: () => _openAnalysis(context, tip),
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: C.border)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 56,
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(_shortDate(tip.kick),
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: C.muted)),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${tip.home.name} v ${tip.away.name}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: C.ink)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                            tip.hasScore
                                ? '${tip.label}  ${tip.scoreHome} - ${tip.scoreAway}'
                                : tip.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: C.ink)),
                      ),
                      const SizedBox(width: 8),
                      _StatusPill(tip.status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _LockLine(tip),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
