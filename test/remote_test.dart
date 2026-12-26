import 'package:flutter_test/flutter_test.dart';
import 'package:getscore/remote.dart';

void main() {
  test('controls are read and kept in range', () {
    final c = AppConfig.fromJson({'adsOn': false, 'gapMinutes': 500, 'minBuild': 60});
    expect(c.adsOn, false);
    expect(c.gapMinutes, 60);
    expect(c.blocks(59), true);
    expect(c.blocks(60), false);
    expect(c.blocks(0), false);
  });

  test('a bad answer changes nothing', () {
    final c = AppConfig.fromJson({});
    expect(c.adsOn, true);
    expect(c.gapMinutes, 1);
    expect(c.minBuild, 0);
  });
}
