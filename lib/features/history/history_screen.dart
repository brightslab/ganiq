import 'package:material_ui/material_ui.dart';

import '../../app/navigation.dart';
import '../../app/services.dart';
import '../../core/format/number_formatter.dart';
import '../../data/repositories/history_repository.dart';
import '../../design/tokens.dart';
import '../../design/widgets/controls.dart';
import '../../design/widgets/slab.dart';
import '../../design/widgets/tilt_card.dart';
import '../shared/screen_frame.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final c = OmniColors.of(context);
    return ListenableBuilder(
      listenable: s.history,
      builder: (context, _) {
        final items = s.history.entries;

        void change(Future<void> Function() action, String note) {
          final before = [...s.history.entries];
          action();
          showNote(
            context,
            note,
            action: 'Undo',
            onAction: () => s.history.restore(before),
          );
        }

        return ScreenFrame(
          title: 'History',
          subtitle: 'Kept on this device only',
          actions: [
            if (items.isNotEmpty)
              SlabIconButton(
                icon: Icons.delete_sweep_rounded,
                label: 'Clear history',
                onPressed: () => change(s.history.clear, 'History cleared'),
              ),
          ],
          child: items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(Space.xxl),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const ExtrudedIcon(
                          Icons.history_rounded,
                          paintwork: Candy.sun,
                          size: 72,
                          depth: 9,
                          onNeutral: true,
                        ),
                        const SizedBox(height: Space.l),
                        Text('Nothing saved yet', style: t.titleLarge),
                        const SizedBox(height: Space.xs),
                        Text(
                          'Press = on the calculator, or Save on any other '
                          'result, and it will show here.',
                          textAlign: TextAlign.center,
                          style: t.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    Space.l,
                    Space.s,
                    Space.l,
                    110 + MediaQuery.paddingOf(context).bottom,
                  ),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: Space.m),
                  itemBuilder: (context, i) {
                    final HistoryEntry e = items[i];
                    final m = s.registry.find(e.moduleId);
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: TactileButton(
                          onPressed: m == null
                              ? null
                              : () =>
                                    openModule(context, m, restored: e.inputs),
                          padding: const EdgeInsets.fromLTRB(
                            Space.l,
                            Space.m,
                            Space.xs,
                            Space.m,
                          ),
                          child: Row(
                            children: [
                              if (m != null)
                                ExtrudedIcon(
                                  m.icon,
                                  paintwork: Candy.of(m.category),
                                  size: 28,
                                  depth: 4,
                                  onNeutral: true,
                                ),
                              const SizedBox(width: Space.m),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      e.summary,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.titleMedium,
                                    ),
                                    Text(
                                      '${m?.title ?? 'Removed calculator'} · '
                                      '${formatDateTime(e.at.toLocal())}',
                                      style: t.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove from history',
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: c.inkMuted,
                                ),
                                onPressed: () => change(
                                  () => s.history.remove(e),
                                  'Entry removed',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}
