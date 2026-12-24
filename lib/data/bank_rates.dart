/// Published rates of India's public-sector banks, copied from each bank's own
/// website. `tool/check_bank_rates.py` reports when a page has changed.
///
/// Only rates with a date and an official page belong here. Canara Bank, Bank
/// of India, Bank of Maharashtra and Indian Overseas Bank could not be read.
library;

import '../core/math_engine/tenure.dart';

/// When a person last compared every figure with the banks' pages.
const String bankRatesChecked = '25 Dec 2026';

class DepositRates {
  DepositRates({
    required this.bank,
    required this.from,
    required this.page,
    required String card,
    required String seniorExtra,
  }) : card = RateCard(card),
       seniorExtra = RateCard(seniorExtra);
  final String bank;
  final String from;
  final String page;

  /// General public, below ₹3 crore, early withdrawal allowed.
  final RateCard card;

  /// Added for residents aged 60 or over.
  final RateCard seniorExtra;
}

final List<DepositRates> depositRates = [
  DepositRates(
    bank: 'State Bank of India',
    from: '15 Dec 2026',
    page: 'sbi.bank.in/web/interest-rates/deposit-rates/retail-domestic-term-deposits',
    card:
        '45d 3.05, 90d 5.00, 179d 5.20, 210d 5.65, <12m 5.90, <24m 6.50, '
        '<36m 6.65, <60m 6.30, 120m 6.05',
    seniorExtra: '<60m 0.50, 120m 1.00',
  ),
  DepositRates(
    bank: 'Punjab National Bank',
    from: '18 Dec 2026',
    page: 'pnb.bank.in/Interest-Rates-Deposit.html',
    card:
        '45d 3.00, 90d 5.50, 179d 5.75, 270d 6.25, 302d 6.40, =303d 6.35, '
        '<12m 6.40, 12m 6.50, 443d 6.30, =444d 6.85, 679d 6.30, =680d 7.00, '
        '36m 6.30, 1203d 6.35, =1204d 6.30, 60m 6.35, 120m 6.00',
    seniorExtra: '60m 0.50, 120m 0.60',
  ),
  DepositRates(
    bank: 'Bank of Baroda',
    from: '14 Dec 2026',
    page: 'bankofbaroda.bank.in/interest-rate-and-service-charges/deposits-interest-rates',
    card:
        '45d 3.50, 180d 5.00, 210d 5.50, 270d 5.75, <12m 6.00, 12m 6.25, '
        '=444d 6.60, =555d 6.95, 24m 6.60, 36m 6.25, 60m 6.30, 120m 6.00',
    seniorExtra: '36m 0.50, 60m 0.60, 120m 1.00',
  ),
  DepositRates(
    bank: 'Union Bank of India',
    from: '21 Dec 2026',
    page: 'unionbankofindia.bank.in/en/details/rate-of-interest',
    card:
        '14d 2.70, 30d 2.80, 45d 3.10, 90d 4.25, 120d 4.50, 180d 5.15, '
        '270d 5.70, 364d 6.00, 443d 6.50, =444d 6.80, '
        '554d 6.50, =555d 6.95, 996d 6.40, 120m 6.30',
    seniorExtra: '120m 0.50',
  ),
  DepositRates(
    bank: 'Central Bank of India',
    from: '21 Dec 2026',
    page: 'centralbank.bank.in/en/interest-rates-on-deposit',
    card:
        '14d 3.00, 45d 3.50, 59d 4.25, 90d 4.00, 179d 4.25, 270d 5.50, '
        '=333d 6.65, 364d 6.00, =444d 7.05, =555d 6.30, <24m 6.30, <36m 6.75, '
        '120m 6.50',
    seniorExtra: '120m 0.50',
  ),
  DepositRates(
    bank: 'Indian Bank',
    from: '16 Dec 2026',
    page: 'indianbank.bank.in/departments/deposit-rates',
    card:
        '29d 2.80, 45d 3.00, 90d 3.25, 120d 3.50, 180d 3.85, <9m 4.50, '
        '=333d 6.50, <12m 4.75, 12m 6.40, =444d 7.00, =500d 6.40, <24m 6.20, '
        '<36m 6.15, <60m 6.05, 120m 6.00',
    seniorExtra: '60m 0.50, 120m 0.75',
  ),
  DepositRates(
    bank: 'Punjab & Sind Bank',
    from: '17 Dec 2026',
    page: 'punjabandsind.bank.in/content/interestdom',
    card:
        '45d 2.85, 150d 3.35, 364d 4.85, 12m 5.85, =366d 6.35, 399d 5.60, '
        '=400d 7.10, 499d 5.85, =500d 6.90, =666d 6.85, <24m 5.85, <36m 5.95, '
        '<60m 5.85, 60m 5.95, 120m 5.85',
    seniorExtra: '179d 0, 120m 0.50',
  ),
  DepositRates(
    bank: 'UCO Bank',
    from: '7 Dec 2026',
    page: 'uco.bank.in/en/web/guest/interest-rates-on-deposit-schemes',
    card:
        '29d 2.90, 45d 3.00, 90d 3.50, 150d 4.25, 180d 4.75, 364d 5.25, '
        '=444d 6.60, =535d 6.85, 36m 6.25, 120m 6.00',
    seniorExtra: '12m 0.25, 120m 0.50',
  ),
];

/// The lowest advertised rate and, where published, the highest.
class LoanRates {
  const LoanRates(this.bank, this.low, this.high, this.from, this.page);
  final String bank;
  final String low;
  final String? high;
  final String from;
  final String page;
}

const _sbi =
    'sbi.bank.in/web/interest-rates/interest-rates/loan-schemes-interest-rates';
const _baroda =
    'bankofbaroda.bank.in/interest-rate-and-service-charges/retail-loans-interest-rates';

/// Bank of Baroda's figures are worked out from its 8.65% repo-linked rate of
/// 5 Dec 2026 plus each loan's published spread, because the "effective rate"
/// column on its page still used the older 8.15%.
const Map<String, List<LoanRates>> loanRates = {
  'home': [
    LoanRates('State Bank of India', '8.00', null, '15 Oct 2026', _sbi),
    LoanRates('Bank of Baroda', '7.90', '9.65', '5 Dec 2026', _baroda),
  ],
  'car': [
    LoanRates('State Bank of India', '8.65', '9.60', '22 Dec 2026', _sbi),
    LoanRates('Bank of Baroda', '8.35', '12.05', '5 Dec 2026', _baroda),
  ],
  'personal': [
    LoanRates('State Bank of India', '10.00', '15.00', '15 Dec 2025', _sbi),
    LoanRates('Bank of Baroda', '10.90', '18.25', '5 Dec 2026', _baroda),
  ],
  'education': [
    LoanRates('State Bank of India', '7.65', '10.65', '15 Dec 2026', _sbi),
    LoanRates('Bank of Baroda', '7.60', '10.65', '5 Dec 2026', _baroda),
  ],
};
