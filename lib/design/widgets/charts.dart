/// Extruded charts drawn with canvas primitives: ring, columns and gauge.
///
/// Values arrive as doubles for drawing only; labels come pre-formatted.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'slab.dart';

Color _shade(Color c, double amount) => Color.lerp(c, Colors.black, amount)!;

/// 25.0 → 25, 18.5 → 18.5.
String _plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

Color _tint(Color c, double amount) => Color.lerp(c, Colors.white, amount)!;

/// Runs [builder] with 0→1 on first show, and again when [replayKey] changes.
class _Grow extends StatelessWidget {
  const _Grow({required this.builder});
  final Widget Function(BuildContext, double t) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: OmniFeel.still(context) ? 1 : 0, end: 1),
    duration: OmniFeel.still(context) ? Duration.zero : Motion.settle,
    curve: Curves.easeOutCubic,
    builder: (context, t, _) => builder(context, t),
  );
}

class RingDatum {
  const RingDatum(this.label, this.value, this.valueText);
  final String label;
  final double value;
  final String valueText;
}

/// A thick ring seen at an angle. Hover or tap a slice to lift it.
class Ring3D extends StatefulWidget {
  const Ring3D({super.key, required this.data});
  final List<RingDatum> data;

  @override
  State<Ring3D> createState() => _Ring3DState();
}

class _Ring3DState extends State<Ring3D> {
  int? _active;

  double get _total => widget.data.fold(0, (a, d) => a + math.max(0, d.value));

  void _pick(Offset p, Size size) {
    final g = _RingPainter.geometry(size);
    final dx = p.dx - g.centre.dx;
    final dy = (p.dy - g.centre.dy) / _RingPainter.squash;
    final r = math.sqrt(dx * dx + dy * dy);
    int? hit;
    if (r > g.radius - g.band && r < g.radius + g.band && _total > 0) {
      var angle = math.atan2(dy, dx) + math.pi / 2;
      if (angle < 0) angle += math.pi * 2;
      var acc = 0.0;
      for (var i = 0; i < widget.data.length; i++) {
        acc += math.max(0, widget.data[i].value) / _total * math.pi * 2;
        if (angle <= acc) {
          hit = i;
          break;
        }
      }
    }
    if (hit != _active) setState(() => _active = hit);
  }

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    final t = Theme.of(context).textTheme;
    String share(RingDatum d) => _total <= 0
        ? '0%'
        : '${(math.max(0, d.value) / _total * 100).toStringAsFixed(1)}%';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: 190,
            child: LayoutBuilder(
              builder: (context, box) {
                final size = box.biggest;
                return MouseRegion(
                  onHover: (e) => _pick(e.localPosition, size),
                  onExit: (_) => setState(() => _active = null),
                  child: GestureDetector(
                    onTapDown: (e) => _pick(e.localPosition, size),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: _Grow(
                            builder: (context, v) => CustomPaint(
                              painter: _RingPainter(
                                values: [for (final d in widget.data) d.value],
                                colors: c.series,
                                empty: c.wellEdge,
                                shadow: c.shadow,
                                active: _active,
                                grow: v,
                              ),
                            ),
                          ),
                        ),
                        if (_active != null && _active! < widget.data.length)
                          IgnorePointer(
                            child: Text(
                              share(widget.data[_active!]),
                              style: t.titleLarge,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: Space.s),
        for (final (i, d) in widget.data.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: MergeSemantics(
              child: Row(
                children: [
                  Swatch(c.series[i % c.series.length]),
                  const SizedBox(width: Space.s),
                  Expanded(child: Text(d.label, style: t.bodyMedium)),
                  Text(
                    d.valueText,
                    style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w700),
                  ),
                  SizedBox(
                    width: 62,
                    child: Text(
                      share(d),
                      textAlign: TextAlign.end,
                      style: t.bodyMedium!.copyWith(color: c.inkMuted),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class Swatch extends StatelessWidget {
  const Swatch(this.color, {super.key});
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 14,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_tint(color, 0.35), color],
        ),
        boxShadow: [
          BoxShadow(color: _shade(color, 0.4), offset: const Offset(0, 2)),
        ],
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.values,
    required this.colors,
    required this.empty,
    required this.shadow,
    required this.active,
    required this.grow,
  });
  final List<double> values;
  final List<Color> colors;
  final Color empty;
  final Color shadow;
  final int? active;
  final double grow;

  static const double squash = 0.62;
  static const double thickness = 20;

  static ({Offset centre, double radius, double band}) geometry(Size s) {
    final outer = math.min(
      s.width / 2 - 8,
      (s.height - thickness - 14) / 2 / squash,
    );
    final band = outer * 0.38;
    return (
      centre: Offset(s.width / 2, (s.height - thickness) / 2),
      radius: outer - band / 2,
      band: band,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final g = geometry(size);
    final box = Rect.fromCircle(center: Offset.zero, radius: g.radius);
    final total = values.fold(0.0, (a, v) => a + math.max(0, v));

    void arc(double lift, double start, double sweep, Paint p) {
      canvas
        ..save()
        ..translate(g.centre.dx, g.centre.dy - lift)
        ..scale(1, squash)
        ..drawArc(box, start, sweep, false, p)
        ..restore();
    }

    Paint stroke(Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = g.band
      ..color = c;

    arc(-thickness - 6, 0, math.pi * 2, stroke(shadow));
    if (total <= 0) {
      arc(0, 0, math.pi * 2, stroke(empty));
      return;
    }

    final slices = <(int, double, double)>[];
    var at = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = math.max(0, values[i]) / total * math.pi * 2 * grow;
      if (sweep > 0) slices.add((i, at, sweep));
      at += sweep;
    }
    // Walls bottom-up, then faces, so nearer slices never hide faces.
    for (var layer = -thickness; layer < 0; layer += 2) {
      for (final (i, start, sweep) in slices) {
        arc(
          layer + (i == active ? 7 : 0),
          start,
          sweep,
          stroke(_shade(colors[i % colors.length], 0.38)),
        );
      }
    }
    for (final (i, start, sweep) in slices) {
      final color = colors[i % colors.length];
      final face = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = g.band
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_tint(color, 0.38), color],
        ).createShader(box.inflate(g.band / 2));
      arc(i == active ? 7 : 0, start, sweep, face);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => true;
}

class ColumnDatum {
  const ColumnDatum(this.label, this.values, this.valueTexts);
  final String label;
  final List<double> values;
  final List<String> valueTexts;
}

/// Stacked 3D columns with a readout that follows the pointer.
class Columns3D extends StatefulWidget {
  const Columns3D({
    super.key,
    required this.series,
    required this.data,
    required this.axisLabel,
  });
  final List<String> series;
  final List<ColumnDatum> data;
  final String Function(double value) axisLabel;

  @override
  State<Columns3D> createState() => _Columns3DState();
}

class _Columns3DState extends State<Columns3D> {
  int? _picked;
  static const double _axis = 58;

  void _pick(double x, double width) {
    final slot = (width - _axis) / widget.data.length;
    final i = ((x - _axis) / slot).floor().clamp(0, widget.data.length - 1);
    if (i != _picked) setState(() => _picked = i);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.data.isEmpty) return const SizedBox.shrink();
    final c = OmniColors.of(context);
    final t = Theme.of(context).textTheme;
    final shown =
        widget.data[(_picked ?? widget.data.length - 1).clamp(
          0,
          widget.data.length - 1,
        )];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Fixed readout rather than a floating bubble: it never covers the
        // columns under a finger.
        Wrap(
          spacing: Space.l,
          runSpacing: Space.xs,
          children: [
            Text(shown.label, style: t.titleMedium),
            for (final (i, name) in widget.series.indexed)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Swatch(c.series[i % c.series.length]),
                  const SizedBox(width: 6),
                  Text('$name ', style: t.bodyMedium),
                  Text(
                    shown.valueTexts[i],
                    style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: Space.s),
        ExcludeSemantics(
          child: SizedBox(
            height: 210,
            child: LayoutBuilder(
              builder: (context, box) => MouseRegion(
                onHover: (e) => _pick(e.localPosition.dx, box.maxWidth),
                child: GestureDetector(
                  onTapDown: (e) => _pick(e.localPosition.dx, box.maxWidth),
                  onHorizontalDragUpdate: (e) =>
                      _pick(e.localPosition.dx, box.maxWidth),
                  child: _Grow(
                    builder: (context, v) => CustomPaint(
                      size: box.biggest,
                      painter: _ColumnsPainter(
                        data: widget.data,
                        colors: c.series,
                        grid: c.wellEdge,
                        label: t.bodySmall!.copyWith(fontSize: 12.5),
                        axisLabel: widget.axisLabel,
                        picked: _picked,
                        axis: _axis,
                        grow: v,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ColumnsPainter extends CustomPainter {
  const _ColumnsPainter({
    required this.data,
    required this.colors,
    required this.grid,
    required this.label,
    required this.axisLabel,
    required this.picked,
    required this.axis,
    required this.grow,
  });
  final List<ColumnDatum> data;
  final List<Color> colors;
  final Color grid;
  final TextStyle label;
  final String Function(double) axisLabel;
  final int? picked;
  final double axis;
  final double grow;

  static double _niceStep(double max) {
    final raw = max / 4;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    for (final m in const [1, 2, 2.5, 5, 10]) {
      if (raw <= m * mag) return m * mag;
    }
    return 10 * mag;
  }

  void _text(Canvas canvas, String s, Offset at, {bool right = false}) {
    final p = TextPainter(
      text: TextSpan(text: s, style: label),
      textDirection: TextDirection.ltr,
    )..layout();
    p.paint(
      canvas,
      right ? at - Offset(p.width, 0) : at - Offset(p.width / 2, 0),
    );
    p.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    var peak = 0.0;
    for (final d in data) {
      peak = math.max(peak, d.values.fold(0.0, (a, v) => a + math.max(0, v)));
    }
    if (peak <= 0 || !peak.isFinite) return;
    final step = _niceStep(peak);
    final top = (peak / step).ceil() * step;
    const head = 16.0;
    final floor = size.height - 24;
    final scale = (floor - head) / top;

    final line = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var v = 0.0; v <= top + step / 2; v += step) {
      final y = floor - v * scale;
      canvas.drawLine(Offset(axis, y), Offset(size.width, y), line);
      _text(canvas, axisLabel(v), Offset(axis - 8, y - 9), right: true);
    }

    final slot = (size.width - axis) / data.length;
    final width = (slot * 0.62).clamp(1.5, 34.0);
    final deep = math.min(width * 0.42, 10.0);
    final every = math.max(1, (data.length * 44 / (size.width - axis)).ceil());

    for (var i = 0; i < data.length; i++) {
      final x = axis + slot * i + (slot - width - deep) / 2;
      final dim = picked != null && picked != i;
      var y = floor;
      var last = -1;
      for (var s = 0; s < data[i].values.length; s++) {
        final h = math.max(0.0, data[i].values[s]) * scale * grow;
        if (h <= 0) continue;
        last = s;
        final base = colors[s % colors.length];
        final front = Rect.fromLTRB(x, y - h, x + width, y);
        canvas
          ..drawRect(
            front,
            Paint()
              ..shader = LinearGradient(
                colors: [
                  _tint(base, dim ? 0.12 : 0.3),
                  dim ? _shade(base, 0.1) : base,
                ],
              ).createShader(front),
          )
          ..drawPath(
            Path()
              ..moveTo(x + width, y)
              ..lineTo(x + width + deep, y - deep * 0.6)
              ..lineTo(x + width + deep, y - h - deep * 0.6)
              ..lineTo(x + width, y - h)
              ..close(),
            Paint()..color = _shade(base, 0.4),
          );
        y -= h;
      }
      if (last >= 0) {
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..lineTo(x + deep, y - deep * 0.6)
            ..lineTo(x + width + deep, y - deep * 0.6)
            ..lineTo(x + width, y)
            ..close(),
          Paint()..color = _tint(colors[last % colors.length], 0.5),
        );
      }
      if (i % every == 0) {
        _text(canvas, data[i].label, Offset(x + (width + deep) / 2, floor + 5));
      }
    }
  }

  @override
  bool shouldRepaint(_ColumnsPainter old) => true;
}

/// Thin lines over time, with the last series in a muted colour. Tap or drag to
/// read the values at any point.
class LineChart extends StatefulWidget {
  const LineChart({
    super.key,
    required this.series,
    required this.data,
    required this.axisLabel,
  });
  final List<String> series;
  final List<ColumnDatum> data;
  final String Function(double value) axisLabel;

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart> {
  int? _picked;
  static const double _axis = 58;

  int get _last => widget.data.length - 1;

  void _pick(double x, double width) {
    final i = ((x - _axis) / (width - _axis - 8) * _last).round();
    final at = i.clamp(0, _last);
    if (at != _picked) setState(() => _picked = at);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.data.length < 2) return const SizedBox.shrink();
    final c = OmniColors.of(context);
    final t = Theme.of(context).textTheme;
    final count = widget.series.length;
    final colors = [
      for (var i = 0; i < count - 1; i++)
        // Blue, amber and teal: calm, and safe for colour blindness.
        [c.series[0], c.series[1], c.series[3], c.series[2]][i % 4],
      c.inkMuted,
    ];
    final at = (_picked ?? _last).clamp(0, _last);
    final shown = widget.data[at];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(shown.label, style: t.titleMedium),
        const SizedBox(height: Space.xs),
        for (final (i, name) in widget.series.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Swatch(colors[i]),
                const SizedBox(width: Space.s),
                Expanded(child: Text(name, style: t.bodyMedium)),
                const SizedBox(width: Space.s),
                Text(
                  shown.valueTexts[i],
                  style: t.bodyMedium!.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        const SizedBox(height: Space.m),
        ExcludeSemantics(
          child: SizedBox(
            height: 210,
            child: LayoutBuilder(
              builder: (context, box) => MouseRegion(
                onHover: (e) => _pick(e.localPosition.dx, box.maxWidth),
                child: GestureDetector(
                  onTapDown: (e) => _pick(e.localPosition.dx, box.maxWidth),
                  onHorizontalDragUpdate: (e) =>
                      _pick(e.localPosition.dx, box.maxWidth),
                  child: _Grow(
                    builder: (context, v) => CustomPaint(
                      size: box.biggest,
                      painter: _LinesPainter(
                        data: widget.data,
                        colors: colors,
                        grid: c.wellEdge,
                        surface: c.surface,
                        label: t.bodySmall!.copyWith(fontSize: 12.5),
                        axisLabel: widget.axisLabel,
                        picked: _picked == null ? null : at,
                        axis: _axis,
                        grow: v,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LinesPainter extends CustomPainter {
  const _LinesPainter({
    required this.data,
    required this.colors,
    required this.grid,
    required this.surface,
    required this.label,
    required this.axisLabel,
    required this.picked,
    required this.axis,
    required this.grow,
  });
  final List<ColumnDatum> data;
  final List<Color> colors;
  final Color grid;
  final Color surface;
  final TextStyle label;
  final String Function(double) axisLabel;
  final int? picked;
  final double axis;

  /// 0 to 1: how much of the lines is drawn, from the left.
  final double grow;

  @override
  void paint(Canvas canvas, Size size) {
    final peak = data.fold(0.0, (a, d) => d.values.fold(a, math.max));
    if (peak <= 0 || !peak.isFinite) return;
    final step = _ColumnsPainter._niceStep(peak);
    final top = (peak / step).ceil() * step;
    const head = 16.0;
    final floor = size.height - 24;
    final right = size.width - 8;
    double x(int i) => axis + (right - axis) * i / (data.length - 1);
    double y(double v) => floor - (floor - head) * v / top;
    void text(String s, Offset at, double anchor) {
      final p = TextPainter(
        text: TextSpan(text: s, style: label),
        textDirection: TextDirection.ltr,
      )..layout();
      p
        ..paint(canvas, at - Offset(p.width * anchor, 0))
        ..dispose();
    }

    final line = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var v = 0.0; v <= top + step / 2; v += step) {
      canvas.drawLine(Offset(axis, y(v)), Offset(right, y(v)), line);
      text(axisLabel(v), Offset(axis - 8, y(v) - 9), 1);
    }
    text(data.first.label, Offset(axis, floor + 5), 0);
    text(data.last.label, Offset(right, floor + 5), 1);

    canvas
      ..save()
      ..clipRect(
        Rect.fromLTRB(0, 0, axis + (size.width - axis) * grow, size.height),
      );
    // Quiet comparison first, the leading series on top.
    for (var s = colors.length - 1; s >= 0; s--) {
      final path = Path()..moveTo(x(0), y(data.first.values[s]));
      for (var i = 1; i < data.length; i++) {
        path.lineTo(x(i), y(data[i].values[s]));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = colors[s]
          ..style = PaintingStyle.stroke
          ..strokeWidth = s == colors.length - 1 ? 1.6 : 2.4
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();
    if (picked case final int i) {
      canvas.drawLine(
        Offset(x(i), head),
        Offset(x(i), floor),
        line..color = colors.last,
      );
      for (var s = colors.length - 1; s >= 0; s--) {
        final dot = Offset(x(i), y(data[i].values[s]));
        canvas
          ..drawCircle(dot, 5.5, Paint()..color = surface)
          ..drawCircle(dot, 4, Paint()..color = colors[s]);
      }
    }
  }

  @override
  bool shouldRepaint(_LinesPainter old) =>
      old.data != data ||
      old.picked != picked ||
      old.grow != grow ||
      old.surface != surface;
}

class GaugeSegment {
  const GaugeSegment(this.label, this.upTo, this.color);
  final String label;
  final double upTo;
  final Color color;
}

/// A half-dial with coloured bands and a needle.
class Gauge3D extends StatelessWidget {
  const Gauge3D({
    super.key,
    required this.min,
    required this.value,
    required this.segments,
  });
  final double min;
  final double value;
  final List<GaugeSegment> segments;

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    final t = Theme.of(context).textTheme;
    final max = segments.last.upTo;
    final target = ((value - min) / (max - min)).clamp(0.0, 1.0);
    return Column(
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: 150,
            width: double.infinity,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: target),
              duration: OmniFeel.still(context) ? Duration.zero : Motion.settle,
              curve: Curves.easeOutBack,
              builder: (context, v, _) => CustomPaint(
                painter: _GaugePainter(min, max, segments, v.clamp(0, 1), c),
              ),
            ),
          ),
        ),
        const SizedBox(height: Space.s),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Space.l,
          runSpacing: Space.xs,
          children: [
            for (final (i, s) in segments.indexed)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Swatch(s.color),
                  const SizedBox(width: 6),
                  Text(
                    i == 0
                        ? '${s.label} below ${_plain(s.upTo)}'
                        : i == segments.length - 1
                        ? '${s.label} ${_plain(segments[i - 1].upTo)}+'
                        : '${s.label} from ${_plain(segments[i - 1].upTo)}',
                    style: t.bodySmall,
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter(this.min, this.max, this.segments, this.at, this.c);
  final double min;
  final double max;
  final List<GaugeSegment> segments;
  final double at;
  final OmniColors c;

  @override
  void paint(Canvas canvas, Size size) {
    const deep = 12.0;
    final r = math.min(size.width / 2 - 20, size.height - deep - 24);
    final centre = Offset(size.width / 2, size.height - deep - 8);
    final band = r * 0.3;
    void pass(double dy, Color Function(Color) tone) {
      final box = Rect.fromCircle(
        center: centre.translate(0, dy),
        radius: r - band / 2,
      );
      var from = min;
      for (final s in segments) {
        final a = math.pi + (from - min) / (max - min) * math.pi;
        final sweep = (s.upTo - from) / (max - min) * math.pi;
        canvas.drawArc(
          box,
          a,
          sweep,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = band
            ..color = tone(s.color),
        );
        from = s.upTo;
      }
    }

    for (var d = deep; d > 0; d -= 2) {
      pass(d, (x) => _shade(x, 0.4));
    }
    pass(0, (x) => x);

    final angle = math.pi + at * math.pi;
    final dir = Offset(math.cos(angle), math.sin(angle));
    final across = Offset(-dir.dy, dir.dx) * 7;
    final tip = centre + dir * (r - band * 0.4);
    Path needle(Offset o) => Path()
      ..moveTo((centre + across + o).dx, (centre + across + o).dy)
      ..lineTo((tip + o).dx, (tip + o).dy)
      ..lineTo((centre - across + o).dx, (centre - across + o).dy)
      ..close();
    canvas
      ..drawPath(needle(const Offset(2, 6)), Paint()..color = c.shadow)
      ..drawPath(needle(Offset.zero), Paint()..color = c.ink)
      ..drawCircle(centre + const Offset(0, 3), 13, Paint()..color = c.shadow)
      ..drawCircle(centre, 12, Paint()..color = c.ink)
      ..drawCircle(
        centre - const Offset(3, 3),
        4,
        Paint()..color = c.surface.withValues(alpha: 0.6),
      );
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      at != old.at || c != old.c || segments != old.segments;
}
