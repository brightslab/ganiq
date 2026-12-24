import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/registry/calc_result.dart';
import '../../core/registry/calculator_module.dart';
import '../../core/registry/input_spec.dart';
import '../../design/tokens.dart';
import '../../design/widgets/controls.dart';
import '../../design/widgets/slab.dart';
import 'input_fields.dart';
import 'result_view.dart';
import 'screen_frame.dart';

/// The one screen behind every schema-driven calculator.
class FormScreen extends StatefulWidget {
  const FormScreen({super.key, required this.launch, this.banner});
  final ModuleLaunch launch;

  /// Shown under the headline, for example how fresh a rate is.
  final Widget? banner;

  @override
  State<FormScreen> createState() => _FormScreenState();
}

class _FormScreenState extends State<FormScreen> {
  CalculatorModule get module => widget.launch.module;
  Paintwork get paintwork => Candy.of(module.category);
  InputValues? _loaded;
  InputValues get _values => _loaded!;
  set _values(InputValues v) => _loaded = v;
  late ({CalcResult? result, Map<String, String> errors, String? message}) _run;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded != null) return;
    final today = AppScope.of(context).today;
    final saved = widget.launch.restored;
    _values = saved == null
        ? InputValues.initial(module.inputs!, today)
        : InputValues.fromJson(module.inputs!, saved, today);
    _run = module.run(_values);
    _showDetails();
  }

  /// A module built from live rates is replaced when they change. The user's
  /// inputs stay; only the result is worked out again.
  @override
  void didUpdateWidget(FormScreen old) {
    super.didUpdateWidget(old);
    if (identical(old.launch.module, module)) return;
    _fields.clear();
    _run = module.run(_values);
    _showDetails();
  }

  /// Fields whose value and error are unchanged keep their old widget, which
  /// lets Flutter skip them: a slider drag rebuilds one field, not the form.
  final Map<String, (Object, String?, Widget)> _fields = {};

  Widget _field(InputSpec spec) {
    final value = _values.raw[spec.id]!;
    final error = _run.errors[spec.id];
    final old = _fields[spec.id];
    if (old != null && old.$1 == value && old.$2 == error) return old.$3;
    final field = InputField(
      spec: spec,
      value: value,
      error: error,
      paintwork: paintwork,
      onChanged: (v) => _set(spec.id, v),
    );
    _fields[spec.id] = (value, error, field);
    return field;
  }

  /// Charts and tables cost far more to lay out than the headline. During a
  /// drag the headline follows every step; the details follow at this pace and
  /// always catch up with the final value.
  static const _detailsPace = Duration(milliseconds: 90);
  Timer? _pacer;
  CalcResult? _detailsFor;
  Widget _details = const SizedBox.shrink();

  void _showDetails() {
    final r = _run.result;
    if (identical(r, _detailsFor)) return;
    _detailsFor = r;
    _details = r == null
        ? const SizedBox.shrink()
        : ResultDetails(result: r, disclaimer: module.disclaimer);
  }

  void _apply(InputValues next) => setState(() {
    _values = next;
    _run = module.run(next);
    if (_pacer != null) return;
    _showDetails();
    _pacer = Timer(_detailsPace, () {
      _pacer = null;
      if (!identical(_run.result, _detailsFor)) setState(_showDetails);
    });
  });

  @override
  void dispose() {
    _pacer?.cancel();
    super.dispose();
  }

  void _set(String id, Object value) => _apply(_values.with_(id, value));

  void _reset() =>
      _apply(InputValues.initial(module.inputs!, AppScope.of(context).today));

  String get _shareText => _run.result!.toShareText(
    module.title,
    AppScope.formatterOf(context),
    disclaimer: module.disclaimer,
  );

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _shareText));
    if (mounted) showNote(context, 'Result copied');
  }

  Future<void> _share() async {
    if (await AppScope.of(context).native.share(_shareText)) return;
    if (mounted) await _copy();
  }

  Future<void> _save() async {
    final s = AppScope.of(context);
    if (!s.settings.keepHistory) {
      showNote(context, 'History is turned off in Settings');
      return;
    }
    await s.remember(
      module.id,
      _run.result!.summary(AppScope.formatterOf(context)),
      _values.toJson(),
    );
    if (mounted) showNote(context, 'Saved to history');
  }

  @override
  Widget build(BuildContext context) {
    final ok = _run.result != null;
    final hasShareSheet = AppScope.of(context).native.hasShareSheet;
    final form = Slab(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final spec in module.inputs!)
            if (_values.isVisible(spec))
              Padding(
                key: ValueKey(spec.id),
                padding: const EdgeInsets.only(bottom: Space.l),
                child: _field(spec),
              ),
        ],
      ),
    );
    final headline = ResultHeadline(
      result: _run.result,
      message: _run.message,
      paintwork: paintwork,
    );
    final actions = Wrap(
      spacing: Space.s,
      runSpacing: Space.s,
      children: [
        _Action(Icons.bookmark_add_rounded, 'Save', ok ? _save : null),
        _Action(Icons.copy_rounded, 'Copy', ok ? _copy : null),
        if (hasShareSheet)
          _Action(Icons.share_rounded, 'Share', ok ? _share : null),
      ],
    );
    final details = _details;
    const gap = SizedBox(height: Space.l);

    return ScreenFrame(
      title: module.title,
      subtitle: module.subtitle,
      module: module,
      actions: [
        SlabIconButton(
          icon: Icons.restart_alt_rounded,
          label: 'Reset inputs',
          onPressed: _reset,
        ),
      ],
      child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < Breakpoints.split) {
            return PageBody(
              children: [
                headline,
                gap,
                if (widget.banner != null) ...[widget.banner!, gap],
                form,
                gap,
                actions,
                gap,
                details,
              ],
            );
          }
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: PageBody(children: [form])),
                  Expanded(
                    flex: 6,
                    child: PageBody(
                      children: [
                        headline,
                        gap,
                        if (widget.banner != null) ...[widget.banner!, gap],
                        actions,
                        gap,
                        details,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action(this.icon, this.label, this.onPressed);
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => TactileButton(
    onPressed: onPressed,
    depth: Depth.chip,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: Space.s),
        Text(label),
      ],
    ),
  );
}
