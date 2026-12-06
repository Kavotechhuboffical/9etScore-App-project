import 'dart:async';

import 'package:home_widget/home_widget.dart';

import 'models.dart';
import 'services.dart';

/// What the home-screen widget shows: a title and up to three lines.
class WidgetLines {
  final String title;
  final List<String> lines;
  const WidgetLines(this.title, this.lines);
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _hm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String _line(MatchItem m, DateTime now) {
  if (m.isLive) {
    return '${m.isHalfTime ? 'HT' : m.statusLabel}  '
        '${m.home.name} ${m.homeScore ?? 0}-${m.awayScore ?? 0} ${m.away.name}';
  }
  if (m.isFinished) {
    return 'FT  ${m.home.name} ${m.homeScore ?? 0}-${m.awayScore ?? 0} '
        '${m.away.name}';
  }
  final today = DateTime(now.year, now.month, now.day);
  final k = m.kickoff;
  final diff = DateTime(k.year, k.month, k.day).difference(today).inDays;
  final when = diff == 0
      ? _hm(k)
      : diff == 1
          ? 'Tom ${_hm(k)}'
          : '${_weekdays[k.weekday - 1]} ${_hm(k)}';
  return '$when  ${m.home.name} v ${m.away.name}';
}

/// Chooses what to show. With followed teams: their live matches first, then
/// their next matches, then results from today. Without any: live matches
/// everywhere, then the next kick-offs.
WidgetLines buildWidgetLines(
    List<MatchItem> matches, Set<String> followed, DateTime now) {
  final mine = followed.isEmpty
      ? <MatchItem>[]
      : matches
          .where((m) => followed.contains(m.home.id) || followed.contains(m.away.id))
          .toList();
  final pool = mine.isNotEmpty ? mine : matches;
  final today = DateTime(now.year, now.month, now.day);

  final live = pool.where((m) => m.isLive).toList()
    ..sort((a, b) => a.kickoff.compareTo(b.kickoff));
  final next = pool.where((m) => m.notStarted).toList()
    ..sort((a, b) => a.kickoff.compareTo(b.kickoff));
  final done = pool
      .where((m) =>
          m.isFinished &&
          DateTime(m.kickoff.year, m.kickoff.month, m.kickoff.day) == today)
      .toList()
    ..sort((a, b) => b.kickoff.compareTo(a.kickoff));

  final chosen = [...live, ...next, ...done].take(3).toList();
  final title = mine.isNotEmpty
      ? 'My teams'
      : (live.isNotEmpty ? 'Live now' : 'Coming up');
  return WidgetLines(title, [for (final m in chosen) _line(m, now)]);
}

DateTime _lastSync = DateTime.fromMillisecondsSinceEpoch(0);
bool _running = false;

/// Refreshes the home-screen widget with the latest matches. Quiet by design:
/// it never throws and never shows anything in the app. Does nothing if it
/// ran in the last [minGap] (so screens can call it freely).
Future<void> syncHomeWidget(
    {Duration minGap = const Duration(minutes: 2)}) async {
  final now = DateTime.now();
  if (_running || now.difference(_lastSync) < minGap) return;
  _running = true;
  try {
    final today = DateTime(now.year, now.month, now.day);
    final all = <MatchItem>[];
    var ok = false;
    for (var i = 0; i < 3; i++) {
      try {
        all.addAll(await api.fixturesByDate(today.add(Duration(days: i))));
        ok = true;
      } catch (_) {}
    }
    if (!ok) return;
    final out =
        buildWidgetLines(all, favorites.teams.keys.toSet(), DateTime.now());
    await HomeWidget.saveWidgetData<String>('hw_title', out.title);
    for (var i = 0; i < 3; i++) {
      await HomeWidget.saveWidgetData<String>(
          'hw_line${i + 1}', i < out.lines.length ? out.lines[i] : '');
    }
    await HomeWidget.saveWidgetData<String>('hw_empty',
        out.lines.isEmpty ? 'No matches coming up. Open Fulltime.' : '');
    await HomeWidget.updateWidget(androidName: 'FulltimeWidgetProvider');
    _lastSync = DateTime.now();
  } catch (_) {
    // The widget is a bonus; the app must never complain about it.
  } finally {
    _running = false;
  }
}
