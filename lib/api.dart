import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';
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
        final json = await _get(
          '$espnCore/$c?lang=en&region=us',
          ttl: const Duration(days: 1),
        );
        final name = (json?['name'] ?? json?['shortName'])?.toString();
        if (name != null && name.isNotEmpty) leagueNames[c] = name;
      } catch (_) {
        // keep the fallback name
      }
    }));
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
    final items = <MatchItem>[];
    for (final e in (json['events'] as List?) ?? const []) {
      final map = e as Map<String, dynamic>;
      items.add(MatchItem.fromEspn(map, leagueCodeOf(map)));
    }
    await resolveLeagueNames(items.map((m) => m.leagueCode).toSet());
    items.sort((a, b) => a.kickoff.compareTo(b.kickoff));
    return items;
  }

  Future<List<StandingRow>> standings(LeagueInfo league) async {
    final json = await _get('$espnV2/${league.code}/standings',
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
