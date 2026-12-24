import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/converters/unit.dart';
import '../../core/math_engine/dec.dart';
import '../../core/registry/calculator_module.dart';
import '../../design/tokens.dart';
import '../../design/widgets/controls.dart';
import '../../design/widgets/slab.dart';
import '../shared/input_fields.dart';
import '../shared/screen_frame.dart';
import 'custom_units_sheet.dart';

/// One screen for every unit dimension: pick a unit, see all the others.
class UnitScreen extends StatefulWidget {
  const UnitScreen({
    super.key,
    required this.launch,
    required this.dimensionId,
  });
  final ModuleLaunch launch;
  final String dimensionId;

  @override
  State<UnitScreen> createState() => _UnitScreenState();
}

class _UnitScreenState extends State<UnitScreen> {
  static const _paint = Candy.aqua;
  String _amount = '1';
  String? _from;
  String? _to;

  @override
  void initState() {
    super.initState();
    final r = widget.launch.restored;
    if (r?['amount'] is String) _amount = r!['amount'] as String;
    if (r?['from'] is String) _from = r!['from'] as String;
    if (r?['to'] is String) _to = r!['to'] as String;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final f = AppScope.formatterOf(context);
    final t = Theme.of(context).textTheme;
    final c = OmniColors.of(context);
    final dim = s.units.dimension(widget.dimensionId);
    return ScreenFrame(
      title: widget.launch.module.title,
      subtitle: widget.launch.module.subtitle,
      module: widget.launch.module,
      child: ListenableBuilder(
        listenable: s.customUnits,
        builder: (context, _) {
          final units = s.units.unitsOf(dim.id);
          // A custom unit may have been deleted since it was selected.
          Unit pick(String? id, String fallback) =>
              units.where((u) => u.id == id).firstOrNull ??
              units.firstWhere((u) => u.id == fallback);
          final from = pick(_from, dim.defaultFrom);
          final to = pick(_to, dim.defaultTo);
          final amount = Dec.tryParse(_amount);

          String? error;
          if (amount == null) {
            error = 'Enter a number';
          } else if (amount.isNegative && !dim.allowsNegative) {
            error = 'Must be 0 or more';
          } else if (dim.id == 'temperature' &&
              from.toBase(amount).isNegative) {
            error = 'Below absolute zero';
          }
          Dec? convert(Unit u) {
            if (error != null) return null;
            try {
              return s.units.convert(amount!, from, u);
            } on CalcException {
              return null;
            }
          }

          String show(Unit u) {
            final v = convert(u);
            return v == null ? '—' : f.number(v, significant: 10);
          }

          final names = {
            for (final u in units) u.id: '${u.name} (${u.symbol})',
          };
          final canUse = convert(to) != null;
          final line =
              '${f.number(amount ?? Dec.zero)} ${from.symbol} = '
              '${show(to)} ${to.symbol}';
          return PageBody(
            children: [
              Slab(
                paintwork: _paint,
                padding: const EdgeInsets.all(Space.xl),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${amount == null ? '—' : f.number(amount)} ${from.symbol} is',
                        style: t.titleMedium!.copyWith(color: _paint.ink),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${show(to)} ${to.symbol}',
                          style: t.displayMedium!.copyWith(color: _paint.ink),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.l),
              Slab(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WellField(
                      value: _amount,
                      label: 'Amount',
                      error: error,
                      large: true,
                      suffix: from.symbol,
                      allowNegative: dim.allowsNegative,
                      onChanged: (v) => setState(() => _amount = v),
                    ),
                    const SizedBox(height: Space.m),
                    Row(
                      children: [
                        Expanded(
                          child: WellDropdown<String>(
                            label: 'From unit',
                            value: from.id,
                            options: names,
                            shortLabels: {for (final u in units) u.id: u.name},
                            onChanged: (v) => setState(() => _from = v),
                          ),
                        ),
                        const SizedBox(width: Space.s),
                        SlabIconButton(
                          icon: Icons.swap_horiz_rounded,
                          label: 'Swap units',
                          paintwork: Candy.sun,
                          onPressed: () => setState(() {
                            _from = to.id;
                            _to = from.id;
                          }),
                        ),
                        const SizedBox(width: Space.s),
                        Expanded(
                          child: WellDropdown<String>(
                            label: 'To unit',
                            value: to.id,
                            options: names,
                            shortLabels: {for (final u in units) u.id: u.name},
                            onChanged: (v) => setState(() => _to = v),
                          ),
                        ),
                      ],
                    ),
                    for (final u in {from, to})
                      if (u.note != null)
                        Padding(
                          padding: const EdgeInsets.only(top: Space.s),
                          child: Text(
                            '${u.name}: ${u.note}',
                            style: t.bodySmall,
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: Space.l),
              ConverterActions(
                onSave: !canUse
                    ? null
                    : () async {
                        await s.remember(widget.launch.module.id, line, {
                          'amount': _amount,
                          'from': from.id,
                          'to': to.id,
                        });
                        if (context.mounted) {
                          showNote(
                            context,
                            s.settings.keepHistory
                                ? 'Saved to history'
                                : 'History is turned off in Settings',
                          );
                        }
                      },
                text: canUse ? line : null,
                extra: dim.allowsCustomUnits
                    ? TactileButton(
                        depth: Depth.chip,
                        onPressed: () => showCustomUnits(context, dim),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.tune_rounded, size: 20),
                            SizedBox(width: Space.s),
                            Text('Edit units'),
                          ],
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: Space.l),
              for (final group in {for (final u in units) u.group})
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.l),
                  child: Slab(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(group, style: t.titleMedium),
                        const SizedBox(height: Space.xs),
                        for (final u in units.where((u) => u.group == group))
                          InkWell(
                            borderRadius: BorderRadius.circular(Radii.field),
                            onTap: () => setState(() => _to = u.id),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 11,
                                horizontal: Space.xs,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      u.name,
                                      style: t.bodyMedium!.copyWith(
                                        color: u.id == to.id
                                            ? c.accent(CalcCategory.converters)
                                            : null,
                                        fontWeight: u.id == to.id
                                            ? FontWeight.w700
                                            : null,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: Space.s),
                                  Expanded(
                                    child: Text(
                                      '${show(u)} ${u.symbol}',
                                      textAlign: TextAlign.end,
                                      style: t.titleMedium,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Save, copy and share row for converter screens.
class ConverterActions extends StatelessWidget {
  const ConverterActions({
    super.key,
    required this.onSave,
    required this.text,
    this.extra,
  });
  final VoidCallback? onSave;
  final String? text;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final native = AppScope.of(context).native;
    Future<void> copy() async {
      await Clipboard.setData(ClipboardData(text: text!));
      if (context.mounted) showNote(context, 'Result copied');
    }

    Widget action(IconData icon, String label, VoidCallback? tap) =>
        TactileButton(
          onPressed: tap,
          depth: Depth.chip,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: Space.s),
              Text(label),
            ],
          ),
        );
    return Wrap(
      spacing: Space.s,
      runSpacing: Space.s,
      children: [
        action(Icons.bookmark_add_rounded, 'Save', onSave),
        action(Icons.copy_rounded, 'Copy', text == null ? null : copy),
        if (native.hasShareSheet)
          action(
            Icons.share_rounded,
            'Share',
            text == null
                ? null
                : () async {
                    if (!await native.share(text!)) await copy();
                  },
          ),
        ?extra,
      ],
    );
  }
}
