/// Free public ESPN feeds. No API key, no account.
const String espnSite = 'https://site.api.espn.com/apis/site/v2/sports/soccer';
const String espnV2 = 'https://site.api.espn.com/apis/v2/sports/soccer';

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
