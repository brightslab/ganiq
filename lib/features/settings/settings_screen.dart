import 'package:material_ui/material_ui.dart';

import '../../app/services.dart';
import '../../core/format/number_formatter.dart';
import '../../data/repositories/settings_repository.dart';
import '../../design/tokens.dart';
import '../../design/widgets/controls.dart';
import '../../design/widgets/slab.dart';
import '../shared/input_fields.dart';
import '../shared/screen_frame.dart';

const appVersion = '1.0.0';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    final t = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        Widget toggle(
          String title,
          String? help,
          bool value,
          void Function(SettingsRepository s, bool v) set,
        ) => SwitchSlab(
          value: value,
          paintwork: Candy.rose,
          title: Text(title, style: t.labelLarge),
          subtitle: help == null ? null : Text(help, style: t.bodySmall),
          onChanged: (v) => settings.update((s) => set(s, v)),
        );
        Widget label(String s) => Padding(
          padding: const EdgeInsets.only(bottom: Space.s),
          child: Text(s, style: t.labelLarge),
        );
        const gap = SizedBox(height: Space.l);
        return ScreenFrame(
          title: 'Settings',
          child: PageBody(
            children: [
              Slab(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    label('Theme'),
                    SegmentedSlabs<ThemeMode>(
                      options: const {
                        ThemeMode.system: 'Match device',
                        ThemeMode.light: 'Vibrant light',
                        ThemeMode.dark: 'Neon dark',
                      },
                      value: settings.themeMode,
                      paintwork: Candy.rose,
                      onChanged: (v) => settings.update((s) => s.themeMode = v),
                    ),
                    const SizedBox(height: Space.m),
                    toggle(
                      'Reduce motion',
                      'Turns off tilt and page animations.',
                      settings.reduceMotion,
                      (s, v) => s.reduceMotion = v,
                    ),
                    toggle(
                      'Vibrate on key press',
                      'On phones that support it.',
                      settings.haptics,
                      (s, v) => s.haptics = v,
                    ),
                  ],
                ),
              ),
              gap,
              Slab(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    label('Currency symbol'),
                    WellDropdown<String>(
                      label: 'Currency symbol',
                      value: settings.currencyCode,
                      options: {
                        for (final e in currencySymbols.entries)
                          e.key: e.key == e.value
                              ? e.key
                              : '${e.key}  ${e.value}',
                      },
                      onChanged: (v) =>
                          settings.update((s) => s.currencyCode = v),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Changes the symbol only. Amounts are not converted.',
                        style: t.bodySmall,
                      ),
                    ),
                    gap,
                    label('Digit grouping'),
                    SegmentedSlabs<DigitGrouping>(
                      options: const {
                        DigitGrouping.indian: '12,34,567',
                        DigitGrouping.international: '1,234,567',
                      },
                      value: settings.grouping,
                      paintwork: Candy.rose,
                      onChanged: (v) => settings.update((s) => s.grouping = v),
                    ),
                  ],
                ),
              ),
              gap,
              Slab(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    toggle(
                      'Keep history',
                      'Saved on this device only. Turning this off keeps what '
                          'is already saved.',
                      settings.keepHistory,
                      (s, v) => s.keepHistory = v,
                    ),
                    toggle(
                      'Update exchange rates automatically',
                      'When you open Currency and rates are over a day old. '
                          'Nothing about you is sent.',
                      settings.autoRefreshRates,
                      (s, v) => s.autoRefreshRates = v,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s,
                  Space.l,
                  Space.s,
                  90,
                ),
                child: Text(
                  'OmniCalc $appVersion. Results are estimates for information, '
                  'not financial, tax or medical advice.',
                  style: t.bodySmall,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
