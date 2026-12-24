import 'package:material_ui/material_ui.dart';

import '../../app/navigation.dart';
import '../../app/services.dart';
import '../../core/math_engine/expression.dart';
import '../../core/registry/calculator_module.dart';
import '../../design/tokens.dart';
import '../../design/widgets/controls.dart';
import '../../design/widgets/slab.dart';
import '../../design/widgets/tilt_card.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _query = '';
  final FocusNode _searchFocus = FocusNode();

  @override
  void dispose() {
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final f = AppScope.formatterOf(context);
    final t = Theme.of(context).textTheme;
    final searching = _query.trim().isNotEmpty;
    final hits = searching ? s.registry.search(_query) : const [];
    // The search box answers sums too: "1200*18%" shows its result.
    final sum = searching && RegExp(r'\d.*[+\-−*/×÷^%(]').hasMatch(_query)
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
                  child: WellField(
                    value: _query,
                    label: 'Search calculators or type a sum',
                    hint: 'Search, or type a sum like 1200 × 18%',
                    numeric: false,
                    focusNode: _searchFocus,
                    leading: const Icon(Icons.search_rounded),
                    trailing: searching
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(() => _query = ''),
                          )
                        : null,
                    onChanged: (v) => setState(() => _query = v),
                    onSubmitted: (_) {
                      if (hits.length == 1) openModule(context, hits.single);
                    },
                  ),
                ),
              ],
            ),
          ),
          if (searching) ...[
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
            else if (sum == null)
              _pad(
                Padding(
                  padding: const EdgeInsets.only(top: Space.xl),
                  child: Text(
                    'No calculator matches “${_query.trim()}”. '
                    'Try a word like loan, tax or acre.',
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
