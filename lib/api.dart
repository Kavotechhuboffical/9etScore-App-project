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

  Future<List<MatchItem>> _scoreboard(
      LeagueInfo league, DateTime date, bool force) async {
    final json = await _get(
      '$espnSite/${league.code}/scoreboard?dates=${_ymd(date)}',
      ttl: force ? Duration.zero : const Duration(seconds: 30),
    );
    if (json == null) return [];
    return ((json['events'] as List?) ?? const [])
        .map((e) => MatchItem.fromEspn(e as Map<String, dynamic>, league.code))
        .toList();
  }

  /// Matches for one day across all supported leagues.
  Future<List<MatchItem>> fixturesByDate(DateTime date,
      {bool forceRefresh = false}) async {
    final results = await Future.wait(leagues.map((l) async {
      try {
        return await _scoreboard(l, date, forceRefresh);
      } catch (_) {
        return null; // one league failing should not hide the others
      }
    }));
    if (results.every((r) => r == null)) {
      throw ApiException(
          'Could not reach the scores feed. Check your connection and try again.');
    }
    return results.expand((r) => r ?? <MatchItem>[]).toList()
      ..sort((a, b) => a.kickoff.compareTo(b.kickoff));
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
