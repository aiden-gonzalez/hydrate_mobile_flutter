import 'package:flutter_test/flutter_test.dart';
import 'package:hydrate_mobile_flutter/src/utils/calc.dart';

void main() {
  test('formatDistance rounds to meters, then switches to kilometers', () {
    expect(formatDistance(906.35), '906 m');
    expect(formatDistance(999.4), '999 m');
    expect(formatDistance(1000), '1.0 km');
    expect(formatDistance(12345), '12.3 km');
  });
}
