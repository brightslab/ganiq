import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../core/registry/calculator_module.dart';
import '../design/tokens.dart';
import '../design/widgets/slab.dart';
import '../features/shared/form_screen.dart';

/// Pushes a screen that swings up into place on a spring.
Route<T> springRoute<T>(WidgetBuilder builder) => _SpringRoute<T>(builder);

class _SpringRoute<T> extends PageRouteBuilder<T> {
  _SpringRoute(WidgetBuilder builder)
    : super(
        transitionDuration: const Duration(milliseconds: 420),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (context, _, _) => builder(context),
        transitionsBuilder: (context, animation, _, child) =>
            _SwingUp(animation: animation, child: child),
      );
}

/// Animates a picture of the page rather than the live page, so blending a
/// whole screen of slabs stays cheap on phones.
class _SwingUp extends StatefulWidget {
  const _SwingUp({required this.animation, required this.child});
  final Animation<double> animation;
  final Widget child;

  @override
  State<_SwingUp> createState() => _SwingUpState();
}

class _SwingUpState extends State<_SwingUp> {
  final SnapshotController _snapshot = SnapshotController();

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_onStatus);
    _onStatus(widget.animation.status);
  }

  void _onStatus(AnimationStatus s) => _snapshot.allowSnapshotting =
      s == AnimationStatus.forward || s == AnimationStatus.reverse;

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onStatus);
    _snapshot.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = OmniFeel.still(context);
    return AnimatedBuilder(
      animation: widget.animation,
      child: SnapshotWidget(
        controller: _snapshot,
        mode: SnapshotMode.permissive,
        child: widget.child,
      ),
      builder: (context, child) {
        final a = still ? 1.0 : widget.animation.value;
        final v = widget.animation.status == AnimationStatus.reverse
            ? a
            : _SpringCurve.instance.transform(a);
        return Opacity(
          opacity: a.clamp(0, 1),
          child: Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0008)
              ..translateByDouble(0, (1 - v) * 60, 0, 1)
              ..rotateX((1 - v) * -0.18),
            child: child,
          ),
        );
      },
    );
  }
}

class _SpringCurve extends Curve {
  _SpringCurve._();
  static final instance = _SpringCurve._();
  final SpringSimulation _sim = SpringSimulation(Motion.spring, 0, 1, 0);
  @override
  double transformInternal(double t) => _sim.x(t * 0.75);
}

Future<void> openModule(
  BuildContext context,
  CalculatorModule module, {
  Map<String, Object?>? restored,
}) {
  final launch = ModuleLaunch(module, restored: restored);
  return Navigator.of(context).push(
    springRoute(
      (_) => module.screen?.call(launch) ?? FormScreen(launch: launch),
    ),
  );
}
