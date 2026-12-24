import 'package:material_ui/material_ui.dart';

import '../../core/registry/calculator_module.dart';
import '../../design/tokens.dart';
import '../../design/widgets/controls.dart';
import '../../design/widgets/slab.dart';
import '../shared/screen_frame.dart';

class SizeTable {
  const SizeTable(this.name, this.columns, this.rows);
  final String name;
  final List<String> columns;
  final List<List<String>> rows;
}

/// Add a table here and it appears as a new tab. Every row needs one cell per
/// column (checked by a test).
const sizeTables = [
  SizeTable(
    "Men's shoes",
    ['UK / India', 'US', 'EU', 'Foot, cm'],
    [
      ['6', '7', '39.5', '24.6'],
      ['7', '8', '41', '25.4'],
      ['8', '9', '42', '26.2'],
      ['9', '10', '43', '27.1'],
      ['10', '11', '44.5', '27.9'],
      ['11', '12', '46', '28.8'],
      ['12', '13', '47', '29.6'],
    ],
  ),
  SizeTable(
    "Women's shoes",
    ['UK / India', 'US', 'EU', 'Foot, cm'],
    [
      ['3', '5', '36', '22.1'],
      ['4', '6', '37', '22.9'],
      ['5', '7', '38', '23.7'],
      ['6', '8', '39', '24.6'],
      ['7', '9', '40', '25.4'],
      ['8', '10', '41', '26.2'],
    ],
  ),
  SizeTable(
    "Women's clothing",
    ['UK', 'US', 'EU', 'Letter', 'Bust, cm'],
    [
      ['6', '2', '34', 'XS', '80'],
      ['8', '4', '36', 'S', '84'],
      ['10', '6', '38', 'S', '88'],
      ['12', '8', '40', 'M', '93'],
      ['14', '10', '42', 'M', '98'],
      ['16', '12', '44', 'L', '103'],
      ['18', '14', '46', 'XL', '110'],
      ['20', '16', '48', 'XXL', '116'],
    ],
  ),
  SizeTable(
    "Men's shirts",
    ['Letter', 'Collar, in', 'Collar, cm', 'Chest, cm'],
    [
      ['S', '14.5–15', '37–38', '91–96'],
      ['M', '15.5', '39–40', '96–101'],
      ['L', '16–16.5', '41–42', '101–106'],
      ['XL', '17–17.5', '43–44', '106–112'],
      ['XXL', '18', '45–46', '112–117'],
    ],
  ),
];

class SizeTablesScreen extends StatefulWidget {
  const SizeTablesScreen({super.key, required this.launch});
  final ModuleLaunch launch;
  @override
  State<SizeTablesScreen> createState() => _SizeTablesScreenState();
}

class _SizeTablesScreenState extends State<SizeTablesScreen> {
  int _table = 0;
  int? _row;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = OmniColors.of(context);
    const paint = Candy.aqua;
    final table = sizeTables[_table];
    Widget line(List<String> cells, {TextStyle? style}) => Row(
      children: [
        for (final s in cells)
          Expanded(
            child: Text(s, textAlign: TextAlign.center, style: style),
          ),
      ],
    );
    return ScreenFrame(
      title: widget.launch.module.title,
      subtitle: widget.launch.module.subtitle,
      module: widget.launch.module,
      child: PageBody(
        children: [
          SegmentedSlabs<int>(
            options: {for (final (i, x) in sizeTables.indexed) i: x.name},
            value: _table,
            paintwork: paint,
            onChanged: (v) => setState(() {
              _table = v;
              _row = null;
            }),
          ),
          const SizedBox(height: Space.l),
          Slab(
            child: Column(
              children: [
                line(
                  table.columns,
                  style: t.bodySmall!.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: Space.s),
                for (final (i, r) in table.rows.indexed)
                  Semantics(
                    button: true,
                    selected: _row == i,
                    label: [
                      for (final (k, v) in r.indexed) '${table.columns[k]} $v',
                    ].join(', '),
                    excludeSemantics: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(Radii.field),
                      onTap: () => setState(() => _row = _row == i ? null : i),
                      child: Ink(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(Radii.field),
                          gradient: _row == i ? paint.gradient : null,
                          color: _row == i || i.isOdd ? null : c.well,
                        ),
                        child: line(
                          r,
                          style: t.titleMedium!.copyWith(
                            color: _row == i ? paint.ink : null,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Space.s),
            child: Text(
              'Typical sizes. Brands differ, so check the seller’s own chart. '
              'Tap a row to keep your place.',
              style: t.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
