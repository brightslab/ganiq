/// Declarative input schema. A module lists its inputs; the shared form screen
/// renders, validates, saves and restores them without module-specific code.
library;

import 'package:flutter/widgets.dart';

import '../math_engine/dec.dart';

/// What a number means; decides its symbol, slider feel and grouping.
enum NumberKind { money, percent, plain, whole }

typedef VisibleWhen = bool Function(InputValues values);

sealed class InputSpec {
  const InputSpec({
    required this.id,
    required this.label,
    this.help,
    this.visibleWhen,
  });

  /// Stable key: used in saved history, so never rename it after release.
  final String id;
  final String label;
  final String? help;
  final VisibleWhen? visibleWhen;

  Object initialValue(DateTime today);

  /// Returns an error message for the user, or null when valid.
  String? validate(Object? value);

  /// JSON-safe form for history. Must round-trip through [decode].
  Object encode(Object value);
  Object? decode(Object? json);
}

class NumberInput extends InputSpec {
  const NumberInput({
    required super.id,
    required super.label,
    required this.initial,
    this.kind = NumberKind.plain,
    this.min = '0',
    this.max = '1000000000000',
    this.sliderMin,
    this.sliderMax,
    this.sliderStep,
    this.suffix,
    this.presets = const [],
    this.optional = false,
    super.help,
    super.visibleWhen,
  });

  /// Decimal strings keep the schema `const` and exact.
  final String initial;
  final NumberKind kind;
  final String min;
  final String max;

  /// The slider covers the usual range; typing may go beyond it up to [max].
  final String? sliderMin;
  final String? sliderMax;
  final String? sliderStep;
  final String? suffix;
  final List<String> presets;

  /// An empty optional field counts as zero.
  final bool optional;

  bool get hasSlider => sliderMax != null;

  /// Values are kept as typed text, so "8." or "" survive while editing.
  @override
  Object initialValue(DateTime today) => initial;

  Dec? parse(Object? value) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty) return optional ? Dec.zero : null;
    return Dec.tryParse(text);
  }

  @override
  String? validate(Object? value) {
    final text = '${value ?? ''}'.trim();
    if (text.isEmpty) return optional ? null : 'Enter a value';
    final v = Dec.tryParse(text);
    if (v == null) return 'Enter a number, such as 1250.50';
    if (v < Dec.parse(min)) return 'Must be $min or more';
    if (v > Dec.parse(max)) return 'Must be ${_readable(max)} or less';
    if (kind == NumberKind.whole && !v.isInteger) {
      return 'Enter a whole number';
    }
    return null;
  }

  static String _readable(String n) =>
      n.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

  @override
  Object encode(Object value) => '$value';
  @override
  Object? decode(Object? json) =>
      json is String && json.length <= 64 ? json : null;
}

class ChoiceInput extends InputSpec {
  const ChoiceInput({
    required super.id,
    required super.label,
    required this.options,
    this.initial,
    super.help,
    super.visibleWhen,
  });

  /// value → label, in display order.
  final Map<String, String> options;
  final String? initial;

  @override
  Object initialValue(DateTime today) => initial ?? options.keys.first;
  @override
  String? validate(Object? value) =>
      options.containsKey(value) ? null : 'Choose an option';
  @override
  Object encode(Object value) => value;
  @override
  Object? decode(Object? json) => options.containsKey(json) ? json : null;
}

class ToggleInput extends InputSpec {
  const ToggleInput({
    required super.id,
    required super.label,
    this.initial = false,
    super.help,
    super.visibleWhen,
  });
  final bool initial;

  @override
  Object initialValue(DateTime today) => initial;
  @override
  String? validate(Object? value) => value is bool ? null : 'Choose on or off';
  @override
  Object encode(Object value) => value;
  @override
  Object? decode(Object? json) => json is bool ? json : null;
}

class DateInput extends InputSpec {
  const DateInput({
    required super.id,
    required super.label,
    this.initialOffsetDays = 0,
    this.firstYear = 1900,
    this.lastYear = 2200,
    super.help,
    super.visibleWhen,
  });
  final int initialOffsetDays;
  final int firstYear;
  final int lastYear;

  @override
  Object initialValue(DateTime today) =>
      DateTime.utc(today.year, today.month, today.day + initialOffsetDays);
  @override
  String? validate(Object? value) {
    if (value is! DateTime) return 'Choose a date';
    return value.year < firstYear || value.year > lastYear
        ? 'Choose a year from $firstYear to $lastYear'
        : null;
  }

  @override
  Object encode(Object value) =>
      (value as DateTime).toIso8601String().substring(0, 10);
  @override
  Object? decode(Object? json) {
    final d = json is String ? DateTime.tryParse(json) : null;
    return d == null ? null : DateTime.utc(d.year, d.month, d.day);
  }
}

class TextInput extends InputSpec {
  const TextInput({
    required super.id,
    required super.label,
    this.initial = '',
    this.maxLength = 40,
    super.help,
    super.visibleWhen,
  });
  final String initial;
  final int maxLength;

  @override
  Object initialValue(DateTime today) => initial;
  @override
  String? validate(Object? value) =>
      '${value ?? ''}'.length > maxLength ? 'Too long' : null;
  @override
  Object encode(Object value) => value;
  @override
  Object? decode(Object? json) =>
      json is String && json.length <= maxLength ? json : null;
}

/// A repeatable group of inputs, e.g. cash flows or products to compare.
class RowsInput extends InputSpec {
  const RowsInput({
    required super.id,
    required super.label,
    required this.columns,
    required this.initialRows,
    this.rowName = 'Item',
    this.minRows = 1,
    this.maxRows = 50,
    super.help,
    super.visibleWhen,
  });
  final List<InputSpec> columns;

  /// Overrides per row; missing cells use the column's own initial value.
  /// For a [DateInput] cell give an int: days from today.
  final List<Map<String, Object>> initialRows;
  final String rowName;
  final int minRows;
  final int maxRows;

  Map<String, Object> newRow(
    DateTime today, [
    Map<String, Object> seed = const {},
  ]) => {
    for (final c in columns)
      c.id: switch (seed[c.id]) {
        null => c.initialValue(today),
        final int days when c is DateInput => DateTime.utc(
          today.year,
          today.month,
          today.day + days,
        ),
        final v => v,
      },
  };

  @override
  Object initialValue(DateTime today) => [
    for (final r in initialRows) newRow(today, r),
  ];

  @override
  String? validate(Object? value) {
    if (value is! List || value.length < minRows) {
      return 'Add at least $minRows';
    }
    if (value.length > maxRows) return 'At most $maxRows rows';
    for (final (n, row) in value.cast<Map<String, Object>>().indexed) {
      for (final c in columns) {
        final e = c.validate(row[c.id]);
        if (e != null) return '$rowName ${n + 1}, ${c.label}: $e';
      }
    }
    return null;
  }

  @override
  Object encode(Object value) => [
    for (final row in (value as List).cast<Map<String, Object>>())
      {for (final c in columns) c.id: c.encode(row[c.id]!)},
  ];

  @override
  Object? decode(Object? json) {
    if (json is! List || json.length > maxRows) return null;
    final rows = <Map<String, Object>>[];
    for (final r in json) {
      if (r is! Map) return null;
      final row = <String, Object>{};
      for (final c in columns) {
        final v = c.decode(r[c.id]);
        if (v == null) return null;
        row[c.id] = v;
      }
      rows.add(row);
    }
    return rows;
  }
}

/// Escape hatch for an input the built-in kinds cannot express. Supply your
/// own editor widget; validation, history and layout still work as usual.
class CustomInput extends InputSpec {
  const CustomInput({
    required super.id,
    required super.label,
    required this.initial,
    required this.builder,
    this.validator,
    this.encoder,
    this.decoder,
    super.help,
    super.visibleWhen,
  });
  final Object initial;
  final Widget Function(
    BuildContext context,
    Object value,
    ValueChanged<Object> onChanged,
  )
  builder;
  final String? Function(Object? value)? validator;
  final Object Function(Object value)? encoder;
  final Object? Function(Object? json)? decoder;

  @override
  Object initialValue(DateTime today) => initial;
  @override
  String? validate(Object? value) => validator?.call(value);
  @override
  Object encode(Object value) => encoder?.call(value) ?? '$value';
  @override
  Object? decode(Object? json) => decoder != null ? decoder!(json) : json;
}

/// Typed, read-only view of the form handed to a module's `compute`.
class InputValues {
  InputValues(this._schema, Map<String, Object> raw)
    : raw = Map.unmodifiable(raw);

  factory InputValues.initial(List<InputSpec> schema, DateTime today) =>
      InputValues(schema, {
        for (final s in schema) s.id: s.initialValue(today),
      });

  final List<InputSpec> _schema;
  final Map<String, Object> raw;

  T _get<T>(String id) {
    final v = raw[id];
    if (v is T) return v;
    throw StateError('Input "$id" is not a $T (found ${v.runtimeType})');
  }

  Dec dec(String id) {
    final spec = _schema.firstWhere((s) => s.id == id) as NumberInput;
    return spec.parse(raw[id]) ??
        (throw CalcException('${spec.label}: enter a number'));
  }

  int whole(String id) => dec(id).toInt();
  String choice(String id) => _get<String>(id);
  String text(String id) => _get<String>(id);
  bool flag(String id) => _get<bool>(id);
  DateTime date(String id) => _get<DateTime>(id);
  T custom<T>(String id) => _get<T>(id);

  List<InputValues> rows(String id) {
    final spec = _schema.firstWhere((s) => s.id == id) as RowsInput;
    return [
      for (final r in _get<List<dynamic>>(id))
        InputValues(spec.columns, (r as Map).cast<String, Object>()),
    ];
  }

  bool isVisible(InputSpec s) => s.visibleWhen?.call(this) ?? true;

  /// Error text by input id. Hidden inputs are skipped.
  Map<String, String> validate() => {
    for (final s in _schema)
      if (isVisible(s))
        if (s.validate(raw[s.id]) case final String e) s.id: e,
  };

  InputValues with_(String id, Object value) =>
      InputValues(_schema, {...raw, id: value});

  Map<String, Object> toJson() => {
    for (final s in _schema) s.id: s.encode(raw[s.id]!),
  };

  /// Restores saved values, falling back per field when data no longer fits
  /// the schema, so old history survives an app update.
  static InputValues fromJson(
    List<InputSpec> schema,
    Map<String, Object?> json,
    DateTime today,
  ) {
    return InputValues(schema, {
      for (final s in schema)
        s.id: s.decode(json[s.id]) ?? s.initialValue(today),
    });
  }
}
