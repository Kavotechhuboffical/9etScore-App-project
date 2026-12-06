import 'package:flutter/material.dart';

import 'match_tile.dart';
import '../theme.dart';

/// ESPN's numeric id for each competition logo (the league code alone does
/// not work in the logo address). Unknown codes show the grey shield.
const Map<String, int> _logoIds = {
  'eng.1': 23,
  'eng.2': 24,
  'eng.fa': 40,
  'eng.league_cup': 41,
  'esp.1': 15,
  'esp.copa_del_rey': 80,
  'ita.1': 12,
  'ger.1': 10,
  'fra.1': 9,
  'ned.1': 11,
  'por.1': 14,
  'usa.1': 19,
  'uefa.champions': 2,
  'uefa.europa': 2310,
  'uefa.europa.conf': 20296,
  'fifa.world': 4,
};

/// Address of a competition logo, or null if we do not know its id.
String? leagueLogoUrl(String code) {
  final id = _logoIds[code];
  if (id == null) return null;
  // The "-dark" set is made for dark backgrounds (dark crests stay visible).
  final set = C.dark ? '500-dark' : '500';
  return 'https://a.espncdn.com/i/leaguelogos/soccer/$set/$id.png';
}

/// Small competition logo. Reuses the team crest loader, so it is saved on
/// the phone, retries on weak networks and falls back to the shield.
class LeagueLogo extends StatelessWidget {
  final String code;
  final double size;
  const LeagueLogo(this.code, {super.key, this.size = 20});

  @override
  Widget build(BuildContext context) =>
      TeamLogo(leagueLogoUrl(code), size: size);
}
