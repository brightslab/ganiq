/// Extruded surfaces: the slab itself, pressable slabs, wells and glass.
library;

import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// User comfort settings that the design widgets respect.
class OmniFeel extends InheritedWidget {
  const OmniFeel({
    super.key,
    required this.haptics,
    required this.reduceMotion,
    required super.child,
  });
  final bool haptics;
  final bool reduceMotion;

  static OmniFeel? _of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<OmniFeel>();

  /// True when the app setting or the operating system asks for less motion.
  static bool still(BuildContext c) =>
      (_of(c)?.reduceMotion ?? false) || MediaQuery.disableAnimationsOf(c);

  static void tick(BuildContext c) {
    final feel = c.getInheritedWidgetOfExactType<OmniFeel>();
    if (feel?.haptics ?? true) HapticFeedback.lightImpact();
  }

  @override
  bool updateShouldNotify(OmniFeel old) =>
      haptics != old.haptics || reduceMotion != old.reduceMotion;
}

/// Paints a block with a visible side wall. [press] 0 = up, 1 = pushed in.
class SlabPainter extends CustomPainter {
  const SlabPainter({
    required this.paintwork,
    required this.depth,
    required this.radius,
    required this.rim,
    required this.shadow,
    this.press = 0,
    this.lift = 0,
    this.focusColor,
  });

  final Paintwork paintwork;
  final double depth;
  final double radius;
  final Color rim;
  final Color shadow;
  final double press;

  /// Hover brightening, 0–1.
  final double lift;
  final Color? focusColor;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(radius);
    final down = depth * press;
    final face = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, down, size.width, size.height - depth),
      r,
    );
    final wall = RRect.fromLTRBR(0, down, size.width, size.height, r);

    // Two flat offset shapes read as a soft shadow without a blur per key.
    final s = Paint()..color = shadow.withValues(alpha: shadow.a * 0.45);
    final drop = (depth - down) * 0.6 + 2;
    canvas
      ..drawRRect(wall.shift(Offset(0, drop)).inflate(1.5), s)
      ..drawRRect(wall.shift(Offset(0, drop * 0.5)), s)
      ..drawRRect(wall, Paint()..color = paintwork.side)
      ..drawRRect(
        face,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(paintwork.top, Colors.white, lift * 0.35)!,
              Color.lerp(paintwork.bottom, paintwork.top, lift * 0.35)!,
            ],
          ).createShader(face.outerRect),
      );

    // Lit edge, strongest at the top.
    final bounds = face.outerRect;
    canvas.drawRRect(
      face.deflate(0.9),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            rim.withValues(alpha: rim.a * 0.9),
            rim.withValues(alpha: 0),
          ],
        ).createShader(bounds),
    );

    if (focusColor != null) {
      canvas.drawRRect(
        face.inflate(3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = focusColor!,
      );
    }
  }

  @override
  bool shouldRepaint(SlabPainter old) =>
      press != old.press ||
      lift != old.lift ||
      paintwork != old.paintwork ||
      focusColor != old.focusColor ||
      shadow != old.shadow ||
      depth != old.depth ||
      radius != old.radius;
}

/// A static raised panel.
class Slab extends StatelessWidget {
  const Slab({
    super.key,
    required this.child,
    this.paintwork,
    this.depth = Depth.card,
    this.radius = Radii.card,
    this.padding = const EdgeInsets.all(Space.l),
  });
  final Widget child;
  final Paintwork? paintwork;
  final double depth;
  final double radius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    final paintwork = this.paintwork ?? c.neutral;
    return CustomPaint(
      painter: SlabPainter(
        paintwork: paintwork,
        depth: depth,
        radius: radius,
        rim: c.rim,
        shadow: c.shadow,
      ),
      child: Padding(
        padding: padding + EdgeInsets.only(bottom: depth),
        // Ink splashes paint on the nearest Material; without this one they
        // would land underneath the slab and never be seen.
        child: Material(
          type: MaterialType.transparency,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: paintwork.ink),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// A slab that physically sinks when pressed and springs back on release.
/// Works with touch, mouse, and keyboard (Tab, then Enter or Space).
class TactileButton extends StatefulWidget {
  const TactileButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.paintwork,
    this.depth = Depth.key,
    this.radius = Radii.key,
    this.padding = const EdgeInsets.symmetric(
      horizontal: Space.l,
      vertical: Space.m,
    ),
    this.semanticLabel,
    this.selected,
    this.expand = false,
    this.tooltip,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final Paintwork? paintwork;
  final double depth;
  final double radius;
  final EdgeInsets padding;
  final String? semanticLabel;

  /// Set for toggles and segments: a selected slab stays pushed in.
  final bool? selected;
  final bool expand;
  final String? tooltip;

  @override
  State<TactileButton> createState() => _TactileButtonState();
}

class _TactileButtonState extends State<TactileButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController(
    vsync: this,
    duration: Motion.press,
    reverseDuration: Motion.release,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _press,
    curve: Curves.easeOut,
    reverseCurve: Curves.easeInCubic,
  );
  bool _hover = false;
  bool _focus = false;

  bool get _enabled => widget.onPressed != null;

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  void _down() {
    if (!_enabled) return;
    OmniFeel.tick(context);
    _press.forward();
  }

  void _up() {
    if (mounted) _press.reverse();
  }

  Future<void> _fromKeyboard() async {
    if (!_enabled) return;
    _down();
    widget.onPressed!();
    await Future<void>.delayed(Motion.press);
    _up();
  }

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    final paintwork = widget.paintwork ?? c.neutral;
    final resting = (widget.selected ?? false) ? 0.7 : 0.0;
    final content = Padding(
      padding: widget.padding + EdgeInsets.only(bottom: widget.depth),
      child: DefaultTextStyle.merge(
        style: Theme.of(context).textTheme.labelLarge!
            .copyWith(color: paintwork.ink),
        child: IconTheme.merge(
          data: IconThemeData(color: paintwork.ink),
          child: widget.expand ? Center(child: widget.child) : widget.child,
        ),
      ),
    );
    Widget button = FocusableActionDetector(
      enabled: _enabled,
      mouseCursor: _enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onShowHoverHighlight: (v) => setState(() => _hover = v),
      onShowFocusHighlight: (v) => setState(() => _focus = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) => _fromKeyboard(),
        ),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
          onInvoke: (_) => _fromKeyboard(),
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: (_) => _down(),
        onTapUp: (_) => _up(),
        onTapCancel: _up,
        onTap: widget.onPressed,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _curve,
            builder: (context, child) {
              final p = lerpDouble(resting, 1, _curve.value.clamp(0, 1))!;
              return CustomPaint(
                painter: SlabPainter(
                  paintwork: paintwork,
                  depth: widget.depth,
                  radius: widget.radius,
                  rim: c.rim,
                  shadow: c.shadow,
                  press: p,
                  lift: _hover && _enabled ? 1 : 0,
                  focusColor: _focus ? c.focus : null,
                ),
                child: Transform.translate(
                  offset: Offset(0, widget.depth * p),
                  child: child,
                ),
              );
            },
            child: content,
          ),
        ),
      ),
    );
    button = Semantics(
      button: true,
      enabled: _enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: widget.onPressed,
      child: Opacity(opacity: _enabled ? 1 : 0.45, child: button),
    );
    return widget.tooltip == null
        ? button
        : Tooltip(
            message: widget.tooltip!,
            excludeFromSemantics: true,
            child: button,
          );
  }
}

/// A square slab with one icon.
class SlabIconButton extends StatelessWidget {
  const SlabIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.paintwork,
    this.selected,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Paintwork? paintwork;
  final bool? selected;

  @override
  Widget build(BuildContext context) => TactileButton(
    onPressed: onPressed,
    paintwork: paintwork,
    selected: selected,
    depth: Depth.chip,
    radius: Radii.field,
    // 48 px wide with the 20 px icon, the smallest comfortable target.
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: Space.m),
    semanticLabel: label,
    tooltip: label,
    child: Icon(icon, size: 20),
  );
}

/// A recessed area, the opposite of a slab. Holds inputs and readouts.
class Well extends StatelessWidget {
  const Well({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Space.m),
    this.radius = Radii.field,
    this.borderColor,
  });
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? c.wellEdge, width: 1.5),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.22, 1],
          colors: [
            Color.lerp(c.well, c.wellEdge, 0.55)!,
            c.well,
            Color.lerp(c.well, c.surface, 0.5)!,
          ],
        ),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Frosted glass. A backdrop blur is costly, so only the dock and tooltips
/// that float over other content use it.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = Radii.panel,
    this.padding = const EdgeInsets.all(Space.s),
  });
  final Widget child;
  final double radius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: [
          BoxShadow(
            color: c.shadow,
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: c.glass,
              borderRadius: shape,
              border: Border.all(color: c.rim, width: 1.2),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Static coloured light behind every screen.
class Ground extends StatelessWidget {
  const Ground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: CustomPaint(painter: _GroundPainter(c))),
        child,
      ],
    );
  }
}

class _GroundPainter extends CustomPainter {
  const _GroundPainter(this.c);
  final OmniColors c;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = c.ground);
    void light(Color color, Offset centre, double radius) {
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: centre, radius: radius)),
      );
    }

    final d = size.longestSide;
    light(c.glowA, Offset(size.width * 0.95, size.height * 0.02), d * 0.55);
    light(c.glowB, Offset(size.width * 0.02, size.height * 0.95), d * 0.6);
  }

  @override
  bool shouldRepaint(_GroundPainter old) => old.c != c;
}
