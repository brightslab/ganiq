/// Form controls in the slab style: sliders, segments and text wells.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'slab.dart';

/// Glossy ball running in a recessed groove.
class BallSlider extends StatelessWidget {
  const BallSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.paintwork,
    required this.semanticLabel,
    this.divisions,
  });
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;
  final Paintwork paintwork;

  /// Spoken value, e.g. "Interest rate 8.5%".
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 10,
        thumbShape: _BallThumb(paintwork),
        trackShape: _GrooveTrack(paintwork, c),
        overlayColor: paintwork.bottom.withValues(alpha: 0.18),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 22),
        tickMarkShape: SliderTickMarkShape.noTickMark,
        showValueIndicator: ShowValueIndicator.never,
      ),
      child: Slider(
        value: value.clamp(min, max),
        min: min,
        max: max,
        divisions: divisions,
        semanticFormatterCallback: (_) => semanticLabel,
        onChanged: onChanged,
      ),
    );
  }
}

class _BallThumb extends SliderComponentShape {
  const _BallThumb(this.p);
  final Paintwork p;
  static const double r = 13;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.fromRadius(r);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    final radius = r + activationAnimation.value * 2;
    final box = Rect.fromCircle(center: center, radius: radius);
    canvas
      ..drawCircle(
        center + const Offset(0, 4),
        radius,
        Paint()..color = const Color(0x44000000),
      )
      ..drawCircle(center + const Offset(0, 2), radius, Paint()..color = p.side)
      ..drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.4, -0.5),
            radius: 1,
            colors: [Colors.white, p.top, p.bottom],
            stops: const [0, 0.35, 1],
          ).createShader(box),
      );
  }
}

class _GrooveTrack extends SliderTrackShape with BaseSliderTrackShape {
  const _GrooveTrack(this.p, this.c);
  final Paintwork p;
  final OmniColors c;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
  }) {
    final rect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
    );
    const r = Radius.circular(5);
    final canvas = context.canvas;
    canvas
      ..drawRRect(RRect.fromRectAndRadius(rect, r), Paint()..color = c.wellEdge)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(rect.left, rect.top + 2, rect.right, rect.bottom),
          r,
        ),
        Paint()..color = c.well,
      );
    final active = Rect.fromLTRB(
      rect.left,
      rect.top + 1,
      thumbCenter.dx,
      rect.bottom - 1,
    );
    if (active.width > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(active, r),
        Paint()
          ..shader = LinearGradient(colors: [p.top, p.bottom])
              .createShader(rect),
      );
    }
  }
}

/// A row of slabs where the chosen one stays pushed in.
class SegmentedSlabs<T> extends StatelessWidget {
  const SegmentedSlabs({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    required this.paintwork,
  });
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;
  final Paintwork paintwork;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Space.s,
    runSpacing: Space.s,
    children: [
      for (final e in options.entries)
        TactileButton(
          selected: e.key == value,
          paintwork: e.key == value ? paintwork : null,
          depth: Depth.chip,
          radius: Radii.field,
          padding: const EdgeInsets.symmetric(
            horizontal: Space.m + 2,
            vertical: Space.m,
          ),
          onPressed: () => onChanged(e.key),
          child: Text(e.value),
        ),
    ],
  );
}

/// A single-line text field sitting in a [Well].
class WellField extends StatefulWidget {
  const WellField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
    this.prefix,
    this.suffix,
    this.error,
    this.numeric = true,
    this.allowNegative = false,
    this.hint,
    this.large = false,
    this.maxLength = 40,
    this.leading,
    this.trailing,
    this.onSubmitted,
    this.focusNode,
  });
  final String value;
  final ValueChanged<String> onChanged;

  /// Read by screen readers; the visible label sits outside the field.
  final String label;
  final String? prefix;
  final String? suffix;
  final String? error;
  final bool numeric;
  final bool allowNegative;
  final String? hint;
  final bool large;
  final int maxLength;
  final Widget? leading;
  final Widget? trailing;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;

  @override
  State<WellField> createState() => _WellFieldState();
}

class _WellFieldState extends State<WellField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.value,
  );
  FocusNode? _ownFocus;
  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() {
    if (!mounted) return;
    setState(() => _focused = _focus.hasFocus);
    if (_focus.hasFocus && widget.numeric) {
      _text.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _text.text.length,
      );
    }
  }

  @override
  void didUpdateWidget(WellField old) {
    super.didUpdateWidget(old);
    // Outside changes (slider, preset, reset) replace the text; the user's
    // own typing already matches and keeps its cursor.
    if (widget.value != _text.text) _text.text = widget.value;
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _ownFocus?.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    final t = Theme.of(context).textTheme;
    final style = widget.large ? t.headlineMedium! : t.titleMedium!;
    final affix = style.copyWith(
      color: c.inkMuted,
      fontWeight: FontWeight.w600,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Well(
          borderColor: widget.error != null
              ? c.danger
              : _focused
              ? c.focus
              : null,
          padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: 2),
          child: Row(
            children: [
              if (widget.leading != null) ...[
                widget.leading!,
                const SizedBox(width: Space.s),
              ],
              if (widget.prefix != null)
                Text('${widget.prefix} ', style: affix),
              Expanded(
                child: Semantics(
                  label: widget.label,
                  child: TextField(
                    controller: _text,
                    focusNode: _focus,
                    onChanged: widget.onChanged,
                    onSubmitted: widget.onSubmitted,
                    style: style,
                    keyboardType: widget.numeric
                        ? TextInputType.numberWithOptions(
                            decimal: true,
                            signed: widget.allowNegative,
                          )
                        : TextInputType.text,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(widget.maxLength),
                      if (widget.numeric)
                        FilteringTextInputFormatter.allow(
                          widget.allowNegative
                              ? RegExp(r'[\d.,\-−]')
                              : RegExp(r'[\d.,]'),
                        ),
                    ],
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: widget.hint,
                      hintStyle: t.bodyLarge!.copyWith(color: c.inkMuted),
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ),
              if (widget.suffix != null)
                Text(' ${widget.suffix}', style: affix.copyWith(fontSize: 15)),
              ?widget.trailing,
            ],
          ),
        ),
        if (widget.error != null)
          Padding(
            padding: const EdgeInsets.only(top: Space.xs, left: Space.xs),
            child: Semantics(
              liveRegion: true,
              child: Text(
                widget.error!,
                style: t.bodySmall!.copyWith(
                  color: c.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

void showNote(
  BuildContext context,
  String message, {
  String? action,
  VoidCallback? onAction,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
        persist: false,
        action: action == null
            ? null
            : SnackBarAction(
                label: action,
                textColor: OmniColors.of(context).glowA,
                onPressed: onAction!,
              ),
      ),
    );
}
