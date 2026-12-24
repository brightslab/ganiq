/// The one type a new calculator has to provide.
library;

import 'package:flutter/widgets.dart';

import '../math_engine/dec.dart';
import 'calc_result.dart';
import 'input_spec.dart';

enum CalcCategory {
  everyday('Everyday', 'Bills, tax, dates and health'),
  converters('Converters', 'Units, sizes and currency'),
  investments('Investments', 'Deposits, funds and returns'),
  loans('Loans', 'EMI, prepayment and rate changes');

  const CalcCategory(this.title, this.tagline);
  final String title;
  final String tagline;
}

typedef Compute = CalcResult Function(InputValues input);

/// Passed to a custom screen; [restored] holds inputs reopened from history.
class ModuleLaunch {
  const ModuleLaunch(this.module, {this.restored});
  final CalculatorModule module;
  final Map<String, Object?>? restored;
}

class CalculatorModule {
  /// A form calculator: schema in, result out. The shared screen adds
  /// validation, live updates, history, favourites, copy and share.
  const CalculatorModule({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.icon,
    required List<InputSpec> this.inputs,
    required Compute this.compute,
    this.keywords = const [],
    this.disclaimer,
  }) : screen = null;

  /// A calculator that needs its own screen, such as the keypad.
  const CalculatorModule.custom({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.icon,
    required Widget Function(ModuleLaunch launch) this.screen,
    this.keywords = const [],
    this.disclaimer,
  }) : inputs = null,
       compute = null;

  /// Stable key used by history and favourites. Never rename after release.
  final String id;
  final String title;
  final String subtitle;
  final CalcCategory category;

  /// Drawn as an extruded 3D glyph on the dashboard card.
  final IconData icon;
  final List<String> keywords;
  final List<InputSpec>? inputs;
  final Compute? compute;
  final Widget Function(ModuleLaunch launch)? screen;
  final String? disclaimer;

  bool matches(String query) {
    final text = '$title $subtitle ${category.title} ${keywords.join(' ')}'
        .toLowerCase();
    return query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .every((word) => text.contains(word));
  }

  /// Validates, then computes. Any arithmetic failure becomes a message
  /// instead of a crash, whatever a module's formula does.
  ({CalcResult? result, Map<String, String> errors, String? message}) run(
    InputValues values,
  ) {
    final errors = values.validate();
    if (errors.isNotEmpty) {
      return (result: null, errors: errors, message: null);
    }
    try {
      return (result: compute!(values), errors: const {}, message: null);
    } on CalcException catch (e) {
      return (result: null, errors: const {}, message: e.message);
    }
  }
}
