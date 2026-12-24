/// Repeats the calculation tests as JavaScript, whose numbers work differently.
/// Run: flutter test --platform chrome test/browser
@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';

import '../core/finance_test.dart' as finance;
import '../core/math_test.dart' as math;
import '../core/metals_test.dart' as metals;
import '../core/modules_test.dart' as modules;
import '../core/motion_test.dart' as motion;
import '../core/spoken_test.dart' as spoken;
import '../core/units_test.dart' as units;

void main() {
  group('math', math.main);
  group('finance', finance.main);
  group('metals', metals.main);
  group('modules', modules.main);
  group('motion', motion.main);
  group('spoken', spoken.main);
  group('units', units.main);
}
