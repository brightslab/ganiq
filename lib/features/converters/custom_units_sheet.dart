import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/converters/unit.dart';
import '../../core/math_engine/dec.dart';
import '../../design/tokens.dart';
import '../../design/widgets/controls.dart';
import '../../design/widgets/slab.dart';

/// Lets the user resize regional units and add their own.
Future<void> showCustomUnits(BuildContext context, UnitDimension dimension) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      backgroundColor: OmniColors.of(context).surface,
      builder: (context) => _CustomUnits(dimension),
    );

class _CustomUnits extends StatefulWidget {
  const _CustomUnits(this.dimension);
  final UnitDimension dimension;
  @override
  State<_CustomUnits> createState() => _CustomUnitsState();
}

class _CustomUnitsState extends State<_CustomUnits> {
  String _name = '';
  String _symbol = '';
  String _size = '';
  String? _nameError;
  String? _sizeError;
  int _formVersion = 0;

  Future<void> _add() async {
    final size = Dec.tryParse(_size);
    setState(() {
      _nameError = _name.trim().isEmpty ? 'Enter a name' : null;
      _sizeError = size == null || !size.isPositive
          ? 'Enter a size above zero'
          : null;
    });
    if (_nameError != null || _sizeError != null) return;
    await AppScope.of(context).customUnits
        .addUnit(widget.dimension.id, _name, _symbol, size!);
    setState(() {
      _name = _symbol = _size = '';
      _formVersion++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final d = widget.dimension;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListenableBuilder(
        listenable: s.customUnits,
        builder: (context, _) {
          final editable = s.units
              .unitsOf(d.id)
              .where((u) => u.editable)
              .toList();
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(Space.xl),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text('Edit units', style: t.titleLarge),
                    ),
                  ),
                  SlabIconButton(
                    icon: Icons.close_rounded,
                    label: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: Space.xs),
              Text(
                editable.isEmpty
                    ? 'Add your own unit by giving its size in ${d.baseSymbol}.'
                    : 'Set the size used in your area, in ${d.baseSymbol}. '
                          'Standard units are fixed.',
                style: t.bodySmall,
              ),
              const SizedBox(height: Space.l),
              for (final u in editable)
                _UnitRow(
                  key: ValueKey(
                    '${u.id}-${s.customUnits.isOverridden(d.id, u.id)}',
                  ),
                  unit: u,
                  baseSymbol: d.baseSymbol,
                  changed: s.customUnits.isOverridden(d.id, u.id),
                  onSize: (v) => s.customUnits.setFactor(d.id, u.id, v),
                  onReset: () => s.customUnits.reset(d.id, u.id),
                ),
              const SizedBox(height: Space.m),
              Text('Add a unit', style: t.titleMedium),
              const SizedBox(height: Space.s),
              KeyedSubtree(
                key: ValueKey(_formVersion),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: WellField(
                            value: _name,
                            label: 'Unit name',
                            hint: 'Name',
                            numeric: false,
                            error: _nameError,
                            onChanged: (v) => _name = v,
                          ),
                        ),
                        const SizedBox(width: Space.s),
                        Expanded(
                          flex: 2,
                          child: WellField(
                            value: _symbol,
                            label: 'Short form',
                            hint: 'Short form',
                            numeric: false,
                            maxLength: 10,
                            onChanged: (v) => _symbol = v,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s),
                    WellField(
                      value: _size,
                      label: 'Size in ${d.baseSymbol}',
                      hint: 'Size of one unit',
                      suffix: d.baseSymbol,
                      error: _sizeError,
                      onChanged: (v) => _size = v,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.m),
              TactileButton(
                paintwork: Candy.aqua,
                expand: true,
                onPressed: _add,
                child: const Text('Add unit'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _UnitRow extends StatefulWidget {
  const _UnitRow({
    super.key,
    required this.unit,
    required this.baseSymbol,
    required this.changed,
    required this.onSize,
    required this.onReset,
  });
  final Unit unit;
  final String baseSymbol;
  final bool changed;
  final ValueChanged<Dec> onSize;
  final VoidCallback onReset;

  @override
  State<_UnitRow> createState() => _UnitRowState();
}

class _UnitRowState extends State<_UnitRow> {
  late String _text = widget.unit.factor.toString();
  String? _error;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final u = widget.unit;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: Space.s),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(u.name, style: t.labelLarge),
                  if (u.note != null) Text(u.note!, style: t.bodySmall),
                ],
              ),
            ),
          ),
          const SizedBox(width: Space.m),
          SizedBox(
            width: 170,
            child: WellField(
              value: _text,
              label: '${u.name} size in ${widget.baseSymbol}',
              suffix: widget.baseSymbol,
              error: _error,
              onChanged: (v) {
                _text = v;
                final size = Dec.tryParse(v);
                final ok = size != null && size.isPositive;
                setState(() => _error = ok ? null : 'Must be above zero');
                if (ok) widget.onSize(size);
              },
            ),
          ),
          SizedBox(
            width: 48,
            child: widget.changed
                ? IconButton(
                    tooltip: u.isCustom
                        ? 'Delete ${u.name}'
                        : 'Restore default for ${u.name}',
                    icon: Icon(
                      u.isCustom
                          ? Icons.delete_rounded
                          : Icons.settings_backup_restore_rounded,
                    ),
                    onPressed: widget.onReset,
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
