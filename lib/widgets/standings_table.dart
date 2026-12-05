import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import 'match_tile.dart';

/// A league table card. Rows of [highlight] team ids get a gold tint, and a
/// long press on a row calls [onLongPress] (used to follow a team).
class StandingsTable extends StatelessWidget {
  final List<StandingRow> rows;
  final Set<String> highlight;
  final void Function(StandingRow row)? onLongPress;

  const StandingsTable({
    super.key,
    required this.rows,
    this.highlight = const {},
    this.onLongPress,
  });

  Color _zone(StandingRow r) {
    final n = (r.note ?? '').toLowerCase();
    if (n.isEmpty) return Colors.transparent;
    if (n.contains('relegat')) return C.danger;
    return C.primary;
  }

  @override
  Widget build(BuildContext context) {
    final notes = <String, Color>{};
    for (final r in rows) {
      final n = r.note;
      if (n != null && n.isNotEmpty) notes.putIfAbsent(n, () => _zone(r));
    }

    final body = <Widget>[];
    String? lastGroup;
    for (final r in rows) {
      if (r.group != null && r.group != lastGroup) {
        lastGroup = r.group;
        body.add(Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Text(r.group!,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: C.muted)),
        ));
      }
      body.add(_row(r));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: C.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.border),
          ),
          clipBehavior: Clip.antiAlias,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(children: [_head(), ...body]),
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

  Widget _head() {
    final s =
        TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: C.muted);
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

  Widget _row(StandingRow r) {
    final hi = highlight.contains(r.team.id);
    final gd = r.goalDiff > 0 ? '+${r.goalDiff}' : '${r.goalDiff}';
    return InkWell(
      onLongPress: onLongPress == null ? null : () => onLongPress!(r),
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        color: hi ? C.gold.withValues(alpha: 0.16) : Colors.transparent,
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
    );
  }
}
