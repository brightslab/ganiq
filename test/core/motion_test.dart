import 'package:flutter_test/flutter_test.dart';
import 'package:omnicalc/core/math_engine/motion.dart';
import 'package:omnicalc/features/modules.dart';

void main() {
  test('headings name the nearest point and wrap round', () {
    for (final (h, short, whole) in [
      (0.0, 'N', 0),
      (22.4, 'N', 22),
      (22.6, 'NE', 23),
      (90.0, 'E', 90),
      (225.0, 'SW', 225),
      (337.6, 'N', 338),
      (359.6, 'N', 0),
    ]) {
      expect(compassPoint(h).short, short);
      expect(wholeHeading(h), whole);
    }
  });

  test('smoothing crosses north the short way', () {
    final s = HeadingSmoother()..add(350);
    for (var i = 0; i < 4; i++) {
      final h = s.add(10);
      expect(h > 350 || h <= 10, isTrue, reason: '$h');
    }
    for (var i = 0; i < 60; i++) {
      s.add(10);
    }
    expect(s.add(10), closeTo(10, 0.01));
  });

  test('lying flat', () {
    final t = Tilt.from(0.85498, 0, 9.77267)!; // 5° up on the right
    expect(t.right, closeTo(5, 0.001));
    expect(t.top, closeTo(0, 0.001));
    expect(t.isFlat(before: false), isTrue);
    expect(combinedTilt(3, 4), closeTo(5.00293, 0.0001));
    expect(combinedTilt(0, -2), closeTo(2, 1e-9));
  });

  test('standing on each edge', () {
    // 2° higher on the side that is to the right as you look at it.
    const big = 9.80402;
    const small = 0.34236;
    for (final (right, top, quarter) in [
      (small, big, 0),
      (big, -small, 1),
      (-small, -big, 2),
      (-big, small, 3),
    ]) {
      final t = Tilt.from(right, top, 0)!;
      expect(t.edge, closeTo(2, 0.001), reason: 'quarter $quarter');
      expect(t.quarter, quarter);
      expect(t.isFlat(before: true), isFalse);
    }
  });

  test('slope over a metre, and nonsense readings', () {
    expect(risePerMetre(45), closeTo(1000, 1e-6));
    expect(risePerMetre(-1), closeTo(17.455, 0.001));
    expect(risePerMetre(89), isNull);
    expect(Tilt.from(0, 0, 0), isNull);
    expect(Tilt.from(double.nan, 0, 9), isNull);
  });

  test('compass and level are on phones only', () {
    for (final id in ['compass', 'level']) {
      expect(buildRegistry(onPhone: true).find(id), isNotNull);
      expect(buildRegistry(onPhone: false).find(id), isNull);
    }
  });
}
