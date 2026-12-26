import 'package:flutter_test/flutter_test.dart';
import 'package:getscore/push_open.dart';

void main() {
  test('matchIdOf reads the match id', () {
    expect(matchIdOf({'matchId': '401', 'type': 'goal'}), '401');
  });

  test('matchIdOf ignores empty, missing and test ids', () {
    expect(matchIdOf({}), isNull);
    expect(matchIdOf({'matchId': ''}), isNull);
    expect(matchIdOf({'matchId': 'test'}), isNull);
  });

  test('a tap on the owner message opens only safe places', () {
    expect(pushTargetOf({'open': 'tables'}), 'tables');
    expect(pushTargetOf({'open': 'play'}), 'play');
    expect(pushTargetOf({'open': 'link', 'url': 'https://x.com/a'}), 'https://x.com/a');
    expect(pushTargetOf({'open': 'link', 'url': 'intent://x'}), null);
    expect(pushTargetOf({}), null);
  });
}
