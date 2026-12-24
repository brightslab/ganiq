import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/registry/calculator_module.dart';
import '../design/tokens.dart';
import '../design/widgets/slab.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/history/history_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/standard/standard_screen.dart';
import 'services.dart';

class OmniApp extends StatelessWidget {
  const OmniApp({super.key, required this.services});
  final AppServices services;

  static final _light = omniTheme(Brightness.light);
  static final _dark = omniTheme(Brightness.dark);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: services.settings,
    builder: (context, _) => AppScope(
      services: services,
      formatter: services.settings.formatter,
      child: OmniFeel(
        haptics: services.settings.haptics,
        reduceMotion: services.settings.reduceMotion,
        child: MaterialApp(
          title: 'OmniCalc',
          debugShowCheckedModeBanner: false,
          theme: _light,
          darkTheme: _dark,
          themeMode: services.settings.themeMode,
          home: const AppShell(),
        ),
      ),
    ),
  );
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;
  late final AppLifecycleListener _lifecycle;
  final Set<int> _visited = {0};

  static const _tabs = [
    (Icons.widgets_rounded, 'Home', Candy.tangerine),
    (Icons.calculate_rounded, 'Keypad', Candy.aqua),
    (Icons.history_rounded, 'History', Candy.sun),
    (Icons.tune_rounded, 'Settings', Candy.rose),
  ];

  @override
  void initState() {
    super.initState();
    void update() {
      if (mounted) unawaited(AppScope.of(context).updateRates());
    }

    _lifecycle = AppLifecycleListener(onResume: update);
    WidgetsBinding.instance.addPostFrameCallback((_) => update());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final registry = AppScope.of(context).registry;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= Breakpoints.wide;
    // Four slabs plus their gaps must also fit a 320 px phone.
    final label = wide ? 62.0 : ((width - 32) / 4 - 20).clamp(44.0, 62.0);
    final keyboardUp = MediaQuery.viewInsetsOf(context).bottom > 0;
    // Built on first visit, then kept, so a half-typed sum survives a detour.
    final pages = IndexedStack(
      index: _tab,
      children: [
        for (var i = 0; i < _tabs.length; i++)
          !_visited.contains(i)
              ? const SizedBox.shrink()
              : ExcludeFocus(
                  excluding: i != _tab,
                  child: switch (i) {
                    0 => const DashboardScreen(),
                    1 => Padding(
                      padding: EdgeInsets.only(bottom: wide ? 0 : 92),
                      child: StandardScreen(
                        launch: ModuleLaunch(registry.find('standard')!),
                      ),
                    ),
                    2 => const HistoryScreen(),
                    _ => const SettingsScreen(),
                  },
                ),
      ],
    );
    final buttons = [
      for (final (i, (icon, name, paint)) in _tabs.indexed)
        Padding(
          padding: const EdgeInsets.all(Space.xs),
          child: TactileButton(
            selected: i == _tab,
            paintwork: i == _tab ? paint : null,
            depth: Depth.chip,
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
            onPressed: () => setState(() {
              _tab = i;
              _visited.add(i);
            }),
            child: SizedBox(
              width: label,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 24),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    textScaler: MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.2),
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ),
    ];

    return Scaffold(
      body: Ground(
        child: wide
            ? Row(
                children: [
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(Space.m),
                      child: Column(children: buttons),
                    ),
                  ),
                  Expanded(child: pages),
                ],
              )
            : Stack(
                children: [
                  Positioned.fill(child: pages),
                  if (!keyboardUp)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: Space.s + MediaQuery.paddingOf(context).bottom,
                      child: Center(
                        child: Glass(
                          padding: const EdgeInsets.all(5),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: buttons,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
