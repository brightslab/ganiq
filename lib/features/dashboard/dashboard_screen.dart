import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation.dart';
import '../../app/services.dart';
import '../../core/converters/speech_grammar.dart';
import '../../core/converters/spoken_conversion.dart';
import '../../core/converters/spoken_metal.dart';
import '../../core/converters/spoken_words.dart';
import '../../core/math_engine/expression.dart';
import '../../core/registry/calculator_module.dart';
import '../../data/platform/native_bridge.dart';
import '../../design/tokens.dart';
import '../../design/widgets/controls.dart';
import '../../design/widgets/slab.dart';
import '../../design/widgets/tilt_card.dart';
import 'conversion_card.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _query = '';
  final FocusNode _searchFocus = FocusNode();
  bool _listening = false;

  /// Recording has ended and the words are being worked out.
  bool _reading = false;

  /// Shown under the search box when listening gave no answer.
  String? _speechNote;

  static const _example = 'Say something like “5 kilometres to miles”';

  Listenable? _rates;
  void _onRates() {
    // Only an answer on screen depends on them.
    if (_query.isNotEmpty) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = AppScope.of(context);
    _rates?.removeListener(_onRates);
    _rates = Listenable.merge([s.metals, s.fx])..addListener(_onRates);
  }

  @override
  void dispose() {
    _rates?.removeListener(_onRates);
    _searchFocus.dispose();
    super.dispose();
  }

  void _setQuery(String v) => setState(() {
    _query = v;
    _speechNote = null;
  });

  Future<void> _toggleListening() async {
    final s = AppScope.of(context);
    if (_listening) return s.native.stopListening();
    _searchFocus.unfocus();
    setState(() {
      _listening = true;
      _reading = false;
      _speechNote = null;
    });
    final heard = await s.native.listen(
      prompt: _example,
      hint: speechHint,
      onRecorded: () {
        if (mounted) setState(() => _reading = true);
      },
      grammar: () => buildSpeechGrammar(s.units, s.fx.codes),
    );
    if (!mounted) return;
    final parser = SpokenConversionParser(s.units, s.fx.codes);
    setState(() {
      _listening = false;
      if (heard.problem case final SpeechProblem p) {
        _speechNote = _explain(
          p,
          onPhone: defaultTargetPlatform == TargetPlatform.android,
        );
      } else {
        // The phone's best guess is not always the one that makes sense.
        _query = heard.guesses.firstWhere(
          (g) => parser.parse(g) != null || parseSpokenMetal(g) != null,
          orElse: () => heard.guesses.first,
        );
      }
    });
  }

  static String? _explain(
    SpeechProblem p, {
    required bool onPhone,
  }) => switch (p) {
    SpeechProblem.cancelled => null,
    SpeechProblem.notHeard => 'Didn’t catch a conversion. $_example.',
    SpeechProblem.noPermission when kIsWeb =>
      'The browser isn’t allowed to use the microphone. Allow it for this site '
          'and turn on Dictation in the phone’s settings.',
    SpeechProblem.noMicrophone when kIsWeb =>
      'The microphone isn’t available. Another app may be using it.',
    SpeechProblem.unavailable when kIsWeb =>
      'Speech isn’t available in this browser. Tap the search box and use the '
          'microphone on your keyboard instead.',
    SpeechProblem.noPermission when onPhone =>
      'OmniCalc isn’t allowed to use the microphone. Tap the microphone and '
          'choose Allow, or turn it on in the phone’s Settings, under Apps, '
          'OmniCalc, Permissions.',
    SpeechProblem.noMicrophone when onPhone =>
      'The microphone isn’t available. Another app may be using it, such as a '
          'phone call.',
    SpeechProblem.noPermission =>
      'Windows is blocking the microphone. In Windows Settings, open '
          'Privacy & security, then Microphone, and allow desktop apps.',
    SpeechProblem.noMicrophone =>
      'No microphone is working. Check the input device in Windows '
          'Settings, under System, then Sound.',
    SpeechProblem.unavailable =>
      'Speech isn’t available on this device. You can type the same words '
          'here instead.',
  };

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final f = AppScope.formatterOf(context);
    final t = Theme.of(context).textTheme;
    final searching = _query.trim().isNotEmpty;
    final hits = searching ? s.registry.search(_query) : const [];
    // So does a typed or spoken conversion: "5 km to miles".
    final asked = searching
        ? SpokenConversionParser(s.units, s.fx.codes).parse(_query)
        : null;
    // A bare jeweller's weight, "2.783 grams", also shows its gold value.
    var metal = searching ? parseSpokenMetal(_query) : null;
    if (metal == null && asked != null) {
      final bare = parseSpokenMetal('$_query gold');
      if (bare != null &&
          const {'g', 'tola', 'sovereign'}.contains(bare.unit)) {
        metal = bare;
      }
    }
    final answers = [
      if (metal != null) ConversionAnswer.metal(metal, s, f),
      if (asked != null) ConversionAnswer.of(asked, s, f),
    ];
    final answer = answers.firstOrNull;
    // The search box answers sums too: "1200*18%" shows its result.
    final sum =
        searching &&
            answer == null &&
            RegExp(r'\d.*[+\-−*/×÷^%(]').hasMatch(_query)
        ? const ExpressionEvaluator().preview(_query)
        : null;

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          _pad(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: Space.l),
                Semantics(
                  header: true,
                  child: Text('OmniCalc', style: t.headlineMedium),
                ),
                const SizedBox(height: Space.m),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Row(
                    children: [
                      Expanded(
                        child: WellField(
                          value: _query,
                          label:
                              'Search calculators, or type a sum or conversion',
                          hint: 'Search, 1200 × 18%, or 5 km to miles',
                          numeric: false,
                          maxLength: 160,
                          focusNode: _searchFocus,
                          leading: const Icon(Icons.search_rounded),
                          trailing: searching
                              ? IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () => _setQuery(''),
                                )
                              : null,
                          onChanged: _setQuery,
                          onSubmitted: (_) {
                            if (answer != null) {
                              answer.open(context);
                            } else if (hits.length == 1) {
                              openModule(context, hits.single);
                            }
                          },
                        ),
                      ),
                      if (s.native.hasSpeech) ...[
                        const SizedBox(width: Space.s),
                        SlabIconButton(
                          icon: _listening
                              ? Icons.stop_rounded
                              : Icons.mic_rounded,
                          label: _listening
                              ? 'Stop listening'
                              : 'Speak a conversion',
                          paintwork: _listening ? Candy.rose : Candy.aqua,
                          onPressed: _toggleListening,
                        ),
                      ],
                    ],
                  ),
                ),
                if (_listening || _speechNote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.m),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _reading && _listening
                            ? 'Working out what you said…'
                            : _listening
                            ? 'Listening… $_example.'
                            : _speechNote!,
                        style: t.bodyLarge,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (searching) ...[
            for (final a in answers)
              _pad(
                Padding(
                  padding: const EdgeInsets.only(top: Space.l),
                  child: ConversionCard(a),
                ),
              ),
            if (sum != null)
              _pad(
                Padding(
                  padding: const EdgeInsets.only(top: Space.l),
                  child: Slab(
                    paintwork: Candy.sun,
                    child: Text(
                      '= ${f.number(sum)}',
                      style: t.headlineMedium!.copyWith(color: Candy.sun.ink),
                    ),
                  ),
                ),
              ),
            if (hits.isNotEmpty)
              _grid(hits.cast<CalculatorModule>())
            else if (sum == null && answer == null)
              _pad(
                Padding(
                  padding: const EdgeInsets.only(top: Space.xl),
                  child: Text(
                    'Nothing matches “${_query.trim()}”. '
                    'Try a word like loan or tax, or 5 km to miles.',
                    style: t.bodyLarge,
                  ),
                ),
              ),
          ] else ...[
            _pad(
              ListenableBuilder(
                listenable: s.favorites,
                builder: (context, _) {
                  final mine = [
                    for (final id in s.favorites.ids) ?s.registry.find(id),
                  ];
                  if (mine.isEmpty) return const SizedBox(height: Space.s);
                  return Padding(
                    padding: const EdgeInsets.only(top: Space.l),
                    child: Wrap(
                      spacing: Space.m,
                      runSpacing: Space.m,
                      children: [for (final m in mine) _FavoriteChip(m)],
                    ),
                  );
                },
              ),
            ),
            for (final c in CalcCategory.values) ...[
              _pad(
                Padding(
                  padding: const EdgeInsets.only(top: Space.xl),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: Semantics(
                          header: true,
                          child: Text(
                            c.title,
                            style: t.titleLarge!.copyWith(
                              color: OmniColors.of(context).accent(c),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: Space.m),
                      Expanded(
                        child: Text(
                          c.tagline,
                          style: t.bodySmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _grid(s.registry.inCategory(c)),
            ],
          ],
          // Clears the floating dock.
          SliverToBoxAdapter(
            child: SizedBox(height: 110 + MediaQuery.paddingOf(context).bottom),
          ),
        ],
      ),
    );
  }

  static Widget _pad(Widget child) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: Space.l),
    sliver: SliverToBoxAdapter(child: child),
  );

  static Widget _grid(List<CalculatorModule> modules) => Builder(
    builder: (context) {
      // Grow cards with the text size so large type is not clipped.
      final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, 0),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisExtent: 92 + 82 * scale.clamp(1, 2.2),
            crossAxisSpacing: Space.l,
            mainAxisSpacing: Space.l,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, i) => ModuleCard(modules[i]),
            childCount: modules.length,
          ),
        ),
      );
    },
  );
}

class ModuleCard extends StatelessWidget {
  const ModuleCard(this.module, {super.key});
  final CalculatorModule module;

  @override
  Widget build(BuildContext context) {
    final p = Candy.of(module.category);
    final t = Theme.of(context).textTheme;
    return Tilt(
      builder: (context, tilt) => TactileButton(
        onPressed: () => openModule(context, module),
        paintwork: p,
        depth: Depth.card,
        radius: Radii.card,
        padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.m, Space.s),
        semanticLabel: '${module.title}. ${module.subtitle}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Transform.translate(
              offset: tilt * 7,
              child: ExtrudedIcon(module.icon, paintwork: p),
            ),
            const Spacer(),
            Text(
              module.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.titleMedium!.copyWith(color: p.ink),
            ),
            // Two lines are always reserved, so titles line up across a row.
            SizedBox(
              height: MediaQuery.textScalerOf(context).scale(13.5) * 2.5 + 2,
              child: Text(
                module.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: t.bodySmall!.copyWith(color: p.ink, height: 1.25),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FavoriteChip extends StatelessWidget {
  const _FavoriteChip(this.module);
  final CalculatorModule module;
  @override
  Widget build(BuildContext context) => TactileButton(
    onPressed: () => openModule(context, module),
    semanticLabel: 'Favourite: ${module.title}',
    padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.l, Space.s),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExtrudedIcon(
          module.icon,
          paintwork: Candy.of(module.category),
          size: 24,
          depth: 3,
          onNeutral: true,
        ),
        const SizedBox(width: Space.s),
        Text(module.title),
      ],
    ),
  );
}
