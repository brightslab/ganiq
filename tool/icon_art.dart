/// The app icon: an ocean-coloured O around two glowing bars that make an
/// equals sign, on midnight blue. All sizes are fractions of the side [s].
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const _ring = [
  Color(0xFF35D6D0),
  Color(0xFF3C8CF0),
  Color(0xFF6C63E8),
  Color(0xFF3C8CF0),
  Color(0xFF35D6D0),
];
const _bars = [
  (.418, -.022, Color(0xFF00F0D8)),
  (.55, .022, Color(0xFFFFC400)),
];

Color _dark(Color c, double by) => Color.lerp(c, Colors.black, by)!;

/// Midnight blue, filling the whole square.
void paintBackground(Canvas c, double s) {
  final all = Rect.fromLTWH(0, 0, s, s);
  c.drawRect(
    all,
    Paint()
      ..shader = const RadialGradient(
        center: Alignment(-.35, -.5),
        radius: 1.25,
        colors: [Color(0xFF121B3A), Color(0xFF03040C)],
      ).createShader(all),
  );
}

Path _ringPath(double s) {
  final centre = Offset(.5 * s, .485 * s);
  return Path()
    ..fillType = PathFillType.evenOdd
    ..addOval(Rect.fromCircle(center: centre, radius: .341 * s))
    ..addOval(Rect.fromCircle(center: centre, radius: .269 * s));
}

Path _barPath(double s, double y, double dx) => Path()
  ..addRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset((.5 + dx) * s, y * s),
        width: .335 * s,
        height: .084 * s,
      ),
      Radius.circular(.035 * s),
    ),
  );

/// The ring and bars on a clear background.
void paintGlyph(Canvas c, double s) {
  Shader sweep(double dark) => SweepGradient(
    transform: const GradientRotation(-math.pi * .75),
    colors: [for (final x in _ring) _dark(x, dark)],
  ).createShader(Rect.fromLTWH(0, -s * .015, s, s));
  void side(Path p, double depth, Paint paint) {
    for (var d = depth * s; d > 0; d -= s * .004) {
      c.drawPath(p.shift(Offset(0, d)), paint);
    }
  }

  final ring = _ringPath(s);
  c.drawPath(
    ring,
    Paint()
      ..shader = sweep(.1)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .02),
  );
  side(ring, .034, Paint()..shader = sweep(.62));
  c.drawPath(ring, Paint()..shader = sweep(0));

  for (final (y, dx, color) in _bars) {
    final bar = _barPath(s, y, dx);
    for (final (blur, alpha) in [(.055, .5), (.022, .7)]) {
      c.drawPath(
        bar,
        Paint()
          ..color = color.withValues(alpha: alpha)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * blur),
      );
    }
    side(bar, .02, Paint()..color = _dark(color, .45));
    c.drawPath(
      bar,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, .6)!, color],
        ).createShader(bar.getBounds()),
    );
  }
}

/// One flat shape, which Android 13 and later can tint to match the wallpaper.
void paintOutline(Canvas c, double s) {
  final white = Paint()..color = Colors.white;
  c.drawPath(_ringPath(s), white);
  for (final (y, dx, _) in _bars) {
    c.drawPath(_barPath(s, y, dx), white);
  }
}
