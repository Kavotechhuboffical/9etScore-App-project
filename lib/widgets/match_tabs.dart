import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../match_detail.dart';
import '../models.dart';
import '../screens/match_screen.dart';
import '../screens/player_screen.dart';
import '../screens/team_screen.dart';
import '../theme.dart';
import 'goal_score.dart';
import 'match_tile.dart';
import 'skeleton.dart';
import 'tip_motion.dart' show CountUp;

Color get _homeColor => C.primary;
Color get _awayColor => C.gold;

Widget _card({required Widget child, EdgeInsets? padding}) {
  return Container(
    width: double.infinity,
    padding: padding ?? const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: C.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: C.border),
    ),
    child: child,
  );
}

/// Same spacing as [_card], with no box: it sits on the page, under the tabs.
Widget _flat({required Widget child, EdgeInsets? padding}) => Padding(
    padding: padding ?? const EdgeInsets.all(16), child: child);

Widget _emptyNote(String text) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(32, 80, 32, 0),
    child: Text(text,
        textAlign: TextAlign.center,
        style: TextStyle(
            color: C.muted, fontWeight: FontWeight.w600, height: 1.4)),
  );
}

// ------------------------------------------------------------------ Summary

class SummaryTab extends StatelessWidget {
  final MatchItem match;
  final MatchDetail detail;
  const SummaryTab({super.key, required this.match, required this.detail});

  @override
  Widget build(BuildContext context) {
    if (match.notStarted) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _emptyNote(
              'The match has not started yet.\nGoals, cards and key moments will show here.'),
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _info()),
        ],
      );
    }
    final pulse = computePulse(detail);
    final events = detail.events;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_infoRows() != null) ...[
                _infoRows()!,
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, thickness: 1, color: C.border),
                ),
              ],
              Row(
                children: [
                  Text('Match pulse',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: C.ink)),
                  const Spacer(),
                  _legend(_homeColor, match.home.name),
                  const SizedBox(width: 12),
                  _legend(_awayColor, match.away.name),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 140,
                width: double.infinity,
                child: CustomPaint(
                  painter: _PulsePainter(
                    pulse: pulse,
                    home: _homeColor,
                    away: _awayColor,
                    line: C.border,
                    marker: C.onPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final l in ["0'", "15'", "30'", 'HT', "60'", "75'", "90'"])
                    Text(l, style: TextStyle(fontSize: 11, color: C.muted)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text('Key events',
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w600, color: C.ink)),
        ),
        if (events.isEmpty)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text('No key events yet.',
                style: TextStyle(color: C.muted, fontSize: 14)),
          )
        else
          for (final e in events) _eventRow(e),
      ],
    );
  }

  Widget _info() {
    final r = _infoRows();
    if (r == null) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(bottom: 6), child: _card(child: r));
  }

  Widget? _infoRows() {
    final rows = <(IconData, String, String)>[
      if (detail.aggregate.isNotEmpty)
        (Icons.functions, 'Total of both games', detail.aggregate),
      if (detail.venue.isNotEmpty)
        (Icons.stadium_outlined, 'Stadium', detail.venue),
      if (detail.referee.isNotEmpty)
        (Icons.sports, 'Referee', detail.referee),
    ];
    if (rows.isEmpty) return null;
    return Column(children: [
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Icon(r.$1, size: 16, color: C.primary),
                const SizedBox(width: 8),
                Text(r.$2, style: TextStyle(fontSize: 12, color: C.muted)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(r.$3,
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 13, color: C.ink)),
                ),
              ]),
            ),
        ]);
  }

  Widget _legend(Color c, String name) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 90),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Flexible(
            child: Text(name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: C.muted)),
          ),
        ],
      ),
    );
  }

  String _teamName(String id) {
    if (id == match.home.id) return match.home.name;
    if (id == match.away.id) return match.away.name;
    return '';
  }

  Widget _eventRow(MatchEvent e) {
    Widget icon;
    String title;
    String sub = '';
    switch (e.kind) {
      case EventKind.goal:
        icon = Icon(Icons.sports_soccer, size: 18, color: C.ink);
        title = e.ownGoal ? 'Own goal' : (e.penalty ? 'Penalty goal' : 'Goal');
        sub = [
          _teamName(e.teamId),
          if (e.player.isNotEmpty)
            e.assist.isNotEmpty ? '${e.player}, assist ${e.assist}' : e.player,
        ].where((s) => s.isNotEmpty).join(' · ');
      case EventKind.yellow:
        icon = _cardIcon(const Color(0xFFF2D24A));
        title = 'Yellow card';
        sub = [_teamName(e.teamId), e.player]
            .where((s) => s.isNotEmpty)
            .join(' · ');
      case EventKind.red:
        icon = _cardIcon(C.danger);
        title = 'Red card';
        sub = [_teamName(e.teamId), e.player]
            .where((s) => s.isNotEmpty)
            .join(' · ');
      case EventKind.sub:
        icon = Icon(Icons.swap_vert, size: 18, color: C.muted);
        title = 'Substitution';
        sub = e.text.isNotEmpty
            ? e.text
            : [_teamName(e.teamId), e.player]
                .where((s) => s.isNotEmpty)
                .join(' · ');
      case EventKind.halftime:
        icon = Container(width: 18, height: 2, color: C.muted);
        title = 'Half time';
        sub = '';
      case EventKind.fulltime:
        icon = Container(width: 18, height: 2, color: C.muted);
        title = 'Full time';
        sub = '';
      case EventKind.other:
        icon = Icon(Icons.circle, size: 8, color: C.muted);
        title = e.typeText.isNotEmpty ? e.typeText : 'Event';
        sub = e.text == e.typeText ? '' : e.text;
    }
    final minute = e.kind == EventKind.halftime
        ? 'HT'
        : (e.kind == EventKind.fulltime ? 'FT' : e.clock);
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: C.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 44,
            child: Text(minute,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: C.muted)),
          ),
          SizedBox(width: 28, child: Align(alignment: Alignment.centerLeft, child: icon)),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                      text: title,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (sub.isNotEmpty)
                    TextSpan(text: '  $sub', style: TextStyle(color: C.muted)),
                ],
              ),
              style: TextStyle(fontSize: 14, height: 1.3, color: C.ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardIcon(Color c) => Container(
        width: 11,
        height: 15,
        margin: const EdgeInsets.only(left: 3),
        decoration:
            BoxDecoration(color: c, borderRadius: BorderRadius.circular(2)),
      );
}

/// Bars up for the home side, bars down for the away side, goals as dots.
class _PulsePainter extends CustomPainter {
  final PulseData pulse;
  final Color home;
  final Color away;
  final Color line;
  final Color marker;
  const _PulsePainter({
    required this.pulse,
    required this.home,
    required this.away,
    required this.line,
    required this.marker,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const n = 90;
    final cy = size.height / 2;
    final maxBar = cy - 26;
    final slot = size.width / n;
    final barW = slot * 0.62;

    final linePaint = Paint()
      ..color = line
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, cy), Offset(size.width, cy), linePaint);

    // Dashed half time line.
    final midX = size.width / 2;
    for (double y = 18; y < size.height - 18; y += 8) {
      canvas.drawLine(Offset(midX, y), Offset(midX, y + 4), linePaint);
    }

    final homePaint = Paint()..color = home;
    final awayPaint = Paint()..color = away;
    for (var i = 0; i < n; i++) {
      if (i >= pulse.elapsed) break;
      final x = i * slot + (slot - barW) / 2;
      final hh = 3 + maxBar * pulse.home[i];
      final ah = 3 + maxBar * pulse.away[i];
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, cy - 1 - hh, barW, hh),
          topLeft: const Radius.circular(2),
          topRight: const Radius.circular(2),
        ),
        homePaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, cy + 1, barW, ah),
          bottomLeft: const Radius.circular(2),
          bottomRight: const Radius.circular(2),
        ),
        awayPaint,
      );
    }

    for (final g in pulse.goals) {
      final x = (g.minute - 0.5) * slot;
      final y = g.home ? 11.0 : size.height - 11;
      canvas.drawCircle(Offset(x, y), 9, Paint()..color = g.home ? home : away);
      canvas.drawCircle(Offset(x, y), 3.2, Paint()..color = marker);
    }
  }

  @override
  bool shouldRepaint(covariant _PulsePainter old) => true;
}

// ------------------------------------------------------------------ Lineups

class LineupsTab extends StatelessWidget {
  final MatchItem match;
  final MatchDetail detail;
  const LineupsTab({super.key, required this.match, required this.detail});

  @override
  Widget build(BuildContext context) {
    if (!detail.hasLineups) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _emptyNote(
              'Lineups are not available yet.\nThey usually appear about an hour before kickoff.'),
        ],
      );
    }
    final home = detail.homeLineup;
    final away = detail.awayLineup;
    return LayoutBuilder(
      builder: (context, box) => ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(_title(match.home.name, home),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _homeColor)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(_title(match.away.name, away),
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _awayColor)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _Pitch(
          events: detail.events,
          height: _pitchHeight(box),
          onHome: (pl) => _open(context, pl, match.home),
          onAway: (pl) => _open(context, pl, match.away),
          home: home == null ? const [] : layoutLineup(home, top: true),
          away: away == null ? const [] : layoutLineup(away, top: false),
        ),
        const SizedBox(height: 16),
        if ((home?.subs.isNotEmpty ?? false) || (away?.subs.isNotEmpty ?? false))
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  child: _subs(context, home, _homeColor, match.home)),
              const SizedBox(width: 12),
              Expanded(
                  child: _subs(context, away, _awayColor, match.away)),
            ],
          ),
      ],
      ),
    );
  }

  /// The whole pitch fits on screen without scrolling: it takes the space
  /// left under the formation line, never taller than its natural shape and
  /// never so small that the players overlap. Substitutes sit below it.
  double _pitchHeight(BoxConstraints box) {
    final natural = (box.maxWidth - 32) / 0.62;
    if (!box.hasBoundedHeight) return natural;
    // 16 top padding, ~18 formation line, 8 gap, 12 breathing room.
    final fit = box.maxHeight - 16 - 18 - 8 - 12;
    if (fit >= natural) return natural;
    return fit < 340 ? 340 : fit;
  }

  String _title(String name, Lineup? l) {
    final f = l?.formation ?? '';
    return f.isEmpty ? name : '$name · $f';
  }

  void _open(BuildContext context, LineupPlayer p, Team team) {
    if (p.id.isEmpty) return;
    openPlayer(context,
        code: match.leagueCode,
        id: p.id,
        name: p.name,
        team: team.name,
        logo: team.logo,
        jersey: p.jersey,
        position: p.pos);
  }

  Widget _subs(BuildContext context, Lineup? l, Color color, Team team) {
    final subs = l?.subs ?? const <LineupPlayer>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Substitutes',
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        const SizedBox(height: 6),
        for (final p in subs)
          InkWell(
            onTap: () => _open(context, p, team),
            child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child: Text(p.jersey,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: C.muted)),
                ),
                Expanded(
                  child: Text(p.name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: C.ink)),
                ),
              ],
            ),
          ),
          ),
      ],
    );
  }
}

class _Pitch extends StatelessWidget {
  final List<MatchEvent> events;
  final double height;
  final List<PitchSpot> home;
  final List<PitchSpot> away;
  final void Function(LineupPlayer) onHome;
  final void Function(LineupPlayer) onAway;
  const _Pitch(
      {required this.events,
      required this.height,
      required this.home,
      required this.away,
      required this.onHome,
      required this.onAway});

  bool _has(LineupPlayer p, EventKind k) =>
      events.any((e) => e.kind == k && !e.ownGoal && e.player == p.name);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            final h = box.maxHeight;
            // A spot is about 40 tall: 26 circle, 2 gap, 12 name.
            Widget spot(PitchSpot s, Color fill, void Function() onTap) {
              var top = s.y / 100 * h - 13;
              if (top > h - 42) top = h - 42;
              if (top < 2) top = 2;
              return Positioned(
                left: s.x / 100 * w - 32,
                top: top,
                width: 64,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(clipBehavior: Clip.none, children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration:
                            BoxDecoration(color: fill, shape: BoxShape.circle),
                        child: Text(s.player.jersey,
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: C.onPrimary)),
                      ),
                      if (_has(s.player, EventKind.goal))
                        const Positioned(
                          right: -8,
                          top: -4,
                          child: CircleAvatar(
                            radius: 7,
                            backgroundColor: Colors.white,
                            child: Icon(Icons.sports_soccer,
                                size: 13, color: Colors.black),
                          ),
                        ),
                      if (_has(s.player, EventKind.red) ||
                          _has(s.player, EventKind.yellow))
                        Positioned(
                          left: -6,
                          top: -3,
                          child: Container(
                            width: 8,
                            height: 11,
                            color: _has(s.player, EventKind.red)
                                ? const Color(0xFFE11D48)
                                : const Color(0xFFFACC15),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 2),
                    Text(s.player.shortName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 10,
                            height: 1.2,
                            fontWeight: FontWeight.w500,
                            color: Colors.white)),
                  ],
                ),
                ),
              );
            }

            return Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: _PitchPainter())),
                for (final s in home)
                  spot(s, _homeColor, () => onHome(s.player)),
                for (final s in away)
                  spot(s, _awayColor, () => onAway(s.player)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF163A27));
    final p = Paint()
      ..color = const Color(0xFF3C7554)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRect(Offset.zero & size, p);
    canvas.drawLine(
        Offset(0, size.height / 2), Offset(size.width, size.height / 2), p);
    canvas.drawCircle(
        Offset(size.width / 2, size.height / 2), size.height * 0.07, p);
    final bw = size.width * 0.5;
    final bh = size.height * 0.12;
    canvas.drawRect(Rect.fromLTWH((size.width - bw) / 2, 0, bw, bh), p);
    canvas.drawRect(
        Rect.fromLTWH((size.width - bw) / 2, size.height - bh, bw, bh), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

// -------------------------------------------------------------------- Table

class TableTab extends StatelessWidget {
  final MatchItem match;

  /// null while still loading.
  final List<StandingRow>? rows;
  final String? error;
  final VoidCallback onRetry;
  const TableTab(
      {super.key,
      required this.match,
      required this.rows,
      required this.error,
      required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final data = rows;
    if (data == null) {
      if (error != null) return ErrorView(error!, onRetry: onRetry);
      return const TableSkeleton();
    }
    if (data.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _emptyNote(
              'The table is not available for this competition yet.\nPull down to refresh.')
        ],
      );
    }
    var list = data;
    // Cup groups: keep only the group(s) of these two teams.
    if (list.any((r) => r.group != null)) {
      final groups = list
          .where((r) => r.team.id == match.home.id || r.team.id == match.away.id)
          .map((r) => r.group)
          .toSet();
      if (groups.isNotEmpty) {
        list = list.where((r) => groups.contains(r.group)).toList();
      }
    }
    return _table(context, list);
  }

  Color _zone(StandingRow r) {
    final n = (r.note ?? '').toLowerCase();
    if (n.isEmpty) return Colors.transparent;
    if (n.contains('relegat')) return C.danger;
    return C.primary;
  }

  Widget _table(BuildContext context, List<StandingRow> rows) {
    final notes = <String, Color>{};
    for (final r in rows) {
      final n = r.note;
      if (n != null && n.isNotEmpty) notes.putIfAbsent(n, () => _zone(r));
    }
    String? lastGroup;
    final children = <Widget>[];
    for (final r in rows) {
      if (r.group != null && r.group != lastGroup) {
        lastGroup = r.group;
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Text(r.group!,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
        ));
      }
      children.add(_row(context, r));
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          decoration: BoxDecoration(
            color: C.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.border),
          ),
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(children: [_headRow(), ...children]),
        ),
        const SizedBox(height: 12),
        for (final e in notes.entries)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Row(
              children: [
                Container(width: 4, height: 14, color: e.value),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(e.key,
                      style: TextStyle(fontSize: 12, color: C.muted)),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _headRow() {
    TextStyle s = TextStyle(
        fontSize: 12, fontWeight: FontWeight.w600, color: C.muted);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 12, 8),
      child: Row(
        children: [
          SizedBox(width: 36, child: Center(child: Text('#', style: s))),
          Expanded(child: Text('Team', style: s)),
          SizedBox(width: 30, child: Text('P', textAlign: TextAlign.right, style: s)),
          SizedBox(width: 38, child: Text('GD', textAlign: TextAlign.right, style: s)),
          SizedBox(width: 38, child: Text('Pts', textAlign: TextAlign.right, style: s)),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, StandingRow r) {
    final isHome = r.team.id == match.home.id;
    final isAway = r.team.id == match.away.id;
    final hi = isHome || isAway;
    final tint = isHome ? _homeColor : _awayColor;
    final gd = r.goalDiff > 0 ? '+${r.goalDiff}' : '${r.goalDiff}';
    // Tap a team to open its page (form and recent results), same as the
    // Tables screen.
    return Material(
      color: hi ? tint.withValues(alpha: 0.14) : Colors.transparent,
      child: InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        openTeam(context, r.team, match.leagueCode);
      },
      child: Container(
      constraints: const BoxConstraints(minHeight: 46),
      child: Row(
        children: [
          Container(width: 4, height: 46, color: _zone(r)),
          SizedBox(
            width: 32,
            child: Center(
              child: Text('${r.rank}',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: C.muted)),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                TeamLogo(r.team.logo, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(r.team.name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: hi ? FontWeight.w700 : FontWeight.w500,
                          color: C.ink)),
                ),
              ],
            ),
          ),
          SizedBox(
              width: 30,
              child: Text('${r.played}',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 14, color: C.muted))),
          SizedBox(
              width: 38,
              child: Text(gd,
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 14, color: C.muted))),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SizedBox(
              width: 38,
              child: Text('${r.points}',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: C.ink)),
            ),
          ),
        ],
      ),
      ),
      ),
    );
  }
}

// -------------------------------------------------------------------- Stats

class StatsTab extends StatelessWidget {
  final MatchItem match;
  final MatchDetail detail;
  const StatsTab({super.key, required this.match, required this.detail});

  static const _rows = [
    ['totalShots', 'Shots'],
    ['shotsOnTarget', 'Shots on target'],
    ['wonCorners', 'Corners'],
    ['foulsCommitted', 'Fouls'],
    ['yellowCards', 'Yellow cards'],
    ['redCards', 'Red cards'],
    ['offsides', 'Offsides'],
    ['saves', 'Saves'],
  ];

  double _num(String? v) =>
      double.tryParse((v ?? '').replaceAll('%', '').trim()) ?? 0;

  @override
  Widget build(BuildContext context) {
    if (!detail.hasStats) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [_emptyNote('Stats will appear once the match has started.')],
      );
    }
    final hs = detail.homeStats;
    final aw = detail.awayStats;

    final children = <Widget>[];

    final ph = _num(hs['possessionPct']);
    final pa = _num(aw['possessionPct']);
    if (ph + pa > 0) {
      final hp = (ph / (ph + pa) * 100).round();
      children.add(_card(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                CountUp(
                    value: hp,
                    suffix: '%',
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: _homeColor)),
                Text('Possession',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: C.muted)),
                CountUp(
                    value: 100 - hp,
                    suffix: '%',
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: _awayColor)),
              ],
            ),
            const SizedBox(height: 10),
            _bar(context, hp, 10),
          ],
        ),
      ));
      children.add(const SizedBox(height: 16));
    }

    final rows = <Widget>[];
    for (final r in _rows) {
      final h = hs[r[0]];
      final a = aw[r[0]];
      if (h == null && a == null) continue;
      final hv = _num(h);
      final av = _num(a);
      final total = hv + av;
      final hp = total == 0 ? 50 : (hv / total * 100).round();
      rows.add(Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: rows.isEmpty
              ? null
              : Border(top: BorderSide(color: C.border)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _statNumber(
                        h,
                        TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _homeColor)),
                  ),
                ),
                Text(r[1], style: TextStyle(fontSize: 13, color: C.muted)),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _statNumber(
                        a,
                        TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _awayColor)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _bar(context, hp, 6),
          ],
        ),
      ));
    }
    if (rows.isNotEmpty) {
      children.add(_card(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(children: rows),
      ));
    }
    if (children.isEmpty) {
      children.add(_emptyNote('Stats will appear once the match has started.'));
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: children,
    );
  }

  /// A whole number counts up from 0. Anything else (like "55.5") is shown
  /// as it is.
  Widget _statNumber(String? v, TextStyle style) {
    final text = v ?? '0';
    final n = int.tryParse(text.trim());
    return n == null ? Text(text, style: style) : CountUp(value: n, style: style);
  }

  /// Two-colour bar, [homePct] percent for the home side. When it first
  /// shows, it grows out from the middle while the two colours settle into
  /// their real share. Later changes glide to the new share.
  Widget _bar(BuildContext context, int homePct, double height) {
    final int h = homePct < 0 ? 0 : (homePct > 100 ? 100 : homePct);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final time = reduce ? Duration.zero : const Duration(milliseconds: 700);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: time,
      curve: Curves.easeOutCubic,
      builder: (context, grow, _) => SizedBox(
        height: height,
        child: Align(
          alignment: Alignment.center,
          child: FractionallySizedBox(
            widthFactor: 0.04 + 0.96 * grow,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 50, end: h.toDouble()),
              duration: time,
              curve: Curves.easeOutCubic,
              builder: (context, v, _) {
                final int home = v.round().clamp(0, 100);
                return ClipRRect(
                  borderRadius: BorderRadius.circular(height / 2),
                  child: SizedBox(
                    height: height,
                    child: Row(
                      children: [
                        Expanded(
                            flex: home == 0 ? 1 : home,
                            child: Container(color: _homeColor)),
                        const SizedBox(width: 3),
                        Expanded(
                            flex: home == 100 ? 1 : 100 - home,
                            child: Container(color: _awayColor)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}


// --------------------------------------------------------------------- Form

const _formMonths = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// How each team has played in its last five matches.
class FormTab extends StatelessWidget {
  final MatchItem match;
  final MatchDetail detail;
  /// With recent form: 0 home team, 1 away team, 2 meetings.
  final int part;
  const FormTab(
      {super.key, required this.match, required this.detail, this.part = 0});

  @override
  Widget build(BuildContext context) {
    if (!detail.hasFormTab) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _emptyNote('Recent form is not available for this match yet.'),
        ],
      );
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        if (detail.hasForm && part == 0)
          _teamCard(match.home, detail.homeForm)
        else if (detail.hasForm && part == 1)
          _teamCard(match.away, detail.awayForm)
        else if (detail.hasMeetings)
          _meetingsCard(context),
      ],
    );
  }

  /// "Last meetings": who won how many, then each earlier game.
  Widget _meetingsCard(BuildContext context) {
    final hw = detail.homeWins;
    final dr = detail.draws;
    final aw = detail.awayWins;
    final total = hw + dr + aw;
    Widget bar() {
      if (total == 0) return const SizedBox.shrink();
      Widget seg(int n, Color c) => n == 0
          ? const SizedBox.shrink()
          : Expanded(
              flex: n,
              child: Container(height: 8, color: c),
            );
      return Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Row(
            children: [
              seg(hw, _homeColor),
              seg(dr, C.switchOff),
              seg(aw, _awayColor),
            ],
          ),
        ),
      );
    }

    Widget tally(String big, String small, CrossAxisAlignment a) => Column(
          crossAxisAlignment: a,
          children: [
            Text(big,
                style: TextStyle(
                    fontSize: 24, fontWeight: FontWeight.w800, color: C.ink)),
            Text(small,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: C.muted)),
          ],
        );

    return _flat(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Last meetings',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, color: C.ink)),
          const SizedBox(height: 12),
          if (total > 0) ...[
            Row(
              children: [
                Expanded(
                    child: tally('$hw', '${match.home.name} wins',
                        CrossAxisAlignment.start)),
                tally('$dr', 'Draws', CrossAxisAlignment.center),
                Expanded(
                    child: tally('$aw', '${match.away.name} wins',
                        CrossAxisAlignment.end)),
              ],
            ),
            bar(),
            const SizedBox(height: 6),
          ],
          for (final m in detail.meetings) _meetingRow(context, m),
        ],
      ),
    );
  }

  void _openMeeting(BuildContext context, PastMeeting m) {
    final played = MatchItem(
      id: m.id,
      home: Team(m.homeId, m.homeName, m.homeLogo),
      away: Team(m.awayId, m.awayName, m.awayLogo),
      homeScore: m.homeScore?.toString(),
      awayScore: m.awayScore?.toString(),
      state: 'post',
      detail: 'FT',
      clock: '',
      kickoff: m.date ?? DateTime.now(),
      leagueCode: match.leagueCode,
    );
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => MatchScreen(played)));
  }

  Widget _meetingRow(BuildContext context, PastMeeting m) {
    final d = m.date;
    final when = d == null
        ? ''
        : '${d.day} ${_formMonths[d.month - 1]}\n${d.year}';
    final open = m.id.isNotEmpty;
    return InkWell(
      onTap: open ? () => _openMeeting(context, m) : null,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: C.border)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 50,
              child: Text(when,
                  style: TextStyle(fontSize: 12, color: C.muted, height: 1.3)),
            ),
            Expanded(
              child: Text(m.homeName,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: C.ink)),
            ),
            // The same spot in every row, so the scores line up.
            SizedBox(
              width: 72,
              child: Center(child: ScoreNumbers(m.scoreText, size: 15)),
            ),
            Expanded(
              child: Text(m.awayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: C.ink)),
            ),
            SizedBox(
              width: 20,
              child: open
                  ? Icon(Icons.chevron_right, size: 18, color: C.muted)
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Color _color(String r) {
    switch (r) {
      case 'W':
        return C.primary;
      case 'L':
        return C.danger;
      default:
        return C.muted;
    }
  }

  Widget _badge(String r, {double size = 26}) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _color(r),
        borderRadius: BorderRadius.circular(size / 3.2),
      ),
      child: Text(r,
          style: TextStyle(
            fontSize: size * 0.5,
            fontWeight: FontWeight.w700,
            color: r == 'W' ? C.onPrimary : Colors.white,
          )),
    );
  }

  Widget _teamCard(Team team, List<FormGame> games) {
    final wins = games.where((g) => g.result == 'W').length;
    final draws = games.where((g) => g.result == 'D').length;
    final losses = games.where((g) => g.result == 'L').length;
    return _flat(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TeamLogo(team.logo, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Text(team.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: C.ink)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (games.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('No recent matches',
                  style: TextStyle(fontSize: 14, color: C.muted)),
            )
          else ...[
            Row(
              children: [
                // Oldest on the left, newest on the right.
                for (final g in games.reversed) ...[
                  _badge(g.result),
                  const SizedBox(width: 6),
                ],
                const Spacer(),
                Text('${wins}W  ${draws}D  ${losses}L',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: C.muted)),
              ],
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < games.length; i++) _gameRow(games[i], i == 0),
          ],
        ],
      ),
    );
  }

  Widget _gameRow(FormGame g, bool first) {
    final d = g.date;
    final when = d == null ? '' : '${d.day} ${_formMonths[d.month - 1]}';
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: C.border)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SizedBox(
            width: 50,
            child: Text(when,
                style: TextStyle(fontSize: 12, color: C.muted)),
          ),
          TeamLogo(g.logo, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${g.away ? 'at ' : ''}${g.opponent}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: C.ink)),
                if (g.competition.isNotEmpty)
                  Text(g.competition,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: C.muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // One colour: the feed does not say which number is the home side.
          ScoreNumbers(g.score, size: 14, color: C.ink),
          const SizedBox(width: 10),
          _badge(g.result, size: 22),
        ],
      ),
    );
  }
}
