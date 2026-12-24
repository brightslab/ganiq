/// Declarative output: modules describe results, shared widgets draw them.
library;

import 'package:flutter/widgets.dart';

import '../format/number_formatter.dart';
import '../math_engine/dec.dart';

/// A number plus how to show it. Formatting waits until display time so that
/// changing the currency symbol or digit grouping updates every screen.
sealed class ResultValue {
  const ResultValue();
  const factory ResultValue.money(Dec v) = MoneyValue;
  const factory ResultValue.percent(Dec v) = PercentValue;
  const factory ResultValue.number(Dec v, [String unit]) = NumberValue;
  const factory ResultValue.text(String v) = TextValue;

  String format(NumberFormatter f);
}

class MoneyValue extends ResultValue {
  const MoneyValue(this.value);
  final Dec value;
  @override
  String format(NumberFormatter f) => f.money(value);
}

class PercentValue extends ResultValue {
  const PercentValue(this.value);
  final Dec value;
  @override
  String format(NumberFormatter f) => f.percent(value);
}

class NumberValue extends ResultValue {
  const NumberValue(this.value, [this.unit = '']);
  final Dec value;
  final String unit;
  @override
  String format(NumberFormatter f) =>
      unit.isEmpty ? f.number(value) : '${f.number(value)} $unit';
}

class TextValue extends ResultValue {
  const TextValue(this.value);
  final String value;
  @override
  String format(NumberFormatter f) => value;
}

class ResultRow {
  const ResultRow(this.label, this.value, {this.emphasis = false});
  final String label;
  final ResultValue value;
  final bool emphasis;
}

/// Extra blocks below the headline, drawn in list order.
sealed class ResultBlock {
  const ResultBlock(this.title);
  final String title;
}

class ChartSlice {
  const ChartSlice(this.label, this.value);
  final String label;
  final Dec value;
}

/// Parts of a whole, drawn as an extruded 3D ring.
class ShareBlock extends ResultBlock {
  const ShareBlock(super.title, this.slices);
  final List<ChartSlice> slices;
}

/// Stacked 3D columns over time. `points[i].values` lines up with [series].
class ColumnsBlock extends ResultBlock {
  const ColumnsBlock(super.title, {required this.series, required this.points});
  final List<String> series;
  final List<ColumnPoint> points;
}

/// Lines over time. The last series is drawn quietly, as something to compare
/// the others with. `points[i].values` lines up with [series].
class LinesBlock extends ResultBlock {
  const LinesBlock(super.title, {required this.series, required this.points});
  final List<String> series;
  final List<ColumnPoint> points;
}

class ColumnPoint {
  const ColumnPoint(this.label, this.values);
  final String label;
  final List<Dec> values;
}

class GaugeBand {
  const GaugeBand(this.label, this.upTo, this.color);
  final String label;
  final Dec upTo;
  final Color color;
}

class GaugeBlock extends ResultBlock {
  const GaugeBlock(
    super.title, {
    required this.min,
    required this.value,
    required this.bands,
  });
  final Dec min;
  final Dec value;
  final List<GaugeBand> bands;
}

/// A scrollable table; [alternate] is an optional finer view (e.g. monthly).
class TableBlock extends ResultBlock {
  const TableBlock(
    super.title, {
    required this.columns,
    required this.rows,
    this.label = 'Yearly',
    this.alternate,
    this.wideFirst = false,
  });
  final List<String> columns;
  final List<List<ResultValue>> rows;
  final String label;
  final TableBlock? alternate;

  /// Gives the first column room for names instead of short labels.
  final bool wideFirst;
}

/// Hook for a renderer the built-in blocks do not cover.
class CustomBlock extends ResultBlock {
  const CustomBlock(super.title, this.builder);
  final WidgetBuilder builder;
}

class CalcResult {
  const CalcResult({
    required this.label,
    required this.headline,
    this.caption,
    this.rows = const [],
    this.blocks = const [],
    this.notes = const [],
  });

  final String label;
  final ResultValue headline;
  final String? caption;
  final List<ResultRow> rows;
  final List<ResultBlock> blocks;
  final List<String> notes;

  String summary(NumberFormatter f) => '$label: ${headline.format(f)}';

  /// Plain text for the copy and share actions.
  String toShareText(String title, NumberFormatter f, {String? disclaimer}) => [
    'Ganiq · $title',
    summary(f),
    ?caption,
    for (final r in rows) '${r.label}: ${r.value.format(f)}',
    if (disclaimer != null) '\n$disclaimer',
  ].join('\n');
}
