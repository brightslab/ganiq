import 'package:material_ui/material_ui.dart';

import '../../core/format/number_formatter.dart';
import '../../design/tokens.dart';
import '../../design/widgets/slab.dart';

/// Says how fresh downloaded rates are, with a button to update them.
class RateBadge extends StatelessWidget {
  const RateBadge({
    super.key,
    required this.asOf,
    required this.bundled,
    required this.stale,
    required this.refreshing,
    required this.onRefresh,
    this.error,
    this.note,
    this.dateOnly = false,
    this.staleText = 'More than a day old',
  });
  final DateTime asOf;
  final bool bundled;
  final bool stale;
  final bool refreshing;

  /// Null when there is nothing newer to fetch.
  final VoidCallback? onRefresh;
  final String? error;
  final String? note;
  final bool dateOnly;
  final String staleText;

  @override
  Widget build(BuildContext context) {
    final c = OmniColors.of(context);
    final t = Theme.of(context).textTheme;
    final when = dateOnly ? formatDate(asOf) : formatDateTime(asOf.toLocal());
    return Well(
      child: Row(
        children: [
          Icon(
            error != null
                ? Icons.cloud_off_rounded
                : stale
                ? Icons.history_rounded
                : Icons.cloud_done_rounded,
            size: 22,
            color: error != null ? c.danger : c.inkMuted,
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bundled ? 'Built-in rates from $when' : 'Rates from $when',
                  style: t.labelLarge,
                ),
                if (note != null) Text(note!, style: t.bodySmall),
                if (error != null)
                  Text(error!, style: t.bodySmall!.copyWith(color: c.danger))
                else if (stale)
                  Text(staleText, style: t.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: Space.s),
          refreshing
              ? const Padding(
                  padding: EdgeInsets.all(Space.m),
                  child: SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 3),
                  ),
                )
              : onRefresh == null
              ? const SizedBox.shrink()
              : SlabIconButton(
                  icon: Icons.refresh_rounded,
                  label: 'Update rates',
                  onPressed: onRefresh,
                ),
        ],
      ),
    );
  }
}
