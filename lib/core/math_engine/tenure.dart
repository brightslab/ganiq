/// Deposit terms and the rate slabs banks publish for them.
library;

import 'dec.dart';

/// Calendar months after [from]; month ends stay month ends.
DateTime addMonths(DateTime from, int months) {
  final last = DateTime.utc(from.year, from.month + months + 1, 0).day;
  return DateTime.utc(
    from.year,
    from.month + months,
    from.day < last ? from.day : last,
  );
}

/// One entry of a rate card, written the way banks print it:
/// `45d` up to 45 days, `<12m` under 12 months, `=444d` exactly 444 days.
class RateSlab {
  const RateSlab(this.exact, this.under, this.count, this.months, this.value);

  factory RateSlab.parse(String text) {
    final m = RegExp(r'^([<=]?)(\d+)([dm]) ([\d.]+)$').firstMatch(text)!;
    return RateSlab(
      m[1] == '=',
      m[1] == '<',
      int.parse(m[2]!),
      m[3] == 'm',
      Dec.parse(m[4]!),
    );
  }

  final bool exact;
  final bool under;
  final int count;
  final bool months;
  final Dec value;

  bool covers(DateTime start, DateTime end) {
    final bound = months
        ? addMonths(start, count)
        : start.add(Duration(days: count));
    if (exact) return end == bound;
    return under ? end.isBefore(bound) : !end.isAfter(bound);
  }

  String get term => !months
      ? '$count days'
      : count % 12 != 0
      ? '$count months'
      : count == 12
      ? '1 year'
      : '${count ~/ 12} years';
}

class RateCard {
  RateCard(String text)
    : slabs = [for (final s in text.split(', ')) RateSlab.parse(s)];
  final List<RateSlab> slabs;

  /// Null when the bank does not offer the term. A special term such as 444
  /// days wins over the range around it.
  Dec? at(DateTime start, DateTime end) {
    for (final s in slabs) {
      if (s.exact && s.covers(start, end)) return s.value;
    }
    for (final s in slabs) {
      if (!s.exact && s.covers(start, end)) return s.value;
    }
    return null;
  }
}
