import 'package:flutter/foundation.dart';

import 'models.dart';

/// A goal by a followed team, shown briefly as a banner.
class GoalEvent {
  final MatchItem match;

  /// The followed team that scored.
  final Team scorer;
  const GoalEvent(this.match, this.scorer);
}

int _n(String? s) => int.tryParse(s ?? '') ?? 0;

/// Compares each refresh of today's matches with the one before and reports
/// goals by followed teams. The first time a match is seen it only records the
/// score (no banner), and after a long gap everything starts fresh, so old
/// goals are never announced.
class GoalWatch extends ChangeNotifier {
  final Map<String, List<int>> _last = {};
  final List<GoalEvent> _queue = [];
  DateTime? _lastSeen;

  /// How long the app may go without looking before scores count as new.
  static const Duration staleAfter = Duration(minutes: 3);

  /// The goal on screen now, if any.
  GoalEvent? current;

  /// Returns the goals found (also queued for the banner).
  List<GoalEvent> observe(List<MatchItem> matches, Set<String> followed,
      {DateTime? now}) {
    final t = now ?? DateTime.now();
    if (_lastSeen == null || t.difference(_lastSeen!) > staleAfter) {
      _last.clear();
    }
    _lastSeen = t;

    final found = <GoalEvent>[];
    for (final m in matches) {
      final h = _n(m.homeScore);
      final a = _n(m.awayScore);
      final prev = _last[m.id];
      _last[m.id] = [h, a];
      if (prev == null || !m.isLive) continue;
      if (h > prev[0] && followed.contains(m.home.id)) {
        found.add(GoalEvent(m, m.home));
      }
      if (a > prev[1] && followed.contains(m.away.id)) {
        found.add(GoalEvent(m, m.away));
      }
    }
    if (found.isNotEmpty) {
      _queue.addAll(found);
      _showNext();
    }
    return found;
  }

  void _showNext() {
    if (current != null || _queue.isEmpty) return;
    current = _queue.removeAt(0);
    notifyListeners();
  }

  /// Called when the banner has gone; shows the next waiting goal, if any.
  void dismiss() {
    current = null;
    notifyListeners();
    _showNext();
  }
}
