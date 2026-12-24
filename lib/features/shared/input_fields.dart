/// Renders any [InputSpec]. This switch is exhaustive, so adding a new input
/// kind to the schema is a compile error until it has an editor here.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/format/number_formatter.dart';
import '../../core/math_engine/dec.dart';
import '../../core/registry/input_spec.dart';
import '../../design/tokens.dart';
import '../../design/widgets/controls.dart';
import '../../design/widgets/slab.dart';

class InputField extends StatelessWidget {
  const InputField({
    super.key,
    required this.spec,
    required this.value,
    required this.onChanged,
    required this.paintwork,
    this.error,
    this.compact = false,
  });
  final InputSpec spec;
  final Object value;
  final ValueChanged<Object> onChanged;
  final Paintwork paintwork;
  final String? error;

  /// Tighter layout for cells inside [RowsInput].
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = spec;
    if (s is ToggleInput) {
      return _ToggleRow(
        spec: s,
        value: value as bool,
        onChanged: onChanged,
        paint: paintwork,
      );
    }
    final echo = _echo(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  s.label,
                  style: compact ? t.bodySmall : t.labelLarge,
                ),
              ),
              if (echo != null && !compact)
                ExcludeSemantics(child: Text(echo, style: t.bodySmall)),
            ],
          ),
        ),
        switch (s) {
          NumberInput() => _number(context, s),
          ChoiceInput() => _choice(context, s),
          DateInput() => _DateField(
            spec: s,
            value: value as DateTime,
            error: error,
            onChanged: onChanged,
          ),
          TextInput() => WellField(
            value: value as String,
            label: s.label,
            numeric: false,
            maxLength: s.maxLength,
            error: error,
            onChanged: onChanged,
          ),
          RowsInput() => _RowsEditor(
            spec: s,
            rows: (value as List).cast<Map<String, Object>>(),
            error: error,
            paintwork: paintwork,
            onChanged: onChanged,
          ),
          CustomInput() => s.builder(context, value, onChanged),
          ToggleInput() => const SizedBox.shrink(),
        },
        if (s.help != null && !compact)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(s.help!, style: t.bodySmall),
          ),
      ],
    );
  }

  /// Large amounts are repeated with separators: 2500000 → ₹25,00,000.
  String? _echo(BuildContext context) {
    final s = spec;
    if (s is! NumberInput || s.kind != NumberKind.money) return null;
    final v = Dec.tryParse('$value');
    if (v == null || v.abs() < Dec.fromInt(1000)) return null;
    return AppScope.formatterOf(context).money(v, places: v.isInteger ? 0 : 2);
  }

  Widget _number(BuildContext context, NumberInput s) {
    final f = AppScope.formatterOf(context);
    final parsed = Dec.tryParse('$value');
    final unit = s.suffix ?? (s.kind == NumberKind.percent ? '%' : null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WellField(
          value: '$value',
          label: s.label,
          error: error,
          prefix: s.kind == NumberKind.money ? f.currencySymbol : null,
          suffix: unit,
          allowNegative: s.min.startsWith('-'),
          onChanged: onChanged,
        ),
        if (s.hasSlider && !compact)
          BallSlider(
            value: parsed?.toDouble() ?? double.parse(s.sliderMin ?? s.min),
            min: double.parse(s.sliderMin ?? s.min),
            max: double.parse(s.sliderMax!),
            divisions: _divisions(s),
            paintwork: paintwork,
            semanticLabel: '${s.label} $value ${unit ?? ''}',
            onChanged: (v) => onChanged(_snap(s, v)),
          ),
        if (s.presets.isNotEmpty && !compact)
          Padding(
            padding: EdgeInsets.only(top: s.hasSlider ? 0 : Space.s),
            child: SegmentedSlabs<String>(
              options: {
                for (final p in s.presets)
                  p: s.kind == NumberKind.money
                      ? f.compact(p.dec, withSymbol: true)
                      : '$p${unit == null
                            ? ''
                            : unit == '%'
                            ? unit
                            : ' $unit'}',
              },
              value:
                  s.presets
                      .where((p) => parsed != null && p.dec == parsed)
                      .firstOrNull ??
                  '',
              paintwork: paintwork,
              onChanged: onChanged,
            ),
          ),
      ],
    );
  }

  static int? _divisions(NumberInput s) {
    if (s.sliderStep == null) return null;
    final span = s.sliderMax!.dec - (s.sliderMin ?? s.min).dec;
    return (span / s.sliderStep!.dec).roundTo(0).toInt();
  }

  /// Rebuilds the exact decimal from the slider's step index, so slider
  /// positions never leak binary fractions into a formula.
  static String _snap(NumberInput s, double v) {
    final min = (s.sliderMin ?? s.min).dec;
    final step = (s.sliderStep ?? '1').dec;
    final n = ((v - min.toDouble()) / step.toDouble()).round();
    return (min + step * Dec.fromInt(n)).toString();
  }

  Widget _choice(BuildContext context, ChoiceInput s) {
    if (s.options.length <= 5 && !compact) {
      return SegmentedSlabs<String>(
        options: s.options,
        value: value as String,
        paintwork: paintwork,
        onChanged: onChanged,
      );
    }
    return WellDropdown<String>(
      label: s.label,
      value: value as String,
      options: s.options,
      onChanged: onChanged,
    );
  }
}

class WellDropdown<T extends Object> extends StatelessWidget {
  const WellDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.shortLabels,
  });
  final String label;
  final T value;
  final Map<T, String> options;

  /// Shown in the closed control, where full names would be cut off.
  final Map<T, String>? shortLabels;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    final t = Theme.of(context).textTheme;
    return Well(
      padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: 1),
      child: Semantics(
        label: label,
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            isExpanded: true,
            borderRadius: BorderRadius.circular(Radii.field),
            dropdownColor: c.surface,
            menuMaxHeight: 420,
            selectedItemBuilder: shortLabels == null
                ? null
                : (context) => [
                    for (final k in options.keys)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          shortLabels![k] ?? options[k]!,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
            style: t.titleMedium!.copyWith(fontSize: 16),
            items: [
              for (final e in options.entries)
                DropdownMenuItem(
                  value: e.key,
                  child: Text(e.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.spec,
    required this.value,
    required this.onChanged,
    required this.paint,
  });
  final ToggleInput spec;
  final bool value;
  final ValueChanged<Object> onChanged;
  final Paintwork paint;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SwitchSlab(
      value: value,
      onChanged: onChanged,
      paintwork: paint,
      title: Text(spec.label, style: t.labelLarge),
      subtitle: spec.help == null ? null : Text(spec.help!, style: t.bodySmall),
    );
  }
}

/// A full-width switch row with a sliding slab knob.
class SwitchSlab extends StatelessWidget {
  const SwitchSlab({
    super.key,
    required this.value,
    required this.onChanged,
    required this.title,
    required this.paintwork,
    this.subtitle,
  });
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget title;
  final Widget? subtitle;
  final Paintwork paintwork;

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    void flip() {
      OmniFeel.tick(context);
      onChanged(!value);
    }

    return MergeSemantics(
      child: Semantics(
        toggled: value,
        child: InkWell(
          onTap: flip,
          borderRadius: BorderRadius.circular(Radii.field),
          focusColor: c.focus.withValues(alpha: 0.2),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.s),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [title, ?subtitle],
                  ),
                ),
                const SizedBox(width: Space.m),
                SizedBox(
                  width: 62,
                  height: 34,
                  child: Well(
                    radius: 17,
                    padding: const EdgeInsets.all(2),
                    child: AnimatedAlign(
                      duration: Motion.release,
                      curve: Curves.easeOutBack,
                      alignment: value
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: CustomPaint(
                        size: const Size(30, 28),
                        painter: SlabPainter(
                          paintwork: value ? paintwork : c.neutral,
                          depth: 3,
                          radius: 13,
                          rim: c.rim,
                          shadow: c.shadow,
                        ),
                        child: SizedBox(
                          width: 30,
                          height: 25,
                          child: Icon(
                            value ? Icons.check_rounded : Icons.remove_rounded,
                            size: 16,
                            color: value ? paintwork.ink : c.inkMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.spec,
    required this.value,
    required this.onChanged,
    this.error,
  });
  final DateInput spec;
  final DateTime value;
  final ValueChanged<Object> onChanged;
  final String? error;

  Future<void> _choose(BuildContext context) async {
    final first = DateTime(spec.firstYear);
    final last = DateTime(spec.lastYear, 12, 31);
    final now = DateTime(value.year, value.month, value.day);
    final d = await showDatePicker(
      context: context,
      initialDate: now.isBefore(first) || now.isAfter(last) ? first : now,
      firstDate: first,
      lastDate: last,
      helpText: spec.label,
    );
    if (d != null) onChanged(DateTime.utc(d.year, d.month, d.day));
  }

  @override
  Widget build(BuildContext context) => TactileButton(
    onPressed: () => _choose(context),
    depth: Depth.chip,
    radius: Radii.field,
    semanticLabel: '${spec.label}: ${formatDate(value)}. Change date',
    child: Row(
      children: [
        const Icon(Icons.calendar_month_rounded, size: 20),
        const SizedBox(width: Space.s),
        Expanded(
          child: Text(
            formatDate(value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );
}

class _RowsEditor extends StatelessWidget {
  const _RowsEditor({
    required this.spec,
    required this.rows,
    required this.onChanged,
    required this.paintwork,
    this.error,
  });
  final RowsInput spec;
  final List<Map<String, Object>> rows;
  final ValueChanged<Object> onChanged;
  final Paintwork paintwork;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    final t = Theme.of(context).textTheme;
    final today = AppScope.of(context).today;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (n, row) in rows.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.m),
            child: Well(
              radius: Radii.key,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${spec.rowName} ${n + 1}',
                          style: t.labelLarge,
                        ),
                      ),
                      if (rows.length > spec.minRows)
                        IconButton(
                          tooltip:
                              'Remove ${spec.rowName.toLowerCase()} ${n + 1}',
                          icon: Icon(Icons.close_rounded, color: c.inkMuted),
                          onPressed: () => onChanged([...rows]..removeAt(n)),
                        ),
                    ],
                  ),
                  LayoutBuilder(
                    builder: (context, box) {
                      final perLine = box.maxWidth > 520
                          ? spec.columns.length.clamp(1, 4)
                          : 2;
                      final width =
                          (box.maxWidth - Space.m * (perLine - 1)) / perLine -
                          0.5;
                      return Wrap(
                        spacing: Space.m,
                        runSpacing: Space.m,
                        children: [
                          for (final column in spec.columns)
                            SizedBox(
                              width: width,
                              child: InputField(
                                spec: column,
                                value: row[column.id]!,
                                paintwork: paintwork,
                                compact: true,
                                onChanged: (v) => onChanged(
                                  [...rows]..[n] = {...row, column.id: v},
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s),
            child: Text(
              error!,
              style: t.bodySmall!.copyWith(
                color: c.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        if (rows.length < spec.maxRows)
          Align(
            alignment: Alignment.centerLeft,
            child: TactileButton(
              depth: Depth.chip,
              onPressed: () => onChanged([...rows, spec.newRow(today)]),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add_rounded, size: 20),
                  const SizedBox(width: Space.xs),
                  Text('Add ${spec.rowName.toLowerCase()}'),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
