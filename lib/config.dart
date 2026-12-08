/// Shown whenever data cannot be loaded. Plain words, nothing technical.
const String busyMessage =
    'This is taking longer than usual. Please tap Try again.';

/// Address of the 9etScore relay (the Cloudflare Worker in the `worker` folder).
/// The app asks the relay for ESPN data first and only goes to ESPN directly if
/// the relay does not answer. Leave empty to always go direct.
const String relayBase = 'https://9etscore-relay.godstimesampsonsunju.workers.dev';

/// Free public ESPN feeds. No API key, no account.
const String espnSite = 'https://site.api.espn.com/apis/site/v2/sports/soccer';
const String espnCore =
    'https://sports.core.api.espn.com/v2/sports/soccer/leagues';
const String espnV2 = 'https://site.api.espn.com/apis/v2/sports/soccer';

/// The 9etScore website (deployed by .github/workflows/deploy-website.yml).
/// Settings opens its Privacy policy and Terms pages inside the app.
const String siteBase = 'https://9etscore.pages.dev';
const String privacyPolicyUrl = '$siteBase/privacy';
const String termsUrl = '$siteBase/terms';
/// The 9etScore notify Worker. The Send feedback box posts here.
const String notifyBase =
    'https://9etscore-notify.godstimesampsonsunju.workers.dev';
const String playStoreUrl = '';

/// Shown on the Settings screen. Keep in step with `version:` in pubspec.yaml.
const String appVersion = '1.0.0';

/// Competitions offered first in "Choose competitions" (ESPN codes).
const List<LeagueInfo> popularCompetitions = [
  LeagueInfo('eng.1', 'Premier League', 'EPL'),
  LeagueInfo('uefa.champions', 'Champions League', 'UCL'),
  LeagueInfo('uefa.europa', 'Europa League', 'UEL'),
  LeagueInfo('eng.2', 'Championship', 'ELC'),
  LeagueInfo('esp.1', 'La Liga', 'LL'),
  LeagueInfo('ita.1', 'Serie A', 'SA'),
  LeagueInfo('ger.1', 'Bundesliga', 'BL'),
  LeagueInfo('fra.1', 'Ligue 1', 'L1'),
  LeagueInfo('nga.1', 'NPFL (Nigeria)', 'NPFL'),
  LeagueInfo('eng.fa', 'FA Cup', 'FAC'),
  LeagueInfo('caf.champions', 'CAF Champions League', 'CAF'),
  LeagueInfo('caf.nations', 'Africa Cup of Nations', 'AFCON'),
  LeagueInfo('uefa.europa.conf', 'Conference League', 'UECL'),
  LeagueInfo('fifa.world', 'FIFA World Cup', 'WC'),
  LeagueInfo('ned.1', 'Eredivisie', 'ERE'),
  LeagueInfo('por.1', 'Primeira Liga', 'PPL'),
  LeagueInfo('usa.1', 'MLS', 'MLS'),
  LeagueInfo('esp.copa_del_rey', 'Copa del Rey', 'CDR'),
  LeagueInfo('eng.league_cup', 'EFL Cup', 'EFL'),
];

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
