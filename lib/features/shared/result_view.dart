/// Draws a [CalcResult]. Like the inputs, the block switch is exhaustive.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/format/number_formatter.dart';
import '../../core/math_engine/dec.dart';
import '../../core/registry/calc_result.dart';
import '../../design/tokens.dart';
import '../../design/widgets/charts.dart';
import '../../design/widgets/controls.dart';
import '../../design/widgets/slab.dart';

class ResultHeadline extends StatelessWidget {
  const ResultHeadline({
    super.key,
    required this.result,
    required this.message,
    required this.paintwork,
  });
  final CalcResult? result;

  /// Shown instead of a number when the inputs cannot be computed.
  final String? message;
  final Paintwork paintwork;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final f = AppScope.formatterOf(context);
    final r = result;
    final ink = TextStyle(color: paintwork.ink);
    return Slab(
      paintwork: paintwork,
      padding: const EdgeInsets.all(Space.xl),
      child: Semantics(
        liveRegion: true,
        child: r == null
            ? Row(
                children: [
                  Icon(Icons.info_rounded, color: paintwork.ink),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Text(
                      message ?? 'Check the highlighted fields',
                      style: t.titleMedium!.merge(ink),
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(r.label, style: t.titleMedium!.merge(ink)),
                  const SizedBox(height: Space.xs),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      r.headline.format(f),
                      style: t.displayMedium!.merge(ink),
                    ),
                  ),
                  if (r.caption != null) ...[
                    const SizedBox(height: Space.xs),
                    Text(r.caption!, style: t.bodyLarge!.merge(ink)),
                  ],
                ],
              ),
      ),
    );
  }
}

class ResultDetails extends StatelessWidget {
  const ResultDetails({super.key, required this.result, this.disclaimer});
  final CalcResult result;
  final String? disclaimer;

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    final t = Theme.of(context).textTheme;
    final f = AppScope.formatterOf(context);
    final notes = [...result.notes, ?disclaimer];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (result.rows.isNotEmpty)
          Slab(
            child: Column(
              children: [
                for (final r in result.rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: MergeSemantics(
                      child: Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: Text(
                              r.label,
                              style: t.bodyMedium!.copyWith(
                                fontWeight: r.emphasis ? FontWeight.w700 : null,
                              ),
                            ),
                          ),
                          const SizedBox(width: Space.m),
                          Expanded(
                            flex: 6,
                            child: Text(
                              r.value.format(f),
                              textAlign: TextAlign.end,
                              style: r.emphasis ? t.titleLarge : t.titleMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        for (final b in result.blocks) ...[
          const SizedBox(height: Space.l),
          Slab(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (b is! TableBlock) ...[
                  Text(b.title, style: t.titleMedium),
                  const SizedBox(height: Space.m),
                ],
                switch (b) {
                  ShareBlock() => Ring3D(
                    data: [
                      for (final s in b.slices)
                        RingDatum(
                          s.label,
                          s.value.toDouble(),
                          f.money(s.value),
                        ),
                    ],
                  ),
                  ColumnsBlock() => Columns3D(
                    series: b.series,
                    axisLabel: (v) =>
                        f.compact(Dec.parse(v.toStringAsFixed(2))),
                    data: [
                      for (final p in b.points)
                        ColumnDatum(
                          p.label,
                          [for (final v in p.values) v.toDouble()],
                          [for (final v in p.values) f.money(v, places: 0)],
                        ),
                    ],
                  ),
                  LinesBlock() => LineChart(
                    series: b.series,
                    axisLabel: (v) =>
                        f.compact(Dec.parse(v.toStringAsFixed(2))),
                    data: [
                      for (final p in b.points)
                        ColumnDatum(
                          p.label,
                          [for (final v in p.values) v.toDouble()],
                          [for (final v in p.values) f.money(v, places: 0)],
                        ),
                    ],
                  ),
                  GaugeBlock() => Gauge3D(
                    min: b.min.toDouble(),
                    value: b.value.toDouble(),
                    segments: [
                      for (final g in b.bands)
                        GaugeSegment(g.label, g.upTo.toDouble(), g.color),
                    ],
                  ),
                  TableBlock() => _TableView(block: b),
                  CustomBlock() => b.builder(context),
                },
              ],
            ),
          ),
        ],
        if (notes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.s, Space.l, Space.s, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final n in notes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Space.s),
                    child: Text(
                      n,
                      style: t.bodySmall!.copyWith(color: c.inkMuted),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TableView extends StatefulWidget {
  const _TableView({required this.block});
  final TableBlock block;

  @override
  State<_TableView> createState() => _TableViewState();
}

class _TableViewState extends State<_TableView> {
  bool _fine = false;
  final ScrollController _across = ScrollController();
  final ScrollController _down = ScrollController();

  static const double _rowHeight = 38;

  @override
  void dispose() {
    _across.dispose();
    _down.dispose();
    super.dispose();
  }

  Future<void> _copy(TableBlock b, NumberFormatter f) async {
    String cell(ResultValue v) => switch (v) {
      MoneyValue(:final value) => value.toFixed(2),
      PercentValue(:final value) => value.toString(),
      NumberValue(:final value) => value.toString(),
      TextValue(:final value) => '"${value.replaceAll('"', '""')}"',
    };
    final csv = [
      b.columns.join(','),
      for (final r in b.rows) r.map(cell).join(','),
    ].join('\n');
    await Clipboard.setData(ClipboardData(text: csv));
    if (mounted) {
      showNote(context, 'Table copied. Paste it into a spreadsheet.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    final t = Theme.of(context).textTheme;
    final f = AppScope.formatterOf(context);
    final alt = widget.block.alternate;
    final b = _fine && alt != null ? alt : widget.block;

    Widget line(List<String> cells, {bool head = false, bool band = false}) =>
        Container(
          height: _rowHeight,
          color: band ? c.well : null,
          padding: const EdgeInsets.symmetric(horizontal: Space.s),
          child: Row(
            children: [
              for (final (i, s) in cells.indexed)
                Expanded(
                  flex: i > 0
                      ? 3
                      : b.wideFirst
                      ? 6
                      : 2,
                  child: Text(
                    s,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: i == 0 ? TextAlign.start : TextAlign.end,
                    style: head
                        ? t.bodySmall!.copyWith(fontWeight: FontWeight.w700)
                        : t.bodyMedium!.copyWith(fontSize: 14),
                  ),
                ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(widget.block.title, style: t.titleMedium)),
            SlabIconButton(
              icon: Icons.table_view_rounded,
              label: 'Copy table for a spreadsheet',
              onPressed: () => _copy(b, f),
            ),
          ],
        ),
        const SizedBox(height: Space.m),
        if (alt != null) ...[
          SegmentedSlabs<bool>(
            options: {false: widget.block.label, true: alt.label},
            value: _fine,
            paintwork: Candy.sun,
            onChanged: (v) => setState(() {
              _fine = v;
              if (_down.hasClients) _down.jumpTo(0);
            }),
          ),
          const SizedBox(height: Space.m),
        ],
        LayoutBuilder(
          builder: (context, box) {
            final need = 112.0 * (b.columns.length + (b.wideFirst ? 1.2 : 0));
            final width = box.maxWidth > need ? box.maxWidth : need;
            return Scrollbar(
              controller: _across,
              thumbVisibility: width > box.maxWidth,
              child: SingleChildScrollView(
                controller: _across,
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.only(
                  bottom: width > box.maxWidth ? Space.m : 0,
                ),
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      line(b.columns, head: true),
                      // Lazy list: a 30-year loan has 360 monthly rows.
                      SizedBox(
                        height: (b.rows.length.clamp(1, 10)) * _rowHeight,
                        child: Scrollbar(
                          controller: _down,
                          child: ListView.builder(
                            controller: _down,
                            primary: false,
                            itemExtent: _rowHeight,
                            itemCount: b.rows.length,
                            itemBuilder: (context, i) => line([
                              for (final v in b.rows[i]) v.format(f),
                            ], band: i.isEven),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
