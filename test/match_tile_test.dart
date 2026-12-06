import 'package:flutter_test/flutter_test.dart';
import 'package:fulltime/widgets/match_tile.dart';

void main() {
  test('goalsOf reads scores and ignores bad values', () {
    expect(goalsOf('2'), 2);
    expect(goalsOf(null), 0);
    expect(goalsOf(''), 0);
    expect(goalsOf('x'), 0);
  });
}
