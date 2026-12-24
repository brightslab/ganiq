/// Turns phone sensor readings into headings and slopes.
library;

import 'dart:math' as math;

const double _degrees = 180 / math.pi;

const _points = [
  ('N', 'North'), ('NE', 'North-east'), ('E', 'East'), ('SE', 'South-east'), //
  ('S', 'South'), ('SW', 'South-west'), ('W', 'West'), ('NW', 'North-west'),
];

/// The nearest of the eight compass points.
({String short, String name}) compassPoint(double heading) {
  final p = _points[(heading / 45).round() % 8];
  return (short: p.$1, name: p.$2);
}

/// Whole degrees from 0 to 359.
int wholeHeading(double heading) => heading.round() % 360;

/// Averages headings without the jump between 359° and 0°.
class HeadingSmoother {
  double _x = 0;
  double _y = 0;
  bool _started = false;

  double add(double heading) {
    final a = heading / _degrees;
    final weight = _started ? 0.25 : 1.0;
    _started = true;
    _x += (math.cos(a) - _x) * weight;
    _y += (math.sin(a) - _y) * weight;
    return (math.atan2(_y, _x) * _degrees + 360) % 360;
  }
}

/// How a phone lies, from gravity along its screen's right, top and front.
class Tilt {
  const Tilt._(this.right, this.top, this.edge, this.quarter, this.front);

  /// Null when the reading makes no sense, such as in free fall.
  static Tilt? from(double right, double top, double front) {
    final pull = math.sqrt(right * right + top * top + front * front);
    if (!pull.isFinite || pull < 1) return null;
    final around = math.atan2(right, top) * _degrees;
    final quarter = (around / 90).round();
    return Tilt._(
      math.asin((right / pull).clamp(-1.0, 1.0)) * _degrees,
      math.asin((top / pull).clamp(-1.0, 1.0)) * _degrees,
      around - quarter * 90,
      quarter % 4,
      (front / pull).clamp(-1.0, 1.0),
    );
  }

  /// Lying flat: degrees by which the right and top sides are higher.
  final double right;
  final double top;

  /// Standing on an edge: degrees off level, positive when its right is higher.
  final double edge;

  /// Quarter turns clockwise from the screen's top to the side facing up.
  final int quarter;

  /// 1 with the screen facing up, 0 when upright, -1 facing down.
  final double front;

  /// Flat or on an edge, keeping the current choice while in between.
  bool isFlat({required bool before}) => front.abs() > (before ? 0.6 : 0.8);
}

/// The slope of a surface tilted both ways.
double combinedTilt(double right, double top) {
  final x = math.sin(right / _degrees);
  final y = math.sin(top / _degrees);
  return math.asin(math.sqrt(x * x + y * y).clamp(0.0, 1.0)) * _degrees;
}

/// Rise in millimetres over one metre, or null when close to vertical.
double? risePerMetre(double degrees) =>
    degrees.abs() > 80 ? null : math.tan(degrees.abs() / _degrees) * 1000;
