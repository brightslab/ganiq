// Contract tests that run against every registered module, including ones
// added later.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:omnicalc/core/format/number_formatter.dart';
import 'package:omnicalc/core/math_engine/dec.dart';
import 'package:omnicalc/core/registry/calc_result.dart';
import 'package:omnicalc/core/registry/calculator_module.dart';
import 'package:omnicalc/core/registry/calculator_registry.dart';
import 'package:omnicalc/core/registry/input_spec.dart';
import 'package:omnicalc/features/converters/currency_screen.dart';
import 'package:omnicalc/features/converters/size_tables_screen.dart';
import 'package:omnicalc/features/modules.dart';

final today = DateTime.utc(2026, 12, 24);
const f = NumberFormatter();

void main() {
  final registry = buildRegistry();
  final forms = registry.all.where((m) => m.inputs != null).toList();
  InputValues defaults(CalculatorModule m) =>
      InputValues.initial(m.inputs!, today);
  InputValues filled(String id, Map<String, Object> v) => InputValues(
    registry.find(id)!.inputs!,
    {...defaults(registry.find(id)!).raw, ...v},
  );
  CalcResult ok(String id, [Map<String, Object> v = const {}]) {
    final r = registry.find(id)!.run(filled(id, v));
    expect(r.result, isNotNull, reason: '$id: ${r.errors} ${r.message}');
    return r.result!;
  }

  String row(CalcResult r, String label) =>
      r.rows.firstWhere((x) => x.label == label).value.format(f);

  void drain(CalcResult r) {
    r.toShareText('t', f);
    for (final b in r.blocks) {
      if (b is TableBlock) {
        for (final t in [b, ?b.alternate]) {
          for (final row in t.rows) {
            expect(row.length, t.columns.length, reason: t.title);
          }
        }
      }
      if (b is ColumnsBlock) {
        for (final p in b.points) {
          expect(p.values.length, b.series.length);
        }
      }
    }
  }

  test('every category has modules and defaults compute', () {
    for (final c in CalcCategory.values) {
      expect(registry.inCategory(c), isNotEmpty);
    }
    for (final m in forms) {
      drain(ok(m.id));
    }
  });

  test('inputs survive saving and restoring', () {
    for (final m in forms) {
      final json =
          jsonDecode(jsonEncode(defaults(m).toJson())) as Map<String, dynamic>;
      final back = InputValues.fromJson(m.inputs!, json, DateTime.utc(2030));
      expect(jsonEncode(back.toJson()), jsonEncode(json), reason: m.id);
      // Damaged or outdated history falls back to defaults.
      final junk = InputValues.fromJson(m.inputs!, {
        for (final i in m.inputs!) i.id: 42,
      }, today);
      expect(m.run(junk).result, isNotNull, reason: m.id);
    }
  });

  test('hostile input in every field gives a message, never a crash', () {
    const nasty = [
      '',
      '-5',
      '0',
      'abc',
      '1.2.3',
      '1e999',
      '999999999999999999',
      '0.0000001',
      '−3',
      '1,000',
      '٣',
    ];
    for (final m in forms) {
      for (final on in [false, true]) {
        var base = defaults(m);
        for (final i in m.inputs!.whereType<ToggleInput>()) {
          base = base.with_(i.id, on);
        }
        for (final i in m.inputs!.whereType<NumberInput>()) {
          for (final s in nasty) {
            final r = m.run(base.with_(i.id, s));
            expect(
              r.result != null || r.errors.isNotEmpty || r.message != null,
              isTrue,
              reason: '${m.id}.${i.id} = "$s"',
            );
          }
          for (final s in [i.min, i.max, i.sliderMin, i.sliderMax]) {
            if (s == null) continue;
            final r = m.run(base.with_(i.id, s));
            if (r.result != null) r.result!.toShareText('t', f);
          }
        }
        for (final i in m.inputs!.whereType<ChoiceInput>()) {
          for (final o in i.options.keys) {
            final r = m.run(base.with_(i.id, o));
            if (r.result != null) drain(r.result!);
          }
        }
      }
    }
  });

  test('registry rejects mistakes', () {
    final m = forms.first;
    expect(() => CalculatorRegistry([m, m]), throwsStateError);
    expect(
      () => CalculatorRegistry([
        CalculatorModule(
          id: 'Bad Id',
          title: '',
          subtitle: '',
          category: m.category,
          icon: m.icon,
          inputs: const [],
          compute: m.compute!,
        ),
      ]),
      throwsArgumentError,
    );
    expect(registry.search('acre').map((m) => m.id), contains('area'));
    expect(registry.search('mortgage').single.id, 'home_loan');
    expect(registry.search('zzzz'), isEmpty);
  });

  test('module outputs match the formula benchmarks', () {
    final home = ok('home_loan', {
      'amount': '2500000',
      'rate': '8.5',
      'years': '20',
    });
    expect(home.headline.format(f), '₹21,695.58');
    expect(row(home, 'Total interest'), '₹27,06,939.76');
    expect(row(home, 'Total you pay'), '₹52,06,939.76');

    final edu = ok('education_loan', {
      'amount': '100000', 'rate': '12', 'study': '12', //
      'years': '1', 'months': '0',
    });
    expect(row(edu, 'Loan when EMIs start'), '₹1,12,000.00');
    expect(row(edu, 'Study-period interest'), '₹12,000.00');

    expect(ok('fd').headline.format(f), '₹1,41,477.82');
    expect(ok('fd', {'payout': 'monthly'}).headline.format(f), '₹579.96');
    expect(ok('rd', {'years': '1'}).headline.format(f), '₹62,324.38');
    expect(
      ok('rd', {'years': '1', 'compounding': '4'}).headline.format(f),
      '₹62,310.66',
    );
    expect(ok('sip', {'step': '10'}).headline.format(f), '₹33,74,326.26');
    final lump = ok('lumpsum', {'inflation_on': true});
    expect(lump.headline.format(f), '₹3,10,584.82');
    expect(row(lump, "Worth in today's money"), '₹1,73,428.94');
    expect(
      ok('swp', {
        'amount': '100000', 'withdrawal': '10000', 'years': '10', //
      }).headline.format(f),
      '11 months',
    );
    expect(ok('cagr').headline.format(f), '14.87%');
    expect(ok('gst').headline.format(f), '₹11,800.00');
    expect(
      ok('age', {'dob': DateTime.utc(2000, 2, 29)}).headline.format(f),
      '26 years',
    );
    expect(ok('unit_price').label, 'Best value: Pack 2');
  });

  test('interest-only and zero-rate loans', () {
    final free = ok('car_loan', {'rate': '0', 'years': '5'});
    expect(row(free, 'Total interest'), '₹0.00');
    final none = registry
        .find('car_loan')!
        .run(filled('car_loan', {'years': '0', 'months': '0'}));
    expect(none.message, contains('tenure'));
  });

  test('currency fees', () {
    final r = convertWithFees(
      amount: 100.dec,
      midRate: 90.dec,
      spreadPercent: 2.dec,
      fixedFee: 10.dec,
    );
    expect(r.received, 7938.dec); // (100 − 10) × 90 × 0.98
    expect(r.cost, 1062.dec);
    expect(
      convertWithFees(
        amount: 5.dec,
        midRate: 90.dec,
        spreadPercent: 0.dec,
        fixedFee: 10.dec,
      ).received,
      Dec.zero,
    );
  });

  test('size tables are rectangular', () {
    for (final t in sizeTables) {
      for (final r in t.rows) {
        expect(r.length, t.columns.length, reason: t.name);
      }
    }
  });

  test('live recalculation is fast enough for a slider', () {
    final m = registry.find('home_loan')!;
    final v = filled('home_loan', {
      'years': '30', 'prepay': true, 'extra_monthly': '1000', 'change': true, //
    });
    m.run(v);
    final w = Stopwatch()..start();
    for (var i = 0; i < 20; i++) {
      m.run(v);
    }
    final ms = w.elapsedMicroseconds / 20000;
    // ignore: avoid_print
    print('30-year loan, two schedules: ${ms.toStringAsFixed(2)} ms');
    expect(ms, lessThan(60)); // generous: debug JIT on a busy machine
  });
}
