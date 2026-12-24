import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/math_engine/motion.dart';
import '../../core/registry/calculator_module.dart';
import '../../data/platform/native_bridge.dart';
import '../../design/tokens.dart';
import '../../design/widgets/slab.dart';
import '../shared/screen_frame.dart';
import 'sensor_view.dart';

final compassModule = CalculatorModule.custom(
  id: 'compass',
  title: 'Compass',
  subtitle: 'Which way you are facing',
  category: CalcCategory.everyday,
  icon: Icons.explore_rounded,
  keywords: const [
    'north', 'south', 'east', 'west', 'direction', 'heading', 'vastu', //
    'bearing',
  ],
  screen: (l) => CompassScreen(launch: l),
);

class CompassScreen extends StatefulWidget {
  const CompassScreen({super.key, required this.launch});
  final ModuleLaunch launch;
  @override
  State<CompassScreen> createState() => _CompassScreenState();
}

class _CompassScreenState extends State<CompassScreen> {
  final HeadingSmoother _smoother = HeadingSmoother();
  double _heading = 0;
  double _accuracy = 3;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ScreenFrame(
      title: compassModule.title,
      subtitle: compassModule.subtitle,
      module: widget.launch.module,
      child: PageBody(
        maxWidth: 520,
        children: [
          SensorView(
            sensor: MotionSensor.compass,
            missing: 'This phone has no compass sensor.',
            onReading: (r) {
              _heading = _smoother.add(r[0]);
              _accuracy = r[1];
            },
            builder: (context) {
              final point = compassPoint(_heading);
              final degrees = wholeHeading(_heading);
              final c = OmniColors.of(context);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Slab(
                    paintwork: Candy.tangerine,
                    child: Column(
                      children: [
                        Text(
                          '$degrees° ${point.short}',
                          style: t.headlineLarge!.copyWith(
                            color: Candy.tangerine.ink,
                          ),
                        ),
                        Text(
                          point.name,
                          style: t.titleMedium!.copyWith(
                            color: Candy.tangerine.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.l),
                  Dial(
                    label: 'Compass dial, facing ${point.name}',
                    painter: _CompassPainter(_heading, c, t.titleLarge!),
                  ),
                  const SizedBox(height: Space.l),
                  if (_accuracy < 2) ...[
                    Slab(
                      paintwork: Candy.sun,
                      child: Text(
                        'The reading may be off. Move the phone in a figure of '
                        'eight a few times, away from metal and magnets.',
                        style: t.bodyLarge!.copyWith(color: Candy.sun.ink),
                      ),
                    ),
                    const SizedBox(height: Space.l),
                  ],
                  Text(
                    'Hold the phone flat. Shows magnetic north, which is within '
                    'about 3° of true north across most of India but further off '
                    'in some countries. Magnetic cases disturb it.',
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

class _CompassPainter extends CustomPainter {
  _CompassPainter(this.heading, this.colors, this.text);
  final double heading;
  final OmniColors colors;
  final TextStyle text;

  @override
  void paint(Canvas canvas, Size size) {
    final face = paintDial(canvas, size, colors, Candy.tangerine);
    final north = Color.lerp(Candy.rose.bottom, colors.danger, 0.5)!;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..rotate(-heading * math.pi / 180);
    final tick = Paint()..strokeCap = StrokeCap.round;
    for (var d = 0; d < 360; d += 10) {
      final long = d % 90 == 0;
      tick
        ..color = d == 0 ? north : colors.inkMuted
        ..strokeWidth = long ? 4 : 2;
      canvas
        ..save()
        ..rotate(d * math.pi / 180)
        ..drawLine(
          Offset(0, -face * 0.94),
          Offset(0, -face * (long ? 0.82 : 0.88)),
          tick,
        )
        ..restore();
    }
    for (var d = 0; d < 360; d += 45) {
      final main = d % 90 == 0;
      final label = TextPainter(
        text: TextSpan(
          text: compassPoint(d.toDouble()).short,
          style: text.copyWith(
            color: d == 0
                ? north
                : main
                ? colors.ink
                : colors.inkMuted,
            fontSize: face * (main ? 0.17 : 0.1),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final at = Offset.fromDirection((d - 90) * math.pi / 180, face * 0.67);
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        // Letters stay upright while the card turns.
        ..rotate(heading * math.pi / 180);
      label
        ..paint(canvas, Offset(-label.width / 2, -label.height / 2))
        ..dispose();
      canvas.restore();
    }
    // The needle: a lit and a shaded half on each side.
    void half(double side, double tip, Color color) => canvas.drawPath(
      Path()
        ..moveTo(0, tip)
        ..lineTo(side, 0)
        ..lineTo(0, 0)
        ..close(),
      Paint()..color = color,
    );
    final w = face * 0.1;
    final l = face * 0.48;
    half(-w, -l, Candy.rose.bottom);
    half(w, -l, Candy.rose.side);
    half(-w, l, colors.neutral.side);
    half(w, l, colors.inkMuted);
    canvas
      ..drawCircle(Offset.zero, face * 0.05, Paint()..color = colors.ink)
      ..restore();

    // Fixed mark: the way the top of the phone points.
    final top = Offset(size.width / 2, size.height / 2 - face * 1.12);
    canvas.drawPath(
      Path()
        ..moveTo(top.dx, top.dy + face * 0.16)
        ..lineTo(top.dx - face * 0.08, top.dy)
        ..lineTo(top.dx + face * 0.08, top.dy)
        ..close(),
      Paint()..color = Candy.tangerine.ink,
    );
  }

  @override
  bool shouldRepaint(_CompassPainter old) =>
      old.heading != heading || old.colors != colors;
}
