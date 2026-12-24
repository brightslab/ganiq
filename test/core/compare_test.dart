import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:omnicalc/core/format/number_formatter.dart';
import 'package:omnicalc/core/math_engine/dec.dart';
import 'package:omnicalc/core/math_engine/finance.dart';
import 'package:omnicalc/core/math_engine/funds.dart';
import 'package:omnicalc/core/math_engine/tenure.dart';
import 'package:omnicalc/core/registry/calc_result.dart';
import 'package:omnicalc/core/registry/calculator_module.dart';
import 'package:omnicalc/core/registry/input_spec.dart';
import 'package:omnicalc/data/bank_rates.dart';
import 'package:omnicalc/data/repositories/fund_repository.dart';
import 'package:omnicalc/data/storage/key_value_store.dart';
import 'package:omnicalc/features/compare/bank_modules.dart';

final today = DateTime.utc(2026, 12, 25);

CalcResult ask(CalculatorModule m, Map<String, Object> inputs) {
  var v = InputValues.initial(m.inputs!, today);
  for (final e in inputs.entries) {
    v = v.with_(e.key, e.value);
  }
  final r = m.run(v);
  expect(r.errors, isEmpty);
  expect(r.message, isNull);
  return r.result!;
}

Dec money(ResultValue v) => (v as MoneyValue).value;
List<List<ResultValue>> table(CalcResult r, [int i = 0]) =>
    r.blocks.whereType<TableBlock>().elementAt(i).rows;

void main() {
  test('adding months keeps month ends', () {
    expect(addMonths(DateTime.utc(2027, 1, 31), 1), DateTime.utc(2027, 2, 28));
    expect(addMonths(DateTime.utc(2028, 1, 31), 1), DateTime.utc(2028, 2, 29));
    expect(addMonths(today, 13), DateTime.utc(2028, 1, 25));
  });

  group('published deposit rates', () {
    Dec? rate(String bank, {int months = 0, int days = 0}) => depositRates
        .firstWhere((b) => b.bank == bank)
        .card
        .at(today, addMonths(today, months).add(Duration(days: days)));

    for (final (bank, months, days, expected) in [
      ('State Bank of India', 0, 45, '3.05'),
      ('State Bank of India', 0, 46, '5.00'),
      ('State Bank of India', 11, 0, '5.90'),
      ('State Bank of India', 12, 0, '6.50'),
      ('State Bank of India', 24, 0, '6.65'),
      ('State Bank of India', 36, 0, '6.30'),
      ('State Bank of India', 60, 0, '6.05'),
      ('State Bank of India', 120, 0, '6.05'),
      ('Punjab National Bank', 12, 0, '6.50'),
      ('Punjab National Bank', 12, 1, '6.30'),
      ('Punjab National Bank', 0, 444, '6.85'),
      ('Punjab National Bank', 0, 680, '7.00'),
      ('Punjab National Bank', 60, 0, '6.35'),
      ('Punjab National Bank', 61, 0, '6.00'),
      ('Bank of Baroda', 12, 0, '6.25'),
      ('Bank of Baroda', 0, 555, '6.95'),
      ('Bank of Baroda', 24, 0, '6.60'),
      ('Bank of Baroda', 36, 0, '6.25'),
      ('Union Bank of India', 0, 400, '6.50'),
      ('Union Bank of India', 0, 444, '6.80'),
      ('Union Bank of India', 36, 0, '6.30'),
      ('Central Bank of India', 0, 444, '7.05'),
      ('Central Bank of India', 24, 0, '6.75'),
      ('Central Bank of India', 36, 0, '6.50'),
      ('Indian Bank', 12, 0, '6.40'),
      ('Indian Bank', 18, 0, '6.20'),
      ('Indian Bank', 0, 333, '6.50'),
      ('Punjab & Sind Bank', 12, 0, '5.85'),
      ('Punjab & Sind Bank', 0, 400, '7.10'),
      ('Punjab & Sind Bank', 24, 0, '5.95'),
      ('UCO Bank', 12, 0, '6.25'),
      ('UCO Bank', 0, 535, '6.85'),
      ('UCO Bank', 48, 0, '6.00'),
    ]) {
      test('$bank, $months months $days days', () {
        expect(rate(bank, months: months, days: days), expected.dec);
      });
    }

    test('every bank covers every term from 7 days to 10 years', () {
      for (final b in depositRates) {
        for (var d = 7; d <= 3652; d++) {
          final end = today.add(Duration(days: d));
          final r = b.card.at(today, end);
          expect(r, isNotNull, reason: '${b.bank} $d days');
          expect(r! >= '2.5'.dec && r <= '7.5'.dec, isTrue, reason: b.bank);
          expect(b.seniorExtra.at(today, end), isNotNull, reason: b.bank);
        }
      }
    });
  });

  test('FD comparison ranks banks and matches separate calculations', () {
    final special = ask(compareDeposits, {'years': '0', 'days': '444'});
    expect(money(special.headline), '108873.00'.dec);
    expect(special.caption, 'Central Bank of India at 7.05%');
    expect(table(special), hasLength(8));

    final year = ask(compareDeposits, {'years': '1'});
    expect(money(year.headline), '106660.16'.dec);
    expect(year.caption, contains('State Bank of India'));
    expect(year.caption, contains('Punjab National Bank'));
    expect(money(table(year).last[2]), '105979.59'.dec);

    final senior = ask(compareDeposits, {'years': '5', 'senior': true});
    final sbi = table(senior)
        .firstWhere((r) => (r[0] as TextValue).value == 'State Bank of India');
    expect((sbi[1] as PercentValue).value, '7.05'.dec);
    expect(money(sbi[2]), '141825.84'.dec);
  });

  test('RD comparison and own offers', () {
    final r = ask(compareDeposits, {'kind': 'rd', 'years': '2'});
    expect(money(r.headline), '128761.64'.dec);
    final own = ask(compareDeposits, {
      'years': '1',
      'own': [
        <String, Object>{'name': 'My bank', 'rate': '8'},
      ],
    });
    expect(own.caption, 'My bank at 8%');
  });

  test('loan comparison', () {
    final r = ask(compareLoans, {});
    expect(money(r.headline), '23747.20'.dec);
    expect(r.caption, 'Bank of Baroda, from 7.9%');
    expect(money(table(r)[1][2]), '23891.30'.dec);
    for (final kind in loanRates.keys) {
      ask(compareLoans, {
        'kind': kind,
      }).toShareText('t', const NumberFormatter());
    }
  });

  group('funds', () {
    final bundle = File('assets/data/funds.json').readAsStringSync();
    FundRepository repo(KeyValueStore store, [FundFetcher? fetcher]) =>
        FundRepository(
          store,
          () async => bundle,
          fetcher: fetcher,
          clock: () => DateTime.utc(2027, 1, 6, 12),
        );

    /// A reply in the service's format with every price changed by [factor].
    String prices(FundRepository r, String day, double factor) => [
      'Scheme Code;ISIN;ISIN 2;Scheme Name;Plan;Option;Net Asset Value;Date',
      '',
      'Open Ended Schemes(Equity Scheme - Flexi Cap Fund)',
      for (final f in r.funds)
        '${f.code};-;-;${f.name};Direct Plan;Growth;'
            '${(f.latest * factor).toStringAsFixed(4)};$day',
      '999999;-;-;Another fund;Direct Plan;Growth;N.A.;$day',
    ].join('\r\n');

    test('past results match a separate calculation and XIRR', () async {
      final r = repo(MemoryStore());
      await r.load();
      final flexi = r.funds.where((f) => f.category == 'flexi').toList();
      final sip = pastOutcomes(
        flexi,
        r.months,
        years: 5,
        amount: 5000,
        monthly: true,
      );
      expect(sip, hasLength(27));
      expect(sip.first.fund.name, 'Bank of India Flexi Cap Fund');
      expect(sip.first.value, closeTo(455171.0316, 0.001));
      expect(sip.first.paid, 300000);
      expect(sip.first.yearlyPercent, closeTo(16.7774201, 1e-6));
      final check = xirr([
        for (final m in r.months.skip(r.months.length - 60))
          CashFlow(m, (-5000).dec),
        CashFlow(sip.first.fund.latestOn, '455171.0315978'.dec),
      ]);
      expect(check.toDouble(), closeTo(sip.first.yearlyPercent!, 1e-6));

      final once = pastOutcomes(
        flexi,
        r.months,
        years: 5,
        amount: 5000,
        monthly: false,
      ).first;
      expect(once.fund.name, 'HDFC Flexi Cap Fund');
      expect(once.value, closeTo(11889.756947, 1e-5));
      expect(once.yearlyPercent, closeTo(18.6380035, 1e-6));
    });

    test('the line over time ends at the ranked result', () async {
      final r = repo(MemoryStore());
      await r.load();
      for (final monthly in [true, false]) {
        for (final years in [1, 3, 5, 10]) {
          for (final o in pastOutcomes(
            r.funds,
            r.months,
            years: years,
            amount: 5000,
            monthly: monthly,
          ).take(5)) {
            final line = valueOverTime(
              o.fund,
              years: years,
              amount: 5000,
              monthly: monthly,
            );
            expect(line.values.last, closeTo(o.value, 1e-6));
            expect(line.paid.last, closeTo(o.paid, 1e-6));
            expect(line.values, hasLength(years * 12 + (monthly ? 1 : 2)));
            expect(line.values.first, closeTo(5000, 1e-6));
          }
        }
      }
    });

    test('new month: prices update, the month end is added and kept', () async {
      final store = MemoryStore();
      final asked = <String>[];
      late final FundRepository r;
      r = repo(store, (uri) async {
        asked.add('$uri');
        if (uri == FundRepository.latestPrices) {
          return prices(r, '05-Jan-2027', 1.02);
        }
        // 31 December plays a holiday: a header and no prices.
        return '$uri'.contains('31-Dec-2026')
            ? 'Scheme Code;a;b;c;d;e;Net Asset Value;Date'
            : prices(r, '30-Dec-2026', 1.01);
      });
      await r.load();
      final before = r.funds.first;
      final count = r.months.length;
      expect(await r.refresh(), isTrue, reason: r.error);
      expect(asked, hasLength(3));
      expect(asked.last, contains('frmdt=30-Dec-2026&todt=30-Dec-2026'));
      expect(r.asOf, DateTime.utc(2027, 1, 5));
      expect(r.months, hasLength(count + 1));
      expect(r.months.last, DateTime.utc(2026, 12, 30));
      expect(r.funds.first.latest, closeTo(before.latest * 1.02, 1e-3));
      expect(r.funds.first.monthEnds.last, closeTo(before.latest * 1.01, 1e-3));

      expect(await r.refresh(), isTrue);
      expect(asked, hasLength(4), reason: 'the month end is asked only once');
      expect(r.months, hasLength(count + 1));

      final again = repo(store);
      await again.load();
      expect(again.asOf, DateTime.utc(2027, 1, 5));
      expect(again.isBundled, isFalse);
      expect(again.months, r.months);
      expect(again.funds.first.monthEnds, r.funds.first.monthEnds);
    });

    test('bad replies and damaged files keep the shipped prices', () async {
      for (final bad in [
        '',
        '<html>busy</html>',
        'Scheme Code;a;b;c;d;e;Net Asset Value;Date\n1;a;b;c;d;e;5;x',
      ]) {
        final r = repo(MemoryStore(), (_) async => bad);
        expect(await r.refresh(), isFalse);
        expect(r.error, isNotNull);
        expect(r.isBundled, isTrue);
        expect(r.funds, isNotEmpty);
      }
      final wild = repo(MemoryStore());
      await wild.load();
      final r = repo(
        MemoryStore(),
        (_) async => prices(wild, '29-Dec-2026', 50),
      );
      expect(await r.refresh(), isFalse, reason: 'prices 50 times higher');
      for (final junk in <Object>[
        [],
        {'on': 'x'},
        {'on': '2027-02-01', 'latest': {}, 'months': {}},
        {'on': '2027-02-01', 'latest': 5, 'months': 7},
      ]) {
        final store = MemoryStore()..data['fund_prices'] = jsonEncode(junk);
        final r = repo(store);
        await r.load();
        expect(r.funds, hasLength(139));
      }
    });
  });
}
