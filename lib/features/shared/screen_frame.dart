import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/registry/calculator_module.dart';
import '../../design/tokens.dart';
import '../../design/widgets/slab.dart';

/// Ground, title bar and favourite button shared by every calculator screen.
class ScreenFrame extends StatelessWidget {
  const ScreenFrame({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.module,
    this.actions = const [],
  });
  final String title;
  final String? subtitle;
  final CalculatorModule? module;
  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = OmniColors.of(context);
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      body: Ground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.l,
                  Space.m,
                  Space.l,
                  Space.s,
                ),
                child: Row(
                  children: [
                    if (canPop) ...[
                      SlabIconButton(
                        icon: Icons.arrow_back_rounded,
                        label: 'Back',
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: Space.m),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: t.titleLarge,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              style: t.bodySmall!.copyWith(color: c.inkMuted),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    for (final a in actions) ...[
                      const SizedBox(width: Space.s),
                      a,
                    ],
                    if (module != null) ...[
                      const SizedBox(width: Space.s),
                      FavoriteButton(module!),
                    ],
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class FavoriteButton extends StatelessWidget {
  const FavoriteButton(this.module, {super.key});
  final CalculatorModule module;

  @override
  Widget build(BuildContext context) {
    final favorites = AppScope.of(context).favorites;
    return ListenableBuilder(
      listenable: favorites,
      builder: (context, _) {
        final on = favorites.contains(module.id);
        return SlabIconButton(
          icon: on ? Icons.star_rounded : Icons.star_outline_rounded,
          label: on ? 'Remove from favourites' : 'Add to favourites',
          selected: on,
          paintwork: on ? Candy.sun : null,
          onPressed: () => favorites.toggle(module.id),
        );
      },
    );
  }
}

/// Scrolling page body, centred on wide windows.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.maxWidth = 760});
  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: EdgeInsets.fromLTRB(
      Space.l,
      Space.s,
      Space.l,
      Space.xxl + MediaQuery.paddingOf(context).bottom,
    ),
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}
