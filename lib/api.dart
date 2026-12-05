import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'highlights.dart';
import 'models.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class _Cached {
  final DateTime at;
  final dynamic data;
  _Cached(this.at, this.data);
}

/// Reads ESPN's free public feeds. Responses are cached briefly so switching
/// tabs and days does not hammer the feed.
class ApiClient {
  final Map<String, _Cached> _cache = {};

  /// Returns decoded JSON, or null when the feed has nothing (404/410).
  Future<Map<String, dynamic>?> _get(String url,
      {Duration ttl = const Duration(seconds: 30)}) async {
    final hit = _cache[url];
    if (hit != null && DateTime.now().difference(hit.at) < ttl) {
      return hit.data as Map<String, dynamic>?;
    }
    final res =
        await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
    if (res.statusCode == 404 || res.statusCode == 410) {
      _cache[url] = _Cached(DateTime.now(), null);
      return null;
    }
    if (res.statusCode != 200) {
      throw ApiException('The scores feed did not answer (${res.statusCode}).');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    _cache[url] = _Cached(DateTime.now(), data);
    return data;
  }

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}'
      '${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}';

  /// ESPN league code -> display name, filled in as leagues are met.
  final Map<String, String> leagueNames = {
    for (final l in leagues) l.code: l.name,
  };

  /// Name for a league code, or a readable fallback while it is unknown.
  String leagueName(String code) {
    final known = leagueNames[code];
    if (known != null) return known;
    if (code.isEmpty) return 'Football';
    return code.toUpperCase();
  }

  /// Looks up names for league codes we have not seen yet (best effort).
  Future<void> resolveLeagueNames(Iterable<String> codes) async {
    final missing = codes.where((c) => c.isNotEmpty && !leagueNames.containsKey(c));
    await Future.wait(missing.map((c) async {
      try {
        final idMatch = RegExp(r'^l(\d+)$').firstMatch(c);
        final ref = idMatch != null ? idMatch.group(1)! : c;
        final json = await _get(
          '$espnCore/$ref?lang=en&region=us',
          ttl: const Duration(days: 1),
        );
        final name = (json?['name'] ?? json?['shortName'])?.toString();
        if (name != null && name.isNotEmpty) leagueNames[c] = name;
      } catch (_) {
        // keep the fallback name
      }
    }));
  }

  /// Competition code of one event. Tries the event links first, then the
  /// league id inside the event's uid (looked up in the feed's league list).
  String _leagueCodeFor(
      Map<String, dynamic> event, Map<String, Map<String, dynamic>> index) {
    final fromLinks = leagueCodeOf(event);
    if (fromLinks.isNotEmpty) return fromLinks;

    String? slug;
    String? name;
    final direct = event['league'];
    if (direct is Map<String, dynamic>) {
      slug = '${direct['slug'] ?? ''}';
      name = '${direct['name'] ?? ''}';
    }
    if (slug == null || slug.isEmpty) {
      final comps = event['competitions'];
      final comp = comps is List && comps.isNotEmpty && comps.first is Map
          ? comps.first as Map
          : const {};
      final uid = '${event['uid'] ?? ''} ${comp['uid'] ?? ''}';
      final m = RegExp(r'l:(\d+)').firstMatch(uid);
      if (m == null) return '';
      final id = m.group(1)!;
      final info = index[id];
      slug = '${info?['slug'] ?? ''}';
      name = '${info?['name'] ?? ''}';
      if (slug.isEmpty) slug = 'l$id';
    }
    final code = slug!;
    final label = name;
    if (label != null && label.isNotEmpty) {
      leagueNames.putIfAbsent(code, () => label);
    }
    return code;
  }

  /// Every match on one day, from all competitions.
  Future<List<MatchItem>> fixturesByDate(DateTime date,
      {bool forceRefresh = false}) async {
    final Map<String, dynamic>? json;
    try {
      json = await _get(
        '$espnSite/all/scoreboard?dates=${_ymd(date)}',
        ttl: forceRefresh ? Duration.zero : const Duration(seconds: 30),
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(
          'Could not reach the scores feed. Check your connection and try again.');
    }
    if (json == null) return [];
    // The "all" feed lists its competitions at the top; events point to them.
    final index = <String, Map<String, dynamic>>{};
    for (final l in (json['leagues'] as List?) ?? const []) {
      if (l is Map<String, dynamic>) {
        final id = '${l['id'] ?? ''}';
        if (id.isNotEmpty) index[id] = l;
      }
    }
    final items = <MatchItem>[];
    for (final e in (json['events'] as List?) ?? const []) {
      final map = e as Map<String, dynamic>;
      items.add(MatchItem.fromEspn(map, _leagueCodeFor(map, index)));
    }
    await resolveLeagueNames(items.map((m) => m.leagueCode).toSet());
    items.sort((a, b) => a.kickoff.compareTo(b.kickoff));
    return items;
  }

  /// Latest football highlights, newest first.
  Future<List<Highlight>> highlights({bool force = false}) async {
    if (highlightsFeedUrl.isEmpty) return [];
    final Map<String, dynamic>? json;
    try {
      json = await _get(
        highlightsFeedUrl,
        ttl: force ? Duration.zero : const Duration(minutes: 10),
      );
    } catch (_) {
      throw ApiException(
          'Could not load highlights. Check your connection and try again.');
    }
    final list = <Highlight>[];
    for (final e in (json?['items'] as List?) ?? const []) {
      if (e is Map<String, dynamic>) {
        final h = Highlight.fromJson(e);
        if (h != null) list.add(h);
      }
    }
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  /// Full match data (key events, lineups, stats). Tries the league's own
  /// feed first, then the general one.
  Future<Map<String, dynamic>?> summary(String eventId,
      {String leagueCode = '', bool force = false}) async {
    final ttl = force ? Duration.zero : const Duration(seconds: 20);
    final urls = [
      if (leagueCode.isNotEmpty)
        '$espnSite/$leagueCode/summary?event=$eventId',
      '$espnSite/all/summary?event=$eventId',
    ];
    Object? lastError;
    for (final u in urls) {
      try {
        final json = await _get(u, ttl: ttl);
        if (json != null) return json;
      } catch (e) {
        lastError = e;
      }
    }
    if (lastError != null) {
      throw ApiException(
          'Could not load this match. Check your connection and try again.');
    }
    return null;
  }

  Future<List<StandingRow>> standings(LeagueInfo league) =>
      standingsByCode(league.code);

  Future<List<StandingRow>> standingsByCode(String code) async {
    final json = await _get('$espnV2/$code/standings',
        ttl: const Duration(minutes: 10));
    if (json == null) return [];

    final rows = <StandingRow>[];
    void readEntries(Map<String, dynamic>? standings, String? group) {
      final entries = (standings?['entries'] as List?) ?? const [];
      for (var i = 0; i < entries.length; i++) {
        rows.add(StandingRow.fromEspn(entries[i] as Map<String, dynamic>, i + 1,
            group: group));
      }
    }

    final children = (json['children'] as List?) ?? const [];
    if (children.isEmpty) {
      readEntries(json['standings'] as Map<String, dynamic>?, null);
    } else {
      for (final c in children) {
        final m = c as Map<String, dynamic>;
        readEntries(m['standings'] as Map<String, dynamic>?,
            children.length > 1 ? m['name'] as String? : null);
      }
    }
    return rows;
  }
}
