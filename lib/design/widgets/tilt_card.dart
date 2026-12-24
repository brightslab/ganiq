/// Dashboard cards that tip towards the pointer, with a raised 3D glyph.
library;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'slab.dart';

/// Tilts its child in perspective. Purely visual: taps go to the child.
class Tilt extends StatefulWidget {
  const Tilt({super.key, required this.builder});

  /// [tilt] runs from (-1,-1) to (1,1); use it to shift layers for parallax.
  final Widget Function(BuildContext context, Offset tilt) builder;

  @override
  State<Tilt> createState() => _TiltState();
}

class _TiltState extends State<Tilt> with SingleTickerProviderStateMixin {
  final ValueNotifier<Offset> _tilt = ValueNotifier(Offset.zero);
  late final AnimationController _spring = AnimationController.unbounded(
    vsync: this,
  )..addListener(() => _tilt.value = _from * _spring.value);
  Offset _from = Offset.zero;

  void _aim(Offset local) {
    final size = context.size;
    if (size == null || OmniFeel.still(context)) return;
    _spring.stop();
    _tilt.value = Offset(
      (local.dx / size.width * 2 - 1).clamp(-1, 1),
      (local.dy / size.height * 2 - 1).clamp(-1, 1),
    );
  }

  void _release([Object? _]) {
    if (_tilt.value == Offset.zero) return;
    _from = _tilt.value;
    _spring.animateWith(SpringSimulation(Motion.spring, 1, 0, 0));
  }

  @override
  void dispose() {
    _spring.dispose();
    _tilt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    opaque: false,
    onHover: (e) => _aim(e.localPosition),
    onExit: _release,
    child: Listener(
      onPointerDown: (e) => _aim(e.localPosition),
      onPointerUp: _release,
      onPointerCancel: _release,
      child: ValueListenableBuilder(
        valueListenable: _tilt,
        builder: (context, t, _) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0014)
            ..rotateX(-t.dy * Motion.maxTilt)
            ..rotateY(t.dx * Motion.maxTilt),
          child: widget.builder(context, t),
        ),
      ),
    ),
  );
}

/// Turns any [IconData] into a chunky extruded glyph, so modules get a 3D
/// icon without supplying artwork.
class ExtrudedIcon extends StatelessWidget {
  const ExtrudedIcon(
    this.icon, {
    super.key,
    required this.paintwork,
    this.size = 52,
    this.depth = 7,
    this.onNeutral = false,
  });
  final IconData icon;
  final Paintwork paintwork;
  final double size;
  final int depth;

  /// Colours the face too, for icons standing on a white or dark slab.
  final bool onNeutral;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size + depth),
      painter: _GlyphPainter(icon, paintwork, size, depth, onNeutral),
    ),
  );
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(
    this.icon,
    this.paintwork,
    this.size,
    this.depth,
    this.onNeutral,
  );
  final bool onNeutral;
  final IconData icon;
  final Paintwork paintwork;
  final double size;
  final int depth;

  void _draw(Canvas canvas, Offset at, Paint fill) {
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
          height: 1,
          foreground: fill,
        ),
      ),
    )..layout();
    painter.paint(canvas, at);
    painter.dispose();
  }

  @override
  void paint(Canvas canvas, Size _) {
    final side = Paint()..color = paintwork.side;
    for (var i = depth; i > 0; i--) {
      _draw(canvas, Offset(i * 0.55, i.toDouble()), side);
    }
    _draw(
      canvas,
      Offset.zero,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: onNeutral
              ? [paintwork.top, paintwork.bottom]
              : [Colors.white, Color.lerp(paintwork.top, Colors.white, 0.55)!],
        ).createShader(Offset.zero & Size.square(size)),
    );
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      icon != old.icon ||
      paintwork != old.paintwork ||
      size != old.size ||
      onNeutral != old.onNeutral;
}
