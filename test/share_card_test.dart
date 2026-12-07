import 'package:flutter_test/flutter_test.dart';
import 'package:getscore/models.dart';
import 'package:getscore/widgets/share_card.dart';

MatchItem _m(String state, String detail, {String? h, String? a}) => MatchItem(
      id: '1',
      home: const Team('1', 'Home FC', null),
      away: const Team('2', 'Away FC', null),
      homeScore: h,
      awayScore: a,
      state: state,
      detail: detail,
      clock: '',
      kickoff: DateTime(2026, 12, 6, 20, 45),
      leagueCode: 'eng.1',
    );

void main() {
  test('share text for a finished match', () {
    expect(shareText(_m('post', 'FT', h: '2', a: '1'), 'Premier League'),
        'Home FC 2-1 Away FC (FT)\nPremier League');
  });

  test('share text for a match that has not started', () {
    expect(shareText(_m('pre', ''), 'Premier League'),
        'Home FC vs Away FC\nPremier League');
  });
}
