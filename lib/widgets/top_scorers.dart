import 'package:flutter/material.dart';

import '../api.dart';
import '../config.dart';
import '../screens/player_screen.dart';
import '../services.dart';
import '../theme.dart';
import 'goal_score.dart';
import 'haptic_refresh.dart';
import 'match_tile.dart';
import 'skeleton.dart';

/// The goal scorers list of one competition (Tables > Top scorers).
/// Give it a key per competition, so it reloads when the person switches.
class TopScorers extends StatefulWidget {
  final String code;
  const TopScorers(this.code, {super.key});

  @override
  State<TopScorers> createState() => _TopScorersState();
}

class _TopScorersState extends State<TopScorers> {
  List<Scorer>? _rows;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool force = false}) async {
    if (_failed) setState(() => _failed = false);
    try {
      final rows = await api.topScorers(widget.code, force: force);
      if (mounted) setState(() => _rows = rows);
    } catch (_) {
      if (mounted && _rows == null) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    if (rows == null) {
      if (_failed) return ErrorView(busyMessage, onRetry: _load);
      return const TableSkeleton();
    }
    if (rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text('Top scorers are not available for this competition.',
              textAlign: TextAlign.center,
              style: TextStyle(color: C.muted, fontWeight: FontWeight.w600)),
        ),
      );
    }
    return HapticRefresh(
      onRefresh: () => _load(force: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        itemCount: rows.length,
        separatorBuilder: (_, __) => Divider(height: 1, color: C.border),
        itemBuilder: (_, i) {
          final r = rows[i];
          // Players with the same goals share the same place.
          var place = i;
          while (place > 0 && rows[place - 1].goals == r.goals) {
            place--;
          }
          return InkWell(
            onTap: r.id.isEmpty
                ? null
                : () => openPlayer(context,
                    code: widget.code,
                    id: r.id,
                    name: r.name,
                    team: r.team,
                    logo: r.logo,
                    goals: r.goals),
            child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 32,
                  child: Text('${place + 1}',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: C.muted)),
                ),
                TeamLogo(r.logo, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.name,
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: C.ink)),
                      if (r.team.isNotEmpty)
                        Text(r.team,
                            style: TextStyle(fontSize: 13, color: C.muted)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text('${r.goals}',
                    style: TextStyle(
                        fontFamily: scoreFont,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: C.primary)),
              ],
            ),
          ),
          );
        },
      ),
    );
  }
}
