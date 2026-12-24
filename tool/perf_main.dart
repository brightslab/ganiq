// Drives the real app and records frame times.
//   flutter build windows --profile -t tool/perf_main.dart
//   OmniCalc.exe   (writes %TEMP%\omnicalc_perf.txt, then exits)
import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omnicalc/app/navigation.dart';
import 'package:omnicalc/app/omni_app.dart';
import 'package:omnicalc/app/services.dart';
import 'package:omnicalc/data/storage/key_value_store.dart';
import 'package:omnicalc/design/widgets/controls.dart';
import 'package:omnicalc/features/modules.dart';

final frames = <FrameTiming>[];
final report = StringBuffer();

Element find(bool Function(Widget) test) {
  Element? hit;
  void walk(Element e) {
    if (hit == null && test(e.widget)) hit = e;
    if (hit == null) e.visitChildren(walk);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(walk);
  return hit!;
}

Future<void> measure(String name, Future<void> Function() action) async {
  await Future<void>.delayed(const Duration(milliseconds: 900));
  frames.clear();
  await action();
  await Future<void>.delayed(const Duration(milliseconds: 1200));
  double ms(Duration d) => d.inMicroseconds / 1000;
  List<double> sorted(Duration Function(FrameTiming) f) =>
      [for (final t in frames) ms(f(t))]..sort();
  final build = sorted((t) => t.buildDuration);
  final raster = sorted((t) => t.rasterDuration);
  String stat(List<double> v) =>
      'median ${v[v.length ~/ 2].toStringAsFixed(1)}, '
      'p95 ${v[(v.length * .95).floor()].toStringAsFixed(1)}, '
      'max ${v.last.toStringAsFixed(1)}';
  final late = frames
      .where((t) => ms(t.buildDuration) > 16.7 || ms(t.rasterDuration) > 16.7)
      .length;
  report.writeln(
    '$name: ${frames.length} frames, $late over 16.7 ms | '
    'build ms ${stat(build)} | raster ms ${stat(raster)}',
  );
}

Future<void> eachFrame(int count, void Function(int i) step) async {
  for (var i = 0; i < count; i++) {
    step(i);
    WidgetsBinding.instance.scheduleFrame();
    await SchedulerBinding.instance.endOfFrame;
  }
}

String get reportPath => '${Directory.systemTemp.path}/omnicalc_perf.txt';

Future<void> main() async {
  try {
    await run().timeout(const Duration(seconds: 45));
  } catch (e, st) {
    File(reportPath).writeAsStringSync('$report\nFAILED: $e\n$st');
  }
  exit(0);
}

Future<void> run() async {
  WidgetsFlutterBinding.ensureInitialized();
  SchedulerBinding.instance.addTimingsCallback(frames.addAll);
  final s = AppServices(store: MemoryStore(), registry: buildRegistry());
  s.settings.themeMode = ThemeMode.dark;
  runApp(OmniApp(services: s));
  await Future<void>.delayed(const Duration(seconds: 1));
  final view = PlatformDispatcher.instance.views.first;
  void hover(double x, double y) => GestureBinding.instance.handlePointerEvent(
    PointerHoverEvent(
      viewId: view.viewId,
      kind: PointerDeviceKind.mouse,
      position: Offset(x, y),
    ),
  );

  final scroll =
      (find(
            (w) => w is Scrollable && w.axis == Axis.vertical,
          ) as StatefulElement).state
          as ScrollableState;
  await measure('Dashboard scroll', () async {
    for (final to in [900.0, 0.0, 900.0, 0.0]) {
      await scroll.position.animateTo(
        to,
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeInOut,
      );
    }
  });
  await measure(
    'Card tilt',
    () =>
        eachFrame(180, (i) => hover(180 + (i * 7) % 700, 280 + (i * 3) % 120)),
  );
  final shell = find((w) => w is AppShell);
  await measure('Open and close loan screen', () async {
    for (var i = 0; i < 3; i++) {
      unawaited(openModule(shell, s.registry.find('home_loan')!));
      await Future<void>.delayed(const Duration(milliseconds: 700));
      Navigator.of(shell).pop();
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  });
  unawaited(openModule(shell, s.registry.find('home_loan')!));
  await Future<void>.delayed(const Duration(seconds: 1));
  await measure(
    'Loan slider drag, 240-month schedule',
    () => eachFrame(180, (i) {
      final slider = find((w) => w is BallSlider).widget as BallSlider;
      slider.onChanged(1000000 + i * 200000);
    }),
  );
  File(reportPath).writeAsStringSync(
    'Refresh ${view.display.refreshRate} Hz, '
    'window ${view.physicalSize.width.round()} x ${view.physicalSize.height.round()}\n$report',
  );
}
