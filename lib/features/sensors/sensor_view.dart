import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../data/platform/native_bridge.dart';
import '../../design/tokens.dart';
import '../../design/widgets/slab.dart';

/// Listens to a phone sensor while on screen and explains when it is missing.
class SensorView extends StatefulWidget {
  const SensorView({
    super.key,
    required this.sensor,
    required this.missing,
    required this.onReading,
    required this.builder,
  });
  final MotionSensor sensor;
  final String missing;
  final void Function(List<double> reading) onReading;
  final WidgetBuilder builder;

  @override
  State<SensorView> createState() => _SensorViewState();
}

class _SensorViewState extends State<SensorView> {
  StreamSubscription<List<double>>? _readings;
  bool _started = false;
  bool _any = false;
  bool _failed = false;
  bool _refused = false;
  late bool _asking;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _asking = AppScope.of(context).native.motionNeedsTap;
    if (!_asking) _listen();
  }

  Future<void> _allow() async {
    final ok = await AppScope.of(context).native.allowMotion();
    if (!mounted) return;
    setState(() {
      _asking = !ok;
      _refused = !ok;
      if (ok) _listen();
    });
  }

  void _listen() {
    _readings = AppScope.of(context).native
        .motion(widget.sensor)
        .listen(
          (r) => setState(() {
            _any = true;
            widget.onReading(r);
          }),
          onError: (Object _) => setState(() => _failed = true),
        );
  }

  @override
  void dispose() {
    unawaited(_readings?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _asking
      ? Slab(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _refused
                    ? 'The sensors are switched off for this site. Close it, open '
                          'it again and choose Allow.'
                    : 'Your phone asks before a website can use its sensors. '
                          'Nothing is sent anywhere.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: Space.m),
              TactileButton(
                paintwork: Candy.aqua,
                onPressed: _allow,
                child: const Text('Turn on sensors'),
              ),
            ],
          ),
        )
      : _any && !_failed
      ? widget.builder(context)
      : Slab(
          child: Text(
            _failed ? widget.missing : 'Waiting for the sensor…',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        );
}

/// A round 3D dial that keeps its shape on any screen.
class Dial extends StatelessWidget {
  const Dial({super.key, required this.painter, required this.label});
  final CustomPainter painter;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    image: true,
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: (MediaQuery.sizeOf(context).height * 0.55).clamp(200, 380),
        ),
        child: AspectRatio(
          aspectRatio: 1,
          child: CustomPaint(painter: painter),
        ),
      ),
    ),
  );
}

/// The raised rim and recessed face shared by the compass and the level.
/// Returns the radius of the face.
double paintDial(Canvas canvas, Size size, OmniColors c, Paintwork rim) {
  final centre = size.center(Offset.zero);
  final radius = size.shortestSide / 2 - Depth.card;
  final box = Rect.fromCircle(center: centre, radius: radius);
  canvas
    ..drawCircle(
      centre + const Offset(0, Depth.card + 6),
      radius,
      Paint()
        ..color = c.shadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    )
    ..drawCircle(
      centre + const Offset(0, Depth.card),
      radius,
      Paint()..color = rim.side,
    )
    ..drawCircle(
      centre,
      radius,
      Paint()..shader = rim.gradient.createShader(box),
    );
  final face = radius * 0.88;
  canvas
    ..drawCircle(centre, face, Paint()..color = c.surface)
    ..drawCircle(
      centre,
      face,
      Paint()
        ..color = rim.side
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  return face;
}
