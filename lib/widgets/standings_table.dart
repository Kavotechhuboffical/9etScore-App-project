import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../theme.dart';
import 'match_tile.dart';

const _digits = [FontFeature.tabularFigures()];

/// A premium league table. Columns: # Team P W D L (F/A on wider screens) GD Pts.
/// Rows of [highlight] team ids get a gold tint, a tap calls [onTap] (opens the
/// team page) and a long press calls [onLongPress] (follows the team).
class StandingsTable extends StatelessWidget {
  final List<StandingRow> rows;
  final Set<String> highlight;
  final void Function(StandingRow row)? onTap;
  final void Function(StandingRow row)? onLongPress;

  /// The colour key under the card. The competition page shows it in its info
  /// sheet instead, so it passes false.
  final bool showLegend;

  const StandingsTable({
    super.key,
    required this.rows,
    this.highlight = const {},
    this.onTap,
    this.onLongPress,
    this.showLegend = true,
  });

  /// Zone colours by note text (for the info sheet).
  static Map<String, Color> zoneColors(List<StandingRow> rows) {
    final out = <String, Color>{};
    for (final r in rows) {
      final n = r.note;
      if (n != null && n.isNotEmpty) out.putIfAbsent(n, () => _zoneOf(r));
    }
    return out;
  }

  Color _zone(StandingRow r) => _zoneOf(r);

  static Color _zoneOf(StandingRow r) {
    final n = (r.note ?? '').toLowerCase();
    if (n.isEmpty) return Colors.transparent;
    if (n.contains('relegat')) return C.danger;
    if (n.contains('champions league') && !n.contains('qualif')) return C.primary;
    if (n.contains('europa') || n.contains('conference')) return C.gold;
    return C.primary;
  }

  @override
  Widget build(BuildContext context) {
    final notes = <String, Color>{};
    for (final r in rows) {
      final n = r.note;
      if (n != null && n.isNotEmpty) notes.putIfAbsent(n, () => _zone(r));
    }
    final hasGoals = rows.any((r) => r.goalsFor > 0 || r.goalsAgainst > 0);

    return LayoutBuilder(builder: (context, box) {
      // Goals column only when there is room, so names stay readable.
      final showGoals = hasGoals && box.maxWidth >= 380;
      final body = <Widget>[];
      String? lastGroup;
      for (var i = 0; i < rows.length; i++) {
        final r = rows[i];
        if (r.group != null && r.group != lastGroup) {
          lastGroup = r.group;
          body.add(Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(r.group!,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: C.primary)),
          ));
        }
        final last = i == rows.length - 1 ||
            (rows[i + 1].group != null && rows[i + 1].group != r.group);
        body.add(_row(r, showGoals, last));
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: C.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: C.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [_head(showGoals), ...body]),
          ),
          if (showLegend && notes.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                for (final e in notes.entries)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                            color: e.value, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Text(e.key,
                          style: TextStyle(fontSize: 12, color: C.muted)),
                    ],
                  ),
              ],
            ),
          ],
        ],
      );
    });
  }

  TextStyle get _label => TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.3,
      color: C.muted,
      fontFeatures: _digits);

  Widget _head(bool goals) {
    Widget c(String t, double w) =>
        SizedBox(width: w, child: Text(t, textAlign: TextAlign.center, style: _label));
    return Container(
      color: C.primarySoft.withValues(alpha: 0.55),
      padding: const EdgeInsets.fromLTRB(0, 10, 12, 10),
      child: Row(
        children: [
          const SizedBox(width: 4),
          c('#', 30),
          const SizedBox(width: 8),
          Expanded(child: Text('Team', style: _label)),
          c('P', 24),
          c('W', 24),
          c('D', 24),
          c('L', 24),
          if (goals) c('F/A', 48),
          c('GD', 34),
          c('Pts', 36),
        ],
      ),
    );
  }

  Widget _row(StandingRow r, bool goals, bool last) {
    final hi = highlight.contains(r.team.id);
    final gd = r.goalDiff > 0 ? '+${r.goalDiff}' : '${r.goalDiff}';
    final gdColor = r.goalDiff > 0
        ? C.primary
        : (r.goalDiff < 0 ? C.danger : C.muted);
    TextStyle num(Color color, {FontWeight w = FontWeight.w500}) => TextStyle(
        fontSize: 13.5, fontWeight: w, color: color, fontFeatures: _digits);
    Widget c(String t, double width, TextStyle s) =>
        SizedBox(width: width, child: Text(t, textAlign: TextAlign.center, style: s));

    final zone = _zone(r);
    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!(r);
            },
      onLongPress: onLongPress == null
          ? null
          : () {
              HapticFeedback.mediumImpact();
              onLongPress!(r);
            },
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: hi ? C.gold.withValues(alpha: 0.16) : Colors.transparent,
          border: Border(
            bottom: last
                ? BorderSide.none
                : BorderSide(color: C.border.withValues(alpha: 0.7)),
          ),
        ),
        padding: const EdgeInsets.only(right: 12),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 28,
              decoration: BoxDecoration(
                color: zone,
                borderRadius:
                    const BorderRadius.horizontal(right: Radius.circular(4)),
              ),
            ),
            c('${r.rank}', 30, num(C.muted, w: FontWeight.w700)),
            const SizedBox(width: 8),
            Expanded(
              child: Row(
                children: [
                  TeamLogo(r.team.logo, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(r.team.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: hi ? FontWeight.w800 : FontWeight.w600,
                            color: C.ink)),
                  ),
                ],
              ),
            ),
            c('${r.played}', 24, num(C.muted)),
            c('${r.won}', 24, num(C.muted)),
            c('${r.drawn}', 24, num(C.muted)),
            c('${r.lost}', 24, num(C.muted)),
            if (goals) c('${r.goalsFor}/${r.goalsAgainst}', 48, num(C.muted)),
            c(gd, 34, num(gdColor)),
            c('${r.points}', 36, num(C.ink, w: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}
