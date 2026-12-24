/// The one list to edit when adding a calculator.
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/registry/calculator_module.dart';
import '../core/registry/calculator_registry.dart';
import 'compare/bank_modules.dart';
import 'compare/funds_screen.dart';
import 'converters/converter_modules.dart';
import 'everyday/everyday_modules.dart';
import 'investments/investment_modules.dart';
import 'loans/loan_modules.dart';
import 'metals/metals_screen.dart';
import 'sensors/compass_screen.dart';
import 'sensors/level_screen.dart';
import 'standard/standard_screen.dart';

/// Includes iPhones and Android phones that open the web app.
bool get _isPhone => const {
  TargetPlatform.android,
  TargetPlatform.iOS,
}.contains(defaultTargetPlatform);

/// The compass and the level need a phone's sensors, so PCs leave them out.
CalculatorRegistry buildRegistry({bool? onPhone}) => CalculatorRegistry([
  CalculatorModule.custom(
    id: 'standard',
    title: 'Calculator',
    subtitle: 'Everyday sums with memory',
    category: CalcCategory.everyday,
    icon: Icons.calculate_rounded,
    keywords: const ['basic', 'standard', 'add', 'multiply', 'memory'],
    screen: (l) => StandardScreen(launch: l),
  ),
  CalculatorModule.custom(
    id: 'scientific',
    title: 'Scientific',
    subtitle: 'Trig, logs, powers and roots',
    category: CalcCategory.everyday,
    icon: Icons.functions_rounded,
    keywords: const ['sin', 'cos', 'tan', 'log', 'exponent', 'factorial'],
    screen: (l) => StandardScreen(launch: l, scientific: true),
  ),
  metalsModule,
  ...everydayModules,
  if (onPhone ?? _isPhone) ...[compassModule, levelModule],
  ...converterModules,
  ...investmentModules,
  compareDeposits,
  compareFunds,
  ...loanModules,
  compareLoans,
]);
