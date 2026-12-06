import 'dart:async';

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

/// Test build: the home-screen widget plugin is switched off, so this does nothing.
Future<void> syncHomeWidget(
    {Duration minGap = const Duration(minutes: 2)}) async {}
