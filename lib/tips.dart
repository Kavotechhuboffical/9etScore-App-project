import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'disk_cache.dart';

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
  bool get hasScore => scoreHome != null && scoreAway != null;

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
    return TipItem(
      id: _str(j['id']),
      kick: DateTime.fromMillisecondsSinceEpoch(kickMs),
      day: _str(j['day']),
      leagueName: _str(j['leagueName']),
      home: TipTeam.fromJson(j['home']),
      away: TipTeam.fromJson(j['away']),
      market: _str(j['market']),
      tier: _str(j['tier']) == 'bold' ? 'bold' : 'safe',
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
  final List<TipItem> tips;

  const TipsData({
    required this.today,
    required this.published,
    required this.enabled,
    required this.safe,
    required this.bold,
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
    for (final t in _list(j['tips'])) {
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
