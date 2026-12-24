import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/math_engine/dec.dart';
import '../../core/registry/calculator_module.dart';
import '../../data/repositories/fx_repository.dart';
import '../../design/tokens.dart';
import '../../design/widgets/controls.dart';
import '../../design/widgets/slab.dart';
import '../shared/input_fields.dart';
import '../shared/rate_badge.dart';
import '../shared/screen_frame.dart';
import 'unit_screen.dart';

/// What arrives after the provider's margin and fixed fee.
/// The fee is charged in the source currency, before conversion.
({Dec received, Dec cost}) convertWithFees({
  required Dec amount,
  required Dec midRate,
  required Dec spreadPercent,
  required Dec fixedFee,
}) {
  final sendable = Dec.max(amount - fixedFee, Dec.zero);
  final received = sendable * midRate * (Dec.one - spreadPercent / Dec.hundred);
  return (received: received, cost: amount * midRate - received);
}

class CurrencyScreen extends StatefulWidget {
  const CurrencyScreen({super.key, required this.launch});
  final ModuleLaunch launch;
  @override
  State<CurrencyScreen> createState() => _CurrencyScreenState();
}

class _CurrencyScreenState extends State<CurrencyScreen> {
  static const _paint = Candy.aqua;
  static const _watch = [
    'USD', 'EUR', 'GBP', 'INR', 'AED', 'JPY', 'AUD', 'CAD', 'SGD', 'CNY', //
  ];
  String _amount = '100';
  String _from = 'USD';
  String _to = 'INR';
  bool _fees = false;
  String _spread = '2';
  String _fixed = '0';
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final s = AppScope.of(context);
    final r = widget.launch.restored;
    String read(String k, String fallback) =>
        r?[k] is String ? r![k] as String : fallback;
    _amount = read('amount', _amount);
    final from = read('from', _from);
    final to = read('to', _to);
    if (s.fx.codes.contains(from)) _from = from;
    if (s.fx.codes.contains(to)) _to = to;
    if (r?['fees'] == true) _fees = true;
    _spread = read('spread', _spread);
    _fixed = read('fixed', _fixed);
    if (s.settings.autoRefreshRates && s.fx.isStale) {
      scheduleMicrotask(s.fx.refresh);
    }
  }

  Future<void> _refresh() async {
    final fx = AppScope.of(context).fx;
    final ok = await fx.refresh();
    if (mounted && ok) showNote(context, 'Rates updated');
  }

  Future<void> _editRate(FxRepository fx) async {
    // Edit the currency that is not the US dollar, since rates are per dollar.
    final code = _to == 'USD' ? _from : _to;
    if (code == 'USD') return;
    await showDialog<void>(
      context: context,
      builder: (_) => _RateDialog(fx: fx, code: code),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final f = AppScope.formatterOf(context);
    final t = Theme.of(context).textTheme;
    return ScreenFrame(
      title: widget.launch.module.title,
      subtitle: widget.launch.module.subtitle,
      module: widget.launch.module,
      child: ListenableBuilder(
        listenable: s.fx,
        builder: (context, _) {
          final fx = s.fx;
          final amount = Dec.tryParse(_amount);
          final spread = Dec.tryParse(_spread);
          final fixed = _fixed.trim().isEmpty ? Dec.zero : Dec.tryParse(_fixed);
          final amountError = amount == null
              ? 'Enter an amount'
              : amount.isNegative
              ? 'Must be 0 or more'
              : null;
          final spreadError =
              _fees &&
                  (spread == null || spread.isNegative || spread > Dec.hundred)
              ? 'Enter 0 to 100'
              : null;
          final fixedError = _fees && (fixed == null || fixed.isNegative)
              ? 'Must be 0 or more'
              : null;
          final ok =
              amountError == null && spreadError == null && fixedError == null;
          final mid = fx.cross(_from, _to);
          final home = fx.codes.contains(s.settings.currencyCode)
              ? s.settings.currencyCode
              : 'USD';
          final r = ok
              ? convertWithFees(
                  amount: amount!,
                  midRate: mid,
                  spreadPercent: _fees ? spread! : Dec.zero,
                  fixedFee: _fees ? fixed! : Dec.zero,
                )
              : null;
          String money(Dec v, String code) => f.money(v, symbol: code);
          final manual = {_from, _to}.where(fx.hasManualRate).join(' and ');
          final names = {
            for (final c in fx.codes)
              c: currencyNames[c] == null ? c : '$c · ${currencyNames[c]}',
          };
          final line = r == null
              ? null
              : '${money(amount!, _from)} = ${money(r.received, _to)}';
          return PageBody(
            children: [
              Slab(
                paintwork: _paint,
                padding: const EdgeInsets.all(Space.xl),
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        r == null
                            ? 'Check the highlighted fields'
                            : '${money(amount!, _from)} is about',
                        style: t.titleMedium!.copyWith(color: _paint.ink),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          r == null ? '—' : money(r.received, _to),
                          style: t.displayMedium!.copyWith(color: _paint.ink),
                        ),
                      ),
                      const SizedBox(height: Space.xs),
                      Text(
                        _fees && r != null
                            ? 'Fees and margin cost ${money(r.cost, _to)}'
                            : '1 $_from = ${f.number(mid, significant: 6)} $_to',
                        style: t.bodyLarge!.copyWith(color: _paint.ink),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.m),
              RateBadge(
                asOf: fx.snapshot.asOf,
                bundled: fx.snapshot.source == FxSource.bundled,
                stale: fx.isStale,
                refreshing: fx.refreshing,
                error: fx.error,
                note: manual.isEmpty ? null : 'Using your own rate for $manual',
                onRefresh: _refresh,
              ),
              const SizedBox(height: Space.m),
              Slab(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WellField(
                      value: _amount,
                      label: 'Amount',
                      large: true,
                      suffix: _from,
                      error: amountError,
                      onChanged: (v) => setState(() => _amount = v),
                    ),
                    const SizedBox(height: Space.m),
                    Row(
                      children: [
                        Expanded(
                          child: WellDropdown<String>(
                            label: 'From currency',
                            value: _from,
                            options: names,
                            shortLabels: {for (final c in fx.codes) c: c},
                            onChanged: (v) => setState(() => _from = v),
                          ),
                        ),
                        const SizedBox(width: Space.s),
                        SlabIconButton(
                          icon: Icons.swap_horiz_rounded,
                          label: 'Swap currencies',
                          paintwork: Candy.sun,
                          onPressed: () => setState(() {
                            final from = _from;
                            _from = _to;
                            _to = from;
                          }),
                        ),
                        const SizedBox(width: Space.s),
                        Expanded(
                          child: WellDropdown<String>(
                            label: 'To currency',
                            value: _to,
                            options: names,
                            shortLabels: {for (final c in fx.codes) c: c},
                            onChanged: (v) => setState(() => _to = v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s),
                    SwitchSlab(
                      value: _fees,
                      paintwork: _paint,
                      title: Text(
                        'Include fees and margin',
                        style: t.labelLarge,
                      ),
                      subtitle: Text(
                        'Banks and cards rarely give the mid-market rate.',
                        style: t.bodySmall,
                      ),
                      onChanged: (v) => setState(() => _fees = v),
                    ),
                    if (_fees)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _Labelled(
                              'Margin on the rate',
                              WellField(
                                value: _spread,
                                label: 'Margin on the rate',
                                suffix: '%',
                                error: spreadError,
                                onChanged: (v) => setState(() => _spread = v),
                              ),
                            ),
                          ),
                          const SizedBox(width: Space.m),
                          Expanded(
                            child: _Labelled(
                              'Fixed fee',
                              WellField(
                                value: _fixed,
                                label: 'Fixed fee',
                                suffix: _from,
                                error: fixedError,
                                onChanged: (v) => setState(() => _fixed = v),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Space.l),
              ConverterActions(
                text: line,
                onSave: line == null
                    ? null
                    : () async {
                        await s.remember(widget.launch.module.id, line, {
                          'amount': _amount,
                          'from': _from,
                          'to': _to,
                          'fees': _fees,
                          'spread': _spread,
                          'fixed': _fixed,
                        });
                        if (context.mounted) {
                          showNote(
                            context,
                            s.settings.keepHistory
                                ? 'Saved to history'
                                : 'History is turned off in Settings',
                          );
                        }
                      },
                extra: _from == 'USD' && _to == 'USD'
                    ? null
                    : TactileButton(
                        depth: Depth.chip,
                        onPressed: () => _editRate(fx),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.edit_rounded, size: 20),
                            SizedBox(width: Space.s),
                            Text('Set my own rate'),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: Space.l),
              Slab(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Same amount elsewhere', style: t.titleMedium),
                    const SizedBox(height: Space.xs),
                    for (final code in _watch)
                      if (code != _from && fx.codes.contains(code))
                        InkWell(
                          borderRadius: BorderRadius.circular(Radii.field),
                          onTap: () => setState(() => _to = code),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 11,
                              horizontal: Space.xs,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    currencyNames[code] ?? code,
                                    style: t.bodyMedium,
                                  ),
                                ),
                                Text(
                                  amountError != null
                                      ? '—'
                                      : money(
                                          amount! * fx.cross(_from, code),
                                          code,
                                        ),
                                  style: t.titleMedium,
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: Space.l),
              Slab(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('What 1 of each costs in $home', style: t.titleMedium),
                    const SizedBox(height: Space.xs),
                    for (final code in _watch)
                      if (code != home && fx.codes.contains(code))
                        InkWell(
                          borderRadius: BorderRadius.circular(Radii.field),
                          onTap: () => setState(() {
                            _from = code;
                            _to = home;
                          }),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 11,
                              horizontal: Space.xs,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '1 ${currencyNames[code] ?? code}',
                                    style: t.bodyMedium,
                                  ),
                                ),
                                Text(
                                  money(fx.cross(code, home), home),
                                  style: t.titleMedium,
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(Space.s),
                child: Text(
                  'Rates by Exchange Rate API (exchangerate-api.com), updated '
                  'daily. They are indicative mid-market rates, not an offer.',
                  style: t.bodySmall,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Labelled extends StatelessWidget {
  const _Labelled(this.label, this.child);
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(label, style: Theme.of(context).textTheme.labelLarge),
      ),
      child,
    ],
  );
}

/// Says how old the rates are and where they came from.
class _RateDialog extends StatefulWidget {
  const _RateDialog({required this.fx, required this.code});
  final FxRepository fx;
  final String code;
  @override
  State<_RateDialog> createState() => _RateDialogState();
}

class _RateDialogState extends State<_RateDialog> {
  late String _text = widget.fx.rate(widget.code).toString();
  String? _error;

  Future<void> _save() async {
    final v = Dec.tryParse(_text);
    if (v == null || !v.isPositive) {
      setState(() => _error = 'Enter a rate above zero');
      return;
    }
    await widget.fx.setManualRate(widget.code, v);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: OmniColors.of(context).surface,
    title: Text('Your rate for ${widget.code}'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'How many ${widget.code} for 1 USD? This stays in use until '
          'you go back to the downloaded rate.',
        ),
        const SizedBox(height: Space.m),
        WellField(
          value: _text,
          label: '${widget.code} per US dollar',
          suffix: widget.code,
          error: _error,
          onChanged: (v) => _text = v,
          onSubmitted: (_) => _save(),
        ),
      ],
    ),
    actions: [
      if (widget.fx.hasManualRate(widget.code))
        TextButton(
          onPressed: () async {
            await widget.fx.setManualRate(widget.code, null);
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Use downloaded rate'),
        ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Use this rate')),
    ],
  );
}
