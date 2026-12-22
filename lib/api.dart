import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpClient, InternetAddress, Socket;

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import 'config.dart';
import 'league_ids.dart';
import 'disk_cache.dart';
import 'highlights.dart';
import 'models.dart';
import 'team_data.dart';

/// One player found by search.
class PlayerHit {
  final String id;
  final String name;
  /// Club or country, empty when the feed gives none.
  final String team;
  final String code;
  const PlayerHit(this.id, this.name, this.team, this.code);
}

class ApiException implements Exception {
  final String message;

  /// The HTTP status when the feed itself answered with an error. Null when
  /// nothing answered at all (no network, timeout), which is a real failure.
  final int? status;
  ApiException(this.message, {this.status});
  @override
  String toString() => message;
}

class _Reply {
  final int status;
  final String body;
  _Reply(this.status, this.body);
}

class _Cached {
  final DateTime at;
  final dynamic data;
  _Cached(this.at, this.data);
}

/// Reads ESPN's free public feeds. Answers are kept in memory briefly and the
/// last good answer is also saved on the phone, so screens can open instantly
/// with saved data ("stale") and then refresh quietly.
class ApiClient {
  final Map<String, _Cached> _cache = {};
  final DiskCache _disk = DiskCache();
  static const _namesKey = 'league_names_v1';

  /// Call once at start-up: restores saved competition names, trims old files.
  Future<void> init() async {
    try {
      final raw = await _disk.read(_namesKey);
      if (raw != null) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        m.forEach((k, v) {
          if (!isGenericName('$v')) leagueNames.putIfAbsent(k, () => '$v');
        });
      }
    } catch (_) {}
    unawaited(_disk.prune());
  }

  /// Settings > Clear cache: forgets saved answers (memory and phone), keeps
  /// the competition names.
  Future<void> clearCache() async {
    _cache.clear();
    await _disk.clear();
    _saveNames();
  }

  void _saveNames() => unawaited(_disk.write(_namesKey, jsonEncode(leagueNames)));

  /// Downloads one address. [idle] is how long we wait for the next piece of
  /// data, not for the whole download, so a slow but steady connection still
  /// finishes (the whole thing is capped at 3 minutes).
  ///
  /// Some networks fail to look up the feed's address ("Failed host lookup").
  /// When that happens the address is looked up over HTTPS instead and the
  /// download is retried directly.
  Future<_Reply> _fetch(String url, Duration idle) async {
    try {
      return await _fetchWith(http.Client(), url, idle);
    } catch (e) {
      if (!'$e'.toLowerCase().contains('host lookup')) rethrow;
      final ip = await _resolveOverHttps(Uri.parse(url).host);
      if (ip == null) rethrow;
      final io = HttpClient()
        ..connectionFactory = (uri, proxyHost, proxyPort) =>
            Socket.startConnect(InternetAddress(ip), uri.port);
      return await _fetchWith(IOClient(io), url, idle);
    }
  }

  Future<_Reply> _fetchWith(http.Client client, String url, Duration idle) async {
    try {
      final res =
          await client.send(http.Request('GET', Uri.parse(url))).timeout(idle);
      final bytes = <int>[];
      final deadline = DateTime.now().add(const Duration(minutes: 3));
      await for (final chunk in res.stream.timeout(idle)) {
        bytes.addAll(chunk);
        if (DateTime.now().isAfter(deadline)) {
          throw TimeoutException('The download took too long.');
        }
      }
      return _Reply(res.statusCode, utf8.decode(bytes, allowMalformed: true));
    } finally {
      client.close();
    }
  }

  final Map<String, _Cached> _dns = {};

  /// Looks a host name up through Cloudflare, then Google (by their fixed
  /// addresses, so no lookup is needed to reach them).
  Future<String?> _resolveOverHttps(String host) async {
    final hit = _dns[host];
    if (hit != null &&
        DateTime.now().difference(hit.at) < const Duration(minutes: 10)) {
      return hit.data as String;
    }
    for (final base in const [
      'https://1.1.1.1/dns-query',
      'https://8.8.8.8/resolve',
    ]) {
      final client = http.Client();
      try {
        final r = await client.get(
          Uri.parse('$base?name=$host&type=A'),
          headers: const {'accept': 'application/dns-json'},
        ).timeout(const Duration(seconds: 8));
        if (r.statusCode != 200) continue;
        final json = jsonDecode(r.body) as Map<String, dynamic>;
        for (final a in (json['Answer'] as List?) ?? const []) {
          if (a is Map && a['type'] == 1 && '${a['data']}'.isNotEmpty) {
            final ip = '${a['data']}';
            _dns[host] = _Cached(DateTime.now(), ip);
            return ip;
          }
        }
      } catch (_) {
        // Try the next resolver.
      } finally {
        client.close();
      }
    }
    return null;
  }

  DateTime _relayRetryAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// The same address through the relay, or null if it is not a feed the
  /// relay serves (or no relay is set).
  static String? _relayUrl(String url) {
    if (relayBase.isEmpty) return null;
    const site = 'https://site.api.espn.com';
    const core = 'https://sports.core.api.espn.com';
    if (url.startsWith(site)) return '$relayBase/site${url.substring(site.length)}';
    if (url.startsWith(core)) return '$relayBase/core${url.substring(core.length)}';
    return null;
  }

  /// One address, tried [attempts] times (a fresh connection each time).
  Future<_Reply> _download(String url, int attempts, Duration timeout) async {
    Object? error;
    for (var i = 0; i < attempts; i++) {
      try {
        final r = await _fetch(
            url, i == 0 ? timeout : timeout + const Duration(seconds: 15));
        if (r.status >= 500) {
          throw ApiException('The feed did not answer (${r.status}).',
              status: r.status);
        }
        return r;
      } catch (e) {
        error = e;
      }
    }
    throw error ?? ApiException('The feed did not answer.');
  }

  /// True when the feed answered "I have nothing for this" (a client error or
  /// a plain 500 from the feed) as opposed to being unreachable or overloaded.
  /// Those cases mean the data is not available, not that the network is slow.
  static bool _isNoData(Object e) {
    if (e is! ApiException) return false;
    final c = e.status;
    if (c == null) return false;
    if (c == 408 || c == 429) return false;
    return (c >= 400 && c < 500) || c == 500;
  }

  /// The message people see when something could not be loaded.
  static String _explain(Object e, String what) => busyMessage;

  /// Returns decoded JSON, or null when the feed has nothing (404/410).
  /// Tries twice (a fresh connection the second time) before giving up.
  Future<Map<String, dynamic>?> _get(String url,
      {Duration ttl = const Duration(seconds: 30),
      Duration timeout = const Duration(seconds: 20),
      int attempts = 2,
      Duration relayTimeout = const Duration(seconds: 12),
      int relayAttempts = 1}) async {
    final hit = _cache[url];
    if (hit != null && DateTime.now().difference(hit.at) < ttl) {
      return hit.data as Map<String, dynamic>?;
    }
    final _Reply res;
    final relay = _relayUrl(url);
    if (relay != null && DateTime.now().isAfter(_relayRetryAt)) {
      _Reply? viaRelay;
      try {
        final r = await _download(relay, relayAttempts, relayTimeout);
        // A page that is not JSON (for example "nothing here yet" from an
        // address that is not set up) must not be taken for ESPN's answer.
        if (r.status == 200 || r.body.trimLeft().startsWith('{')) viaRelay = r;
      } catch (_) {}
      if (viaRelay != null) {
        res = viaRelay;
      } else {
        // Skip the relay for a couple of minutes, go straight to ESPN.
        _relayRetryAt = DateTime.now().add(const Duration(minutes: 2));
        res = await _download(url, attempts, timeout);
      }
    } else {
      res = await _download(url, attempts, timeout);
    }
    if (res.status == 404 || res.status == 410) {
      _cache[url] = _Cached(DateTime.now(), null);
      return null;
    }
    if (res.status != 200) {
      throw ApiException('The feed did not answer (${res.status}).',
          status: res.status);
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    _cache[url] = _Cached(DateTime.now(), data);
    unawaited(_disk.write(url, res.body));
    return data;
  }

  /// The last answer we have for this address, however old (memory, then
  /// phone storage). Null if we never saw it.
  Future<Map<String, dynamic>?> _stale(String url) async {
    final hit = _cache[url];
    if (hit != null && hit.data != null) return hit.data as Map<String, dynamic>;
    final body = await _disk.read(url);
    if (body == null) return null;
    try {
      final d = jsonDecode(body);
      if (d is Map<String, dynamic>) {
        // Dated long ago, so the next real request still goes to the network.
        _cache[url] = _Cached(DateTime.fromMillisecondsSinceEpoch(0), d);
        return d;
      }
    } catch (_) {}
    return null;
  }

  /// ESPN league code -> display name, filled in as leagues are met.
  final Map<String, String> leagueNames = {
    ...espnLeagueNames,
    ..._knownNames,
    for (final l in leagues) l.code: l.name,
  };

  /// Names for common competitions, so a feed that only says "Regular
  /// Season" or "Second Round" never becomes the competition's name.
  static const Map<String, String> _knownNames = {
    'eng.2': 'Championship',
    'eng.3': 'League One',
    'eng.4': 'League Two',
    'eng.5': 'National League',
    'eng.fa': 'FA Cup',
    'eng.league_cup': 'EFL Cup',
    'esp.2': 'La Liga 2',
    'esp.copa_del_rey': 'Copa del Rey',
    'ita.2': 'Serie B',
    'ita.coppa_italia': 'Coppa Italia',
    'ger.2': '2. Bundesliga',
    'ger.dfb_pokal': 'DFB Pokal',
    'fra.2': 'Ligue 2',
    'fra.coupe_de_france': 'Coupe de France',
    'ned.1': 'Eredivisie',
    'ned.2': 'Eerste Divisie',
    'por.1': 'Liga Portugal',
    'gre.1': 'Greek Super League',
    'den.1': 'Danish Superliga',
    'tur.1': 'Turkish Super Lig',
    'ksa.1': 'Saudi Pro League',
    'sco.1': 'Scottish Premiership',
    'bel.1': 'Belgian Pro League',
    'sui.1': 'Swiss Super League',
    'aut.1': 'Austrian Bundesliga',
    'nor.1': 'Eliteserien',
    'swe.1': 'Allsvenskan',
    'rus.1': 'Russian Premier League',
    'usa.1': 'MLS',
    'mex.1': 'Liga MX',
    'bra.1': 'Brazilian Serie A',
    'arg.1': 'Argentine Liga Profesional',
    'bol.1': 'Bolivian Liga Profesional',
    'col.1': 'Colombian Primera A',
    'chi.1': 'Chilean Primera Division',
    'jpn.1': 'J1 League',
    'chn.1': 'Chinese Super League',
    'aus.1': 'A-League Men',
    'ind.1': 'Indian Super League',
    'rsa.1': 'South African Premier Division',
    'egy.1': 'Egyptian Premier League',
    'uefa.europa': 'Europa League',
    'uefa.europa.conf': 'Conference League',
    'uefa.champions': 'Champions League',
    'conmebol.libertadores': 'Copa Libertadores',
    'conmebol.sudamericana': 'Copa Sudamericana',
    'fifa.world': 'World Cup',
    'caf.nations': 'Africa Cup of Nations',
  };

  /// True for names that only describe a stage ("Regular Season", "Second
  /// Round"), not a competition.
  static bool isGenericName(String name) {
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return true;
    return RegExp(
            r'^(regular season|group stage|league phase|league stage|knockout( stage)?|play-?offs?|(first|second|third|fourth|fifth) round|round( of)? \d+|quarter-?finals?|semi-?finals?|final|finals|preliminary round|qualifying.*|matchday \d+|apertura|clausura)$')
        .hasMatch(n);
  }

  /// ESPN's long name for a code (for example "English Premier League"), kept
  /// for search, next to the short name in [leagueNames].
  final Map<String, String> fullLeagueNames = {};

  /// Name for a league code, or a readable fallback while it is unknown.
  String leagueName(String code) {
    final known = leagueNames[code];
    if (known != null && !isGenericName(known)) return known;
    final m = RegExp(r'^l(\d+)$').firstMatch(code);
    if (m != null) {
      // Never show ESPN's league number to people.
      final slug = _knownLeagueIds[m.group(1)] ?? espnLeagueSlugs[m.group(1)];
      return leagueNames[slug] ?? 'Football';
    }
    if (code.isEmpty) return 'Football';
    return code.toUpperCase();
  }

  /// Competition number (as in "l700") to the feed's own code ("eng.1").
  final Map<String, String> _slugs = {};

  /// ESPN numbers we are sure of, so the common leagues need no lookup.
  static const _knownLeagueIds = {
    '700': 'eng.1',
    '740': 'esp.1',
    '730': 'ita.1',
    '720': 'ger.1',
    '710': 'fra.1',
    '2': 'uefa.champions',
    '776': 'uefa.europa',
  };

  /// A match that has not been played yet may only tell us its competition by
  /// number ("l700"). The team and table feeds need the real code ("eng.1"),
  /// so this finds it (and remembers it). Any other code is returned as it is.
  Future<String> resolveLeagueSlug(String code) async {
    final m = RegExp(r'^l(\d+)$').firstMatch(code);
    if (m == null) return code;
    final id = m.group(1)!;
    final known = _slugs[code] ?? _knownLeagueIds[id] ?? espnLeagueSlugs[id];
    if (known != null) return known;
    try {
      final json = await _get(
        '$espnCore/$id?lang=en&region=us',
        ttl: const Duration(days: 1),
        timeout: const Duration(seconds: 30),
        relayTimeout: const Duration(seconds: 25),
        relayAttempts: 2,
      );
      final slug = '${json?['slug'] ?? ''}';
      if (slug.isNotEmpty) {
        _slugs[code] = slug;
        return slug;
      }
    } catch (_) {}
    return code;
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
        if (name != null && name.isNotEmpty && !isGenericName(name)) {
          leagueNames[c] = name;
          fullLeagueNames[c] = name;
        }
        final slug = '${json?['slug'] ?? ''}';
        if (idMatch != null && slug.isNotEmpty) _slugs[c] = slug;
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
      if (slug.isEmpty) {
        slug = _knownLeagueIds[id] ?? espnLeagueSlugs[id] ?? 'l$id';
      }
    }
    final code = slug!;
    var label = name;
    if (label == null || label.isEmpty) label = _seasonName(event);
    if (label != null && label.isNotEmpty && !isGenericName(label)) {
      final shown = label;
      leagueNames.putIfAbsent(code, () => shown);
      fullLeagueNames.putIfAbsent(code, () => shown);
    }
    return code;
  }

  /// A readable competition name from the season name in the event, for
  /// example "2026-27-english-premier-league" gives "English Premier League".
  static String? _seasonName(Map<String, dynamic> event) {
    final season = event['season'];
    if (season is! Map) return null;
    final slug = '${season['slug'] ?? ''}'
        .replaceFirst(RegExp(r'^\d{4}(-\d{2})?-'), '');
    if (slug.isEmpty) return null;
    return slug
        .split('-')
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}'
      '${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}';

  static String _fixturesUrl(DateTime date) =>
      '$espnSite/all/scoreboard?dates=${_ymd(date)}';

  List<MatchItem> _parseFixtures(Map<String, dynamic> json) {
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
    items.sort((a, b) => a.kickoff.compareTo(b.kickoff));
    return items;
  }

  /// Saved matches for a day, shown instantly while fresh ones load.
  Future<List<MatchItem>?> cachedFixtures(DateTime date) async {
    final json = await _stale(_fixturesUrl(date));
    if (json == null) return null;
    try {
      return _parseFixtures(json);
    } catch (_) {
      return null;
    }
  }

  /// Every match on one day, from all competitions.
  Future<List<MatchItem>> fixturesByDate(DateTime date,
      {bool forceRefresh = false}) async {
    final Map<String, dynamic>? json;
    try {
      json = await _get(
        _fixturesUrl(date),
        ttl: forceRefresh ? Duration.zero : const Duration(seconds: 30),
      );
    } catch (e) {
      throw ApiException(_explain(e, 'the scores'));
    }
    if (json == null) return [];
    final items = _parseFixtures(json);
    await resolveLeagueNames(items.map((m) => m.leagueCode).toSet());
    _saveNames();
    return items;
  }

  static List<Highlight> _parseHighlights(Map<String, dynamic>? json) {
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

  Future<List<Highlight>?> cachedHighlights() async {
    if (highlightsFeedUrl.isEmpty) return null;
    final json = await _stale(highlightsFeedUrl);
    return json == null ? null : _parseHighlights(json);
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
    } catch (e) {
      throw ApiException(_explain(e, 'the highlights'));
    }
    return _parseHighlights(json);
  }

  List<String> _summaryUrls(String eventId, String leagueCode) => [
        if (leagueCode.isNotEmpty)
          '$espnSite/$leagueCode/summary?event=$eventId',
        '$espnSite/all/summary?event=$eventId',
      ];

  /// Saved match details, shown instantly while fresh ones load.
  Future<Map<String, dynamic>?> cachedSummary(String eventId,
      {String leagueCode = ''}) async {
    for (final u in _summaryUrls(eventId, leagueCode)) {
      final json = await _stale(u);
      if (json != null) return json;
    }
    return null;
  }

  /// Full match data (key events, lineups, stats). Tries the league's own
  /// feed first, then the general one. These answers are big, so they get
  /// more time on a slow connection.
  Future<Map<String, dynamic>?> summary(String eventId,
      {String leagueCode = '', bool force = false}) async {
    final ttl = force ? Duration.zero : const Duration(seconds: 20);
    Object? lastError;
    for (final u in _summaryUrls(eventId, leagueCode)) {
      try {
        final json = await _get(u,
            ttl: ttl, timeout: const Duration(seconds: 30), attempts: 2);
        if (json != null) return json;
      } catch (e) {
        lastError = e;
      }
    }
    if (lastError != null) {
      throw ApiException(_explain(lastError, 'this match'));
    }
    return null;
  }

  Future<List<StandingRow>> standings(LeagueInfo league) =>
      standingsByCode(league.code);

  static String _standingsUrl(String code) => '$espnV2/$code/standings';

  static List<StandingRow> _parseStandings(Map<String, dynamic>? json) {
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

  Future<List<StandingRow>?> cachedStandings(String code) async {
    final json = await _stale(_standingsUrl(code));
    if (json == null) return null;
    try {
      return _parseStandings(json);
    } catch (_) {
      return null;
    }
  }

  Future<List<StandingRow>> standingsByCode(String code,
      {bool force = false}) async {
    final Map<String, dynamic>? json;
    try {
      json = await _get(_standingsUrl(code),
          ttl: force ? Duration.zero : const Duration(minutes: 10));
    } catch (e) {
      // The feed answered that it has no table: report an empty table, which
      // the screens show as "not available", not as a slow connection.
      if (_isNoData(e)) return <StandingRow>[];
      throw ApiException(_explain(e, 'the table'));
    }
    return _parseStandings(json);
  }

  /// Goal scorers of one competition this season. Empty when there are none.
  Future<List<Scorer>> topScorers(String code, {bool force = false}) async {
    try {
      final json = await _get('$espnSite/$code/statistics',
          ttl: force ? Duration.zero : const Duration(minutes: 30));
      return parseScorers(json);
    } catch (e) {
      if (_isNoData(e)) return <Scorer>[];
      throw ApiException(busyMessage);
    }
  }

  /// Players of one team. Empty when the feed has none.
  Future<List<Map<String, dynamic>>> squad(String code, String teamId) async {
    try {
      final json = await _get('$espnSite/$code/teams/$teamId/roster',
          ttl: const Duration(hours: 6));
      final raw = (json?['athletes'] as List?) ?? const [];
      final out = <Map<String, dynamic>>[];
      // The feed sends either players, or groups that hold "items".
      for (final a in raw.expand(
          (e) => e is Map && e['items'] is List ? e['items'] as List : [e])) {
        if (a is! Map || a['id'] == null) continue;
        final pos = a['position'];
        final name = pos is Map ? '${pos['name'] ?? ''}' : '';
        final letter = name.isEmpty ? '' : name[0].toUpperCase();
        out.add({
          'id': '${a['id']}',
          'name': '${a['displayName'] ?? a['fullName'] ?? ''}',
          'jersey': '${a['jersey'] ?? ''}',
          'position': name,
          'group': 'GDMF'.contains(letter) ? letter : '',
        });
      }
      return out;
    } catch (e) {
      if (_isNoData(e)) return [];
      throw ApiException(busyMessage);
    }
  }

  /// Facts about one player. Empty when the feed has none.
  /// Football players whose name matches [query]. The feed mixes every sport
  /// together, so only football is kept.
  Future<List<PlayerHit>> searchPlayers(String query) async {
    final url = 'https://site.web.api.espn.com/apis/search/v2'
        '?query=${Uri.encodeQueryComponent(query)}&limit=30&type=player';
    final Map<String, dynamic>? json;
    try {
      json = await _get(url, ttl: const Duration(minutes: 10));
    } catch (e) {
      if (_isNoData(e)) return const [];
      throw ApiException(busyMessage);
    }
    final hits = <PlayerHit>[];
    for (final group in (json?['results'] as List?) ?? const []) {
      if (group is! Map || group['type'] != 'player') continue;
      for (final c in (group['contents'] as List?) ?? const []) {
        if (c is! Map || c['sport'] != 'soccer') continue;
        // The player number is the end of "s:600~a:173896".
        final id = RegExp(r'~a:(\d+)').firstMatch('${c['uid']}')?.group(1);
        final name = '${c['displayName'] ?? ''}';
        if (id == null || name.isEmpty) continue;
        hits.add(PlayerHit(id, name, '${c['subtitle'] ?? ''}',
            '${c['defaultLeagueSlug'] ?? 'eng.1'}'));
      }
    }
    return hits;
  }

  Future<Map<String, dynamic>> player(String code, String id) async {
    try {
      return await _get('$espnCore/$code/athletes/$id',
              ttl: const Duration(hours: 6)) ??
          const {};
    } catch (e) {
      if (_isNoData(e)) return const {};
      throw ApiException(busyMessage);
    }
  }

  // The "all" version of the team feed needs no competition code, so it works
  // for every league and cup. It lists FINISHED matches only, which is what
  // the team page wants (form and recent results, never the match that is
  // about to be played).
  static String _teamUrl(String teamId) =>
      '$espnSite/all/teams/$teamId/schedule';

  // The same feed for one competition (used only if the "all" one fails).
  static String _teamLeagueUrl(String slug, String teamId) =>
      '$espnSite/$slug/teams/$teamId/schedule';

  /// Saved team matches, shown instantly while fresh ones load.
  Future<TeamSchedule?> cachedTeamSchedule(String code, String teamId) async {
    final json = await _stale(_teamUrl(teamId));
    if (json == null) return null;
    try {
      return parseTeamSchedule(json, code);
    } catch (_) {
      return null;
    }
  }

  /// Finished matches of one team, from every competition. Null when the feed
  /// has nothing for this team. If the "all" feed fails or is empty, the
  /// team's own league feed is tried before giving up.
  Future<TeamSchedule?> teamSchedule(String code, String teamId,
      {bool force = false}) async {
    final ttl = force ? Duration.zero : const Duration(minutes: 5);
    Object? error;
    TeamSchedule? found;

    try {
      final json = await _get(
        _teamUrl(teamId),
        ttl: ttl,
        timeout: const Duration(seconds: 20),
        attempts: 1,
        relayTimeout: const Duration(seconds: 20),
      );
      if (json != null) found = parseTeamSchedule(json, code);
    } catch (e) {
      error = e;
    }
    if (found != null && found.results.isNotEmpty) return found;

    // Second try: the team's own competition (needs its real code).
    final slug = await resolveLeagueSlug(code);
    if (slug.isNotEmpty && !RegExp(r'^l\d+$').hasMatch(slug)) {
      try {
        final json = await _get(
          _teamLeagueUrl(slug, teamId),
          ttl: ttl,
          timeout: const Duration(seconds: 20),
          attempts: 1,
          relayTimeout: const Duration(seconds: 20),
        );
        if (json != null) {
          final s = parseTeamSchedule(json, slug);
          if (s.results.isNotEmpty) return s;
          found ??= s;
          error = null;
        }
      } catch (e) {
        error ??= e;
      }
    }
    if (found != null) return found;
    if (error != null) throw ApiException(_explain(error, 'this team'));
    return null;
  }

  // ------------------------------------------------ one competition's matches

  // A week either side of today in the competition's own scoreboard.
  // UNVERIFIED against live ESPN data: if a competition page shows no matches,
  // send one raw response of this address.
  String _leagueMatchesUrl(String slug) {
    final now = DateTime.now();
    final from = now.subtract(const Duration(days: 7));
    final to = now.add(const Duration(days: 7));
    return '$espnSite/$slug/scoreboard?dates=${_ymd(from)}-${_ymd(to)}&limit=300';
  }

  List<MatchItem> _parseLeagueMatches(Map<String, dynamic>? json, String code) {
    final items = <MatchItem>[];
    for (final e in (json?['events'] as List?) ?? const []) {
      if (e is Map<String, dynamic>) items.add(MatchItem.fromEspn(e, code));
    }
    items.sort((a, b) => a.kickoff.compareTo(b.kickoff));
    return items;
  }

  /// Saved matches of one competition, shown instantly while fresh ones load.
  Future<List<MatchItem>?> cachedLeagueMatches(String code) async {
    final slug = await resolveLeagueSlug(code);
    if (slug.isEmpty || RegExp(r'^l\d+$').hasMatch(slug)) return null;
    final json = await _stale(_leagueMatchesUrl(slug));
    if (json == null) return null;
    try {
      return _parseLeagueMatches(json, code);
    } catch (_) {
      return null;
    }
  }

  /// Matches of one competition from a week ago to a week ahead. If the
  /// competition's own feed has nothing, falls back to the all-matches feed
  /// for today and the next two days, filtered to this competition.
  Future<List<MatchItem>> leagueMatches(String code, {bool force = false}) async {
    Object? error;
    final slug = await resolveLeagueSlug(code);
    if (slug.isNotEmpty && !RegExp(r'^l\d+$').hasMatch(slug)) {
      try {
        final json = await _get(_leagueMatchesUrl(slug),
            ttl: force ? Duration.zero : const Duration(minutes: 2));
        final list = _parseLeagueMatches(json, code);
        if (list.isNotEmpty) return list;
      } catch (e) {
        error = e;
      }
    }
    final today = DateTime.now();
    final base = DateTime(today.year, today.month, today.day);
    final found = <MatchItem>[];
    for (var i = 0; i < 3; i++) {
      try {
        final day = await fixturesByDate(base.add(Duration(days: i)),
            forceRefresh: force);
        found.addAll(day.where((m) => m.leagueCode == code || m.leagueCode == slug));
      } catch (e) {
        error ??= e;
      }
    }
    if (found.isEmpty && error != null && !_isNoData(error)) {
      throw ApiException(_explain(error, 'the matches'));
    }
    found.sort((a, b) => a.kickoff.compareTo(b.kickoff));
    return found;
  }
}

class Scorer {
  final String name;
  final String team;
  final String? logo;
  final int goals;
  final String id;
  const Scorer(this.name, this.team, this.logo, this.goals, {this.id = ''});
}

/// Reads the "goalsLeaders" list of ESPN's statistics feed. Anything missing
/// or oddly shaped is skipped.
List<Scorer> parseScorers(Map<String, dynamic>? json) {
  final out = <Scorer>[];
  for (final stat in (json?['stats'] as List?) ?? const []) {
    if (stat is! Map || stat['name'] != 'goalsLeaders') continue;
    for (final l in (stat['leaders'] as List?) ?? const []) {
      if (l is! Map) continue;
      final athlete = l['athlete'];
      if (athlete is! Map) continue;
      final name = athlete['displayName']?.toString() ?? '';
      final goals = (l['value'] as num?)?.toInt() ?? 0;
      if (name.isEmpty || goals <= 0) continue;
      final team = athlete['team'] is Map ? athlete['team'] as Map : const {};
      final logos = team['logos'];
      final logo = logos is List && logos.isNotEmpty && logos.first is Map
          ? (logos.first as Map)['href']?.toString()
          : team['logo']?.toString();
      out.add(Scorer(name, team['displayName']?.toString() ?? '', logo, goals,
          id: athlete['id']?.toString() ?? ''));
    }
  }
  return out;
}
