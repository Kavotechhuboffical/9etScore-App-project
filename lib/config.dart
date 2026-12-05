/// Free public ESPN feeds. No API key, no account.
const String espnSite = 'https://site.api.espn.com/apis/site/v2/sports/soccer';
const String espnCore =
    'https://sports.core.api.espn.com/v2/sports/soccer/leagues';
const String espnV2 = 'https://site.api.espn.com/apis/v2/sports/soccer';

/// Public highlights feed (updated by the grabit-feed GitHub Action).
const String highlightsFeedUrl =
    'https://raw.githubusercontent.com/Kavotechhuboffical/grabit-feed/main/highlights.json';

class LeagueInfo {
  /// ESPN league code, e.g. eng.1
  final String code;
  final String name;
  final String shortName;

  const LeagueInfo(this.code, this.name, this.shortName);
}

// If a league shows no data, check its code. ESPN's NPFL code (nga.1) is the
// one to confirm first; open
// https://site.api.espn.com/apis/site/v2/sports/soccer/nga.1/scoreboard
// in a browser to test it.
const List<LeagueInfo> leagues = [
  LeagueInfo('eng.1', 'Premier League', 'EPL'),
  LeagueInfo('esp.1', 'La Liga', 'La Liga'),
  LeagueInfo('ita.1', 'Serie A', 'Serie A'),
  LeagueInfo('ger.1', 'Bundesliga', 'Bundesliga'),
  LeagueInfo('uefa.champions', 'Champions League', 'UCL'),
  LeagueInfo('nga.1', 'NPFL (Nigeria)', 'NPFL'),
];

LeagueInfo? leagueByCode(String code) {
  for (final l in leagues) {
    if (l.code == code) return l;
  }
  return null;
}

/// Finds the competition code (e.g. eng.1) of one ESPN scoreboard event.
/// The "all" scoreboard does not say it directly, but the event links do.
String leagueCodeOf(Map<String, dynamic> event) {
  final re = RegExp(r'/league/([a-z0-9._]+)');
  for (final l in (event['links'] as List?) ?? const []) {
    final href = (l is Map ? l['href'] : null)?.toString() ?? '';
    final m = re.firstMatch(href);
    if (m != null) return m.group(1)!;
  }
  return '';
}
