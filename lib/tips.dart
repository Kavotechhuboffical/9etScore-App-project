import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'disk_cache.dart';
import 'models.dart';
import 'services.dart';

/// Tips: the daily football tips made by the notify Worker. The app only
/// reads them (public address, no key). The Worker marks Won or Lost.

int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
String _str(Object? v) => v == null ? '' : '$v';
Map<String, dynamic> _map(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<dynamic> _list(Object? v) => v is List ? v : const <dynamic>[];

class TipTeam {
  final String id;
  final String name;
  final String? logo;
  const TipTeam(this.id, this.name, this.logo);

  factory TipTeam.fromJson(Object? v) {
    final m = _map(v);
    final logo = _str(m['logo']);
    return TipTeam(_str(m['id']), _str(m['name']), logo.isEmpty ? null : logo);
  }
}

class TipReason {
  final bool ok;
  final String title;
  final String text;
  const TipReason(this.ok, this.title, this.text);
}

class TipRecord {
  final int won;
  final int lost;
  const TipRecord(this.won, this.lost);
}

class TipItem {
  final String id;
  final DateTime kick;

  /// When the Worker saved (locked) the tip. Always before kick-off. Null when
  /// an older saved answer does not have it.
  final DateTime? locked;
  final String day;
  final String leagueName;
  final TipTeam home;
  final TipTeam away;
  final String market;

  /// 'safe' or 'bold'.
  final String tier;
  final String label;

  /// 'strong' or 'good'.
  final String strength;
  final int passed;
  final int total;

  /// 'pending', 'won', 'lost' or 'void'.
  final String status;
  final int? scoreHome;
  final int? scoreAway;

  /// Null for tips older than 2 days (the Worker drops the reasons).
  final List<TipReason>? reasons;
  final List<int>? goalsHome;
  final List<int>? goalsAway;

  const TipItem({
    required this.id,
    required this.kick,
    this.locked,
    required this.day,
    required this.leagueName,
    required this.home,
    required this.away,
    required this.market,
    required this.tier,
    required this.label,
    required this.strength,
    required this.passed,
    required this.total,
    required this.status,
    this.scoreHome,
    this.scoreAway,
    this.reasons,
    this.goalsHome,
    this.goalsAway,
  });

  bool get isStrong => strength == 'strong';
  bool get isRisky => strength == 'risky';

  /// The word shown beside a tip.
  String get strengthName => isRisky ? 'Risky' : (isStrong ? 'Strong' : 'Good');
  bool get hasScore => scoreHome != null && scoreAway != null;
  bool get isPending => status == 'pending';
  bool get isSettled => status == 'won' || status == 'lost';

  factory TipItem.fromJson(Map<String, dynamic> j) {
    final score = j['score'];
    int? sh;
    int? sa;
    if (score is Map) {
      sh = _int(score['h']);
      sa = _int(score['a']);
    }
    List<TipReason>? reasons;
    if (j['reasons'] is List) {
      reasons = [
        for (final r in _list(j['reasons']))
          TipReason(_map(r)['ok'] == true, _str(_map(r)['title']),
              _str(_map(r)['text'])),
      ];
    }
    List<int>? goals(Object? v) {
      if (v is! List) return null;
      return [for (final x in v) _int(x) ?? 0];
    }

    final g = j['goals'] is Map ? _map(j['goals']) : null;
    final kickMs = _int(j['kick']) ?? 0;
    final lockedMs = _int(j['locked']);
    return TipItem(
      id: _str(j['id']),
      kick: DateTime.fromMillisecondsSinceEpoch(kickMs),
      locked: lockedMs == null || lockedMs <= 0
          ? null
          : DateTime.fromMillisecondsSinceEpoch(lockedMs),
      day: _str(j['day']),
      leagueName: _str(j['leagueName']),
      home: TipTeam.fromJson(j['home']),
      away: TipTeam.fromJson(j['away']),
      market: _str(j['market']),
      tier: const ['bold', 'big'].contains(_str(j['tier'])) ? _str(j['tier']) : 'safe',
      label: _str(j['label']),
      strength: _str(j['strength']),
      passed: _int(j['passed']) ?? 0,
      total: _int(j['total']) ?? 0,
      status: _str(j['status']).isEmpty ? 'pending' : _str(j['status']),
      scoreHome: sh,
      scoreAway: sa,
      reasons: reasons,
      goalsHome: g == null ? null : goals(g['home']),
      goalsAway: g == null ? null : goals(g['away']),
    );
  }
}

class TipsData {
  /// The Worker's tips day (yyyy-mm-dd) and whether today's tips are made yet.
  final String today;
  final bool published;

  /// A server switch to hide Tips altogether (step 4). Missing means on.
  final bool enabled;
  final TipRecord safe;
  final TipRecord bold;
  final TipRecord big;
  final List<TipItem> tips;

  const TipsData({
    required this.today,
    required this.published,
    required this.enabled,
    required this.safe,
    required this.bold,
    this.big = const TipRecord(0, 0),
    required this.tips,
  });

  factory TipsData.fromJson(Map<String, dynamic> j) {
    final today = _map(j['today']);
    final rec = _map(j['record']);
    TipRecord record(String k) {
      final m = _map(rec[k]);
      return TipRecord(_int(m['won']) ?? 0, _int(m['lost']) ?? 0);
    }

    final tips = <TipItem>[];
    for (final t in [..._list(j['tips']), ..._list(j['big'])]) {
      if (t is Map) {
        try {
          tips.add(TipItem.fromJson(Map<String, dynamic>.from(t)));
        } catch (_) {
          // One odd tip never spoils the list.
        }
      }
    }
    return TipsData(
      today: _str(today['day']),
      published: today['published'] == true,
      enabled: j['enabled'] != false,
      safe: record('safe'),
      bold: record('bold'),
      big: record('big'),
      tips: tips,
    );
  }
}

/// Loads /tips. Shows the last saved answer at once, then refreshes.
class TipsStore extends ChangeNotifier {
  TipsData? data;
  bool loading = false;
  bool failed = false;

  final DiskCache _disk = DiskCache();
  static const _url = '$notifyBase/tips';

  /// Hide the Tips tab when the server says so. True until we know.
  bool get enabled => data?.enabled ?? true;

  Future<void> load() async {
    if (loading) return;
    loading = true;
    failed = false;
    if (data == null) {
      try {
        final saved = await _disk.read(_url);
        if (saved != null) {
          final j = jsonDecode(saved);
          if (j is Map<String, dynamic> && data == null) {
            data = TipsData.fromJson(j);
            notifyListeners();
          }
        }
      } catch (_) {}
    }
    try {
      final res = await http
          .get(Uri.parse(_url))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode == 200) {
        final j = jsonDecode(utf8.decode(res.bodyBytes));
        if (j is Map<String, dynamic>) {
          data = TipsData.fromJson(j);
          unawaited(_disk.write(_url, res.body));
        } else {
          failed = true;
        }
      } else {
        failed = true;
      }
    } catch (_) {
      failed = true;
    }
    loading = false;
    notifyListeners();
  }
}

final TipsStore tipsStore = TipsStore();

/// Set to 'tips' to switch the bottom bar to the Tips tab (a tapped push).
final ValueNotifier<String?> tipsTabRequest = ValueNotifier<String?>(null);

/// Set to a tip id to open that tip's analysis (a tapped push).
final ValueNotifier<String?> tipOpenRequest = ValueNotifier<String?>(null);

// ------------------------------------------------------------ live tracking

/// How a pending tip is doing while its match is on.
enum TipLiveKind { onTrack, danger, lost, fullTime }

/// A live look at one tip: the score, the minute and how the tip is doing.
class TipLive {
  final TipLiveKind kind;

  /// Live score, for example "1 - 0".
  final int home;
  final int away;

  /// "67'", "HT" or "FT".
  final String minute;

  /// A short plain line, for example "1 goal so far".
  final String note;
  const TipLive(this.kind, this.home, this.away, this.minute, this.note);

  /// The words in the pill.
  String get pill => switch (kind) {
        TipLiveKind.onTrack => 'On track',
        TipLiveKind.danger => 'In danger',
        TipLiveKind.lost => 'Already lost',
        TipLiveKind.fullTime => 'Full time',
      };
}

int _goalsOf(String? s) => int.tryParse(s ?? '') ?? 0;

/// The match minute from ESPN's clock: "67'" is 67, "45'+2'" is 47, HT is 45.
int liveMinute(MatchItem m) {
  if (m.isHalfTime) return 45;
  var total = 0;
  for (final x in RegExp(r'\d+').allMatches(m.clock)) {
    total += int.parse(x.group(0)!);
  }
  return total;
}

String _goalWord(int n) => '$n ${n == 1 ? 'goal' : 'goals'}';

/// How the tip [market] is doing in [m]. Null while the match has not started.
/// "In danger" means there is not enough time left at about one goal every 20
/// minutes. It is a guide, not a promise. The Worker marks the real result.
TipLive? liveTipFor(String market, MatchItem m) {
  if (!m.isLive && !m.isFinished) return null;
  final h = _goalsOf(m.homeScore);
  final a = _goalsOf(m.awayScore);
  final total = h + a;
  final minute = m.statusLabel;
  if (m.isFinished) {
    return TipLive(TipLiveKind.fullTime, h, a, 'FT', 'Result coming soon');
  }
  // A match with no tip: only the score and the minute, no status.
  if (market == 'none') return TipLive(TipLiveKind.onTrack, h, a, minute, '');
  // Big Teams markets follow the same rules as the matching Safe ones.
  market = switch (market) {
    'b_win_h' => 'home_win',
    'b_win_a' => 'away_win',
    'b_dc_h' => 'dc_home',
    'b_dc_a' => 'dc_away',
    'b_either' => 'dc_12',
    _ => market,
  };
  final left = math.max(0, 90 - liveMinute(m));
  TipLive make(TipLiveKind k, String note) => TipLive(k, h, a, minute, note);

  // Over markets: enough goals before the end.
  TipLive over(int line) {
    if (total >= line) {
      return make(TipLiveKind.onTrack, 'Goal line reached');
    }
    final need = line - total;
    final note = need == 1 ? 'Needs 1 more goal' : 'Needs $need more goals';
    return make(left < need * 20 ? TipLiveKind.danger : TipLiveKind.onTrack,
        '${_goalWord(total)} so far. $note');
  }

  // Minute tips: the score alone cannot show WHEN a goal came, so say
  // nothing (null) whenever we cannot be sure.
  final now = liveMinute(m);
  final firstHalf = m.isHalfTime || now <= 45;
  switch (market) {
    case 'early_none':
    case 'away_no_early':
      final watched = market == 'early_none' ? total : a;
      if (watched == 0) return make(TipLiveKind.onTrack, 'No early goal');
      return now <= 10 ? make(TipLiveKind.lost, 'An early goal went in') : null;
    case 'fh_under15':
      if (total <= 1) return make(TipLiveKind.onTrack, '${_goalWord(total)} so far');
      return firstHalf ? make(TipLiveKind.lost, '2 goals in the first half') : null;
    case 'sh_goal':
      if (firstHalf) return make(TipLiveKind.onTrack, 'Waiting for the second half');
      return total == 0 ? make(TipLiveKind.onTrack, 'No goal yet') : null;
    case 'over15':
      return over(2);
    case 'over25':
      return over(3);
    case 'under35':
      if (total >= 4) {
        return make(TipLiveKind.lost, '${_goalWord(total)}, over the limit');
      }
      if (total == 3) {
        return make(TipLiveKind.danger, '3 goals so far. One more and it is lost');
      }
      return make(TipLiveKind.onTrack, '${_goalWord(total)} so far');
    case 'btts':
      if (h >= 1 && a >= 1) {
        return make(TipLiveKind.onTrack, 'Both teams have scored');
      }
      if (h == 0 && a == 0) {
        return make(left < 2 * 22 ? TipLiveKind.danger : TipLiveKind.onTrack,
            'Neither team has scored yet');
      }
      final waiting = h == 0 ? m.home.name : m.away.name;
      return make(left < 22 ? TipLiveKind.danger : TipLiveKind.onTrack,
          '$waiting still to score');
    case 'under25':
      if (total >= 3) {
        return make(TipLiveKind.lost, '${_goalWord(total)}, over the limit');
      }
      if (total == 2) {
        return make(TipLiveKind.danger, '2 goals so far. One more and it is lost');
      }
      return make(TipLiveKind.onTrack, '${_goalWord(total)} so far');
    case 'btts_no':
      if (h >= 1 && a >= 1) {
        return make(TipLiveKind.lost, 'Both teams have scored');
      }
      if (h == 0 && a == 0) {
        return make(TipLiveKind.onTrack, 'Neither team has scored yet');
      }
      final blank = h == 0 ? m.home.name : m.away.name;
      return make(TipLiveKind.onTrack, '$blank still without a goal');
    case 'dc_home':
    case 'dc_away':
      final mine = market == 'dc_home' ? h : a;
      final other = market == 'dc_home' ? a : h;
      if (mine >= other) {
        return make(TipLiveKind.onTrack,
            mine > other ? 'Ahead right now' : 'Level right now');
      }
      return make(TipLiveKind.danger, 'Behind by ${other - mine}');
    case 'home_win':
    case 'away_win':
      final winSide = market == 'home_win' ? h : a;
      final winOther = market == 'home_win' ? a : h;
      if (winSide > winOther) {
        return make(TipLiveKind.onTrack, 'Ahead right now');
      }
      if (winSide == winOther) {
        // Level is normal early on, a worry late in the match.
        return make(left < 30 ? TipLiveKind.danger : TipLiveKind.onTrack,
            'Level right now. Needs a goal to win');
      }
      return make(TipLiveKind.danger, 'Behind by ${winOther - winSide}');
    case 'b_score_h':
    case 'b_score_a':
      final scorer = market == 'b_score_h' ? h : a;
      if (scorer >= 1) return make(TipLiveKind.onTrack, 'Has scored. This tip will win');
      return make(left < 25 ? TipLiveKind.danger : TipLiveKind.onTrack,
          'Still to score');
    case 'b_under45':
      if (total >= 5) {
        return make(TipLiveKind.lost, '${_goalWord(total)}, over the limit');
      }
      if (total == 4) {
        return make(TipLiveKind.danger, '4 goals so far. One more and it is lost');
      }
      return make(TipLiveKind.onTrack, '${_goalWord(total)} so far');
    case 'dc_12':
      if (h != a) {
        return make(TipLiveKind.onTrack, 'One team is ahead');
      }
      return make(left < 25 ? TipLiveKind.danger : TipLiveKind.onTrack,
          'Level right now. Needs a winner');
  }
  return null;
}

/// Polls the live scores while the Tips screen is open and keeps a [TipLive]
/// for every pending tip whose match is on. Quiet: failures keep what it has.
class TipLiveStore extends ChangeNotifier {
  final Map<String, TipLive> _live = {};
  Timer? _timer;
  bool _busy = false;
  DateTime _lastReload = DateTime.fromMillisecondsSinceEpoch(0);

  /// One match can carry a tip in two lists (Safe and Big Teams), so the
  /// list is part of the key.
  static String _key(TipItem t) => '${t.tier}:${t.id}';

  TipLive? of(TipItem t) => _live[_key(t)];

  /// Tips that could be on right now: from 10 minutes before kick-off to 4
  /// hours after it (extra time and delays included).
  static bool inWindow(TipItem t, DateTime now) =>
      t.isPending &&
      now.isAfter(t.kick.subtract(const Duration(minutes: 10))) &&
      now.isBefore(t.kick.add(const Duration(hours: 4)));

  /// Starts the 30 second refresh. Safe to call again.
  void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (settings.liveRefresh) refresh();
    });
    refresh();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> refresh({bool force = false}) async {
    if (_busy) return;
    final d = tipsStore.data;
    if (d == null) return;
    final now = DateTime.now();
    final tips = d.tips.where((t) => inWindow(t, now)).toList();
    if (tips.isEmpty) {
      if (_live.isNotEmpty) {
        _live.clear();
        notifyListeners();
      }
      return;
    }
    _busy = true;
    try {
      final days = <DateTime>{
        for (final t in tips) DateTime(t.kick.year, t.kick.month, t.kick.day),
        // A match that runs past midnight is on the next day's list too.
        for (final t in tips)
          DateTime(t.kick.year, t.kick.month, t.kick.day + 1),
      }.where((x) => !x.isAfter(now)).toList();
      final byId = <String, MatchItem>{};
      var ok = false;
      for (final day in days) {
        try {
          for (final m in await api.fixturesByDate(day, forceRefresh: force)) {
            byId[m.id] = m;
          }
          ok = true;
        } catch (_) {}
      }
      if (!ok) return;
      final next = <String, TipLive>{};
      var finishedWaiting = false;
      for (final t in tips) {
        final m = byId[t.id];
        if (m == null) continue;
        final l = liveTipFor(t.market, m);
        if (l == null) continue;
        next[_key(t)] = l;
        if (l.kind == TipLiveKind.fullTime) finishedWaiting = true;
      }
      _live
        ..clear()
        ..addAll(next);
      notifyListeners();
      // The match is over but the tip is not marked yet: ask again now and then.
      if (finishedWaiting &&
          now.difference(_lastReload) > const Duration(seconds: 60)) {
        _lastReload = now;
        unawaited(tipsStore.load());
      }
    } finally {
      _busy = false;
    }
  }
}

final TipLiveStore tipLive = TipLiveStore();

// ------------------------------------------------------------- track record

/// The record of one tier over the loaded tips (the last 30 days).
class TipStats {
  final int won;
  final int lost;
  final int voided;

  /// Tips in a row won, counting back from the newest settled tip.
  final int streak;

  /// Won and lost tips, newest first. Void tips are not in here.
  final List<TipItem> settled;
  const TipStats(this.won, this.lost, this.voided, this.streak, this.settled);

  int get played => won + lost;

  /// Whole percent won, or null when nothing has been settled yet.
  int? get percent => played == 0 ? null : (won * 100 / played).round();
}

/// Counts the settled tips of one tier ('safe' or 'bold').
TipStats tipStats(List<TipItem> tips, String tier, {bool risky = false}) {
  // Risky tips have a record of their own, apart from the main one.
  final mine = tips.where((t) => t.tier == tier && t.isRisky == risky).toList()
    ..sort((a, b) => b.kick.compareTo(a.kick));
  var won = 0, lost = 0, voided = 0;
  final settled = <TipItem>[];
  for (final t in mine) {
    if (t.status == 'won') {
      won++;
      settled.add(t);
    } else if (t.status == 'lost') {
      lost++;
      settled.add(t);
    } else if (t.status == 'void') {
      voided++;
    }
  }
  var streak = 0;
  for (final t in settled) {
    if (t.status != 'won') break;
    streak++;
  }
  return TipStats(won, lost, voided, streak, settled);
}

/// The strongest Safe tip of the day, or null when there is no real choice
/// (fewer than two Safe tips today). Strong beats Good, then more checks
/// passed, then the earlier kick-off. It is picked from the whole day, so it
/// does not change once matches start.
TipItem? tipOfDay(List<TipItem> tips, String today) {
  final c = tips.where((t) => t.day == today && t.tier == 'safe').toList();
  if (c.length < 2) return null;
  double ratio(TipItem t) => t.total == 0 ? 0 : t.passed / t.total;
  c.sort((a, b) {
    if (a.isStrong != b.isStrong) return a.isStrong ? -1 : 1;
    final r = ratio(b).compareTo(ratio(a));
    if (r != 0) return r;
    if (a.passed != b.passed) return b.passed.compareTo(a.passed);
    return a.kick.compareTo(b.kick);
  });
  return c.first;
}

/// A date as the Worker writes a tips day: yyyy-mm-dd.
String tipDayText(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
