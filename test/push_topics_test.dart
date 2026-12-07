import 'package:flutter_test/flutter_test.dart';
import 'package:getscore/push.dart';

void main() {
  test('topic names', () {
    expect(teamTopic('86'), 't_86');
    expect(alertTopic('goal'), 'a_goal');
  });

  test('topicDiff adds new and removes old', () {
    final d = topicDiff({'t_1', 'a_goal'}, {'t_1', 't_2'});
    expect(d.add, {'t_2'});
    expect(d.remove, {'a_goal'});
  });

  test('topicDiff with nothing to do', () {
    final d = topicDiff({'t_1'}, {'t_1'});
    expect(d.add, isEmpty);
    expect(d.remove, isEmpty);
  });
}
