import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/math_engine/motion.dart';
import '../../core/registry/calculator_module.dart';
import '../../data/platform/native_bridge.dart';
import '../../design/tokens.dart';
import '../../design/widgets/controls.dart';
import '../../design/widgets/slab.dart';
import '../shared/screen_frame.dart';
import 'sensor_view.dart';

final levelModule = CalculatorModule.custom(
  id: 'level',
  title: 'Level',
  subtitle: 'Check shelves, tables and slopes',
  category: CalcCategory.everyday,
  icon: Icons.straighten_rounded,
  keywords: const [
    'spirit level', 'bubble', 'spirit', 'flat', 'slope', 'angle', 'tilt', //
    'incline', 'measure', 'leveller',
  ],
  screen: (l) => LevelScreen(launch: l),
);

class LevelScreen extends StatefulWidget {
  const LevelScreen({super.key, required this.launch});
  final ModuleLaunch launch;
  @override
  State<LevelScreen> createState() => _LevelScreenState();
}

class _LevelScreenState extends State<LevelScreen> {
  /// Close enough: 0.3° is 5 mm over a metre.
  static const _close = 0.3;

  final List<double> _pull = [];
  Tilt? _tilt;
  bool _flat = true;
  bool _wasLevel = false;

  void _read(List<double> r) {
    // A little averaging steadies the bubble without making it slow.
    if (_pull.isEmpty) {
      _pull.addAll(r);
    } else {
      for (var i = 0; i < 3; i++) {
        _pull[i] += (r[i] - _pull[i]) * 0.3;
      }
    }
    final tilt = Tilt.from(_pull[0], _pull[1], _pull[2]);
    if (tilt == null) return;
    _tilt = tilt;
    _flat = tilt.isFlat(before: _flat);
    final level = _off.abs() <= _close;
    if (level && !_wasLevel && AppScope.of(context).settings.haptics) {
      unawaited(HapticFeedback.lightImpact());
    }
    _wasLevel = level;
  }

  double get _right => _tilt!.right - AppScope.of(context).settings.levelZeroX;
  double get _top => _tilt!.top - AppScope.of(context).settings.levelZeroY;
  double get _off => _flat ? combinedTilt(_right, _top) : _tilt!.edge;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = OmniColors.of(context);
    final settings = AppScope.of(context).settings;
    final corrected = settings.levelZeroX != 0 || settings.levelZeroY != 0;
    return ScreenFrame(
      title: levelModule.title,
      subtitle: levelModule.subtitle,
      module: widget.launch.module,
      child: PageBody(
        maxWidth: 520,
        children: [
          SensorView(
            sensor: MotionSensor.level,
            missing: 'This phone has no tilt sensor.',
            onReading: _read,
            builder: (context) {
              if (_tilt == null) return const SizedBox.shrink();
              final off = _off.abs();
              final level = off <= _close;
              final rise = risePerMetre(off);
              final paint = level ? Candy.lime : Candy.tangerine;
              final angle = '${off.toStringAsFixed(1)}°';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Slab(
                    paintwork: paint,
                    child: Column(
                      children: [
                        Text(
                          angle,
                          style: t.headlineLarge!.copyWith(color: paint.ink),
                        ),
                        Text(
                          level
                              ? 'Level'
                              : rise == null
                              ? 'Close to vertical'
                              : 'Rises ${rise.round()} mm over a metre',
                          textAlign: TextAlign.center,
                          style: t.titleMedium!.copyWith(color: paint.ink),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.l),
                  Dial(
                    label: level ? 'Bubble centred' : 'Bubble off centre',
                    painter: _flat
                        ? _RoundLevelPainter(_right, _top, level, c)
                        : _EdgeLevelPainter(
                            _tilt!.edge,
                            _tilt!.quarter,
                            level,
                            c,
                          ),
                  ),
                  const SizedBox(height: Space.l),
                  if (_flat)
                    Wrap(
                      spacing: Space.s,
                      runSpacing: Space.s,
                      children: [
                        TactileButton(
                          depth: Depth.chip,
                          // A real surface is never this far out; the phone's
                          // own error is a degree or two.
                          onPressed:
                              _tilt!.right.abs() > 5 || _tilt!.top.abs() > 5
                              ? null
                              : () {
                                  settings.update((s) {
                                    s
                                      ..levelZeroX = _tilt!.right
                                      ..levelZeroY = _tilt!.top;
                                  });
                                  showNote(context, 'This is now zero');
                                },
                          child: const Text('Set this as zero'),
                        ),
                        if (corrected)
                          TactileButton(
                            depth: Depth.chip,
                            onPressed: () => settings.update((s) {
                              s
                                ..levelZeroX = 0
                                ..levelZeroY = 0;
                            }),
                            child: const Text('Undo'),
                          ),
                      ],
                    ),
                  const SizedBox(height: Space.l),
                  Text(
                    'Lay the phone on its back for a table or floor, or stand it '
                    'on an edge for a shelf or picture. The bubble moves to the '
                    'higher side. A camera bump or case can tilt the phone: put '
                    'it on something you know is level and set that as zero.',
                    style: t.bodySmall,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

void _bubble(Canvas canvas, Offset at, double radius, bool level) {
  final paint = level ? Candy.lime : Candy.tangerine;
  final box = Rect.fromCircle(center: at, radius: radius);
  canvas
    ..drawCircle(
      at + Offset(0, radius * 0.18),
      radius,
      Paint()..color = paint.side,
    )
    ..drawCircle(at, radius, Paint()..shader = paint.gradient.createShader(box))
    ..drawOval(
      Rect.fromCenter(
        center: at - Offset(radius * 0.3, radius * 0.42),
        width: radius * 0.6,
        height: radius * 0.32,
      ),
      Paint()..color = const Color(0xB3FFFFFF),
    );
}

/// 10° reaches the rim; more is held there.
double _reach(double degrees) => (degrees / 10).clamp(-1.0, 1.0);

class _RoundLevelPainter extends CustomPainter {
  _RoundLevelPainter(this.right, this.top, this.level, this.colors);
  final double right;
  final double top;
  final bool level;
  final OmniColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final face = paintDial(canvas, size, colors, colors.neutral);
    final centre = size.center(Offset.zero);
    final line = Paint()
      ..color = colors.inkMuted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final r = face * 0.2;
    canvas
      ..drawLine(centre - Offset(face, 0), centre + Offset(face, 0), line)
      ..drawLine(centre - Offset(0, face), centre + Offset(0, face), line)
      ..drawCircle(centre, face * 0.62, line);
    var at = Offset(right, -top) / 10;
    if (at.distance > 1) at = at / at.distance;
    _bubble(canvas, centre + at * (face - r), r, level);
    canvas.drawCircle(
      centre,
      r * 1.12,
      line
        ..color = colors.ink
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_RoundLevelPainter old) =>
      old.right != right ||
      old.top != top ||
      old.level != level ||
      old.colors != colors;
}

class _EdgeLevelPainter extends CustomPainter {
  _EdgeLevelPainter(this.edge, this.quarter, this.level, this.colors);
  final double edge;
  final int quarter;
  final bool level;
  final OmniColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(quarter * math.pi / 2);
    final w = size.shortestSide * 0.94;
    final h = size.shortestSide * 0.3;
    final tube = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      Radius.circular(h / 2),
    );
    final r = h * 0.36;
    canvas
      ..drawRRect(
        tube.shift(const Offset(0, Depth.card)),
        Paint()..color = colors.neutral.side,
      )
      ..drawRRect(
        tube,
        Paint()..shader = colors.neutral.gradient.createShader(tube.outerRect),
      )
      ..drawRRect(tube.deflate(h * 0.08), Paint()..color = colors.surface);
    _bubble(canvas, Offset(_reach(edge) * (w / 2 - h * 0.5), 0), r, level);
    final mark = Paint()
      ..color = colors.ink
      ..strokeWidth = 3;
    for (final x in [-r * 1.15, r * 1.15]) {
      canvas.drawLine(Offset(x, -h * 0.42), Offset(x, h * 0.42), mark);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EdgeLevelPainter old) =>
      old.edge != edge ||
      old.quarter != quarter ||
      old.level != level ||
      old.colors != colors;
}
