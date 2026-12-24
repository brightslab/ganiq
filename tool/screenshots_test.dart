// Renders key screens to docs/screenshots with real fonts.
// Run: flutter test tool/screenshots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omnicalc/app/navigation.dart';
import 'package:omnicalc/app/omni_app.dart';
import 'package:omnicalc/app/services.dart';
import 'package:omnicalc/data/platform/native_bridge.dart';
import 'package:omnicalc/data/storage/key_value_store.dart';
import 'package:omnicalc/features/modules.dart';
import 'package:omnicalc/features/shared/screen_frame.dart';

import '../test/flutter_test_config.dart';

void main() {
  testWidgets('screenshots', (t) async {
    await t.runAsync(loadAppFonts);
    final only = Platform.environment['SHOT'];
    Directory('docs/screenshots').createSync(recursive: true);
    Future<void> shot(
      String name,
      Size size,
      ThemeMode mode, {
      String? module,
      String? tab,
      Map<String, Object?>? inputs,
      double scroll = 0,
      String? ask,
    }) async {
      if (only != null && !name.contains(only)) return;
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      final s = AppServices(
        store: MemoryStore(),
        registry: buildRegistry(onPhone: size.width < 600),
        native: const _StillPhone(),
        clock: () => DateTime(2026, 12, 25, 1),
        fxFetcher: () async => throw Exception('offline'),
        fundFetcher: (_) async => throw Exception('offline'),
        metalFetcher: (_) async => throw Exception('offline'),
      );
      s.settings.themeMode = mode;
      final key = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: OmniApp(key: UniqueKey(), services: s),
        ),
      );
      await t.pumpAndSettle();
      if (tab != null) {
        await t.tap(find.text(tab).last);
        await t.pumpAndSettle();
      }
      if (ask != null) {
        await t.enterText(find.byType(TextField), ask);
        await t.pumpAndSettle();
      }
      if (module != null) {
        // ignore: unawaited_futures
        openModule(
          t.element(find.byType(AppShell)),
          s.registry.find(module)!,
          restored: inputs,
        );
        await t.pumpAndSettle();
      }
      if (scroll != 0) {
        await t.drag(
          module == null
              ? find.byType(Scrollable).last
              : find
                    .descendant(
                      of: find.byType(PageBody).last,
                      matching: find.byType(Scrollable),
                    )
                    .first,
          Offset(0, -scroll),
          warnIfMissed: false,
        );
        await t.pumpAndSettle();
      }
      final box =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final img = await box.toImage();
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('docs/screenshots/$name.png')
            .writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    const phone = Size(400, 860);
    const desk = Size(1280, 820);
    await shot('desktop-home-light', desk, ThemeMode.light);
    await shot(
      'desktop-loan-dark',
      desk,
      ThemeMode.dark,
      module: 'home_loan',
      inputs: {'prepay': true, 'lump': '500000'},
    );
    await shot('phone-home-dark', phone, ThemeMode.dark);
    await shot(
      'phone-voice-light',
      phone,
      ThemeMode.light,
      ask: 'five feet ten inches to centimetres',
    );
    await shot(
      'phone-gold-light',
      phone,
      ThemeMode.light,
      module: 'metals',
      inputs: {'weight': '2.783'},
    );
    for (final (name, id) in [
      ('phone-compare-fd', 'compare_deposits'),
      ('phone-compare-loans', 'compare_loans'),
      ('phone-compare-funds', 'compare_funds'),
    ]) {
      await shot(name, phone, ThemeMode.light, module: id);
    }
    await shot(
      'desktop-funds-dark',
      desk,
      ThemeMode.dark,
      module: 'compare_funds',
    );
    await shot(
      'phone-funds-graph-dark',
      phone,
      ThemeMode.dark,
      module: 'compare_funds',
      inputs: {'category': 'flexi'},
      scroll: 960,
    );
    await shot('phone-compass-dark', phone, ThemeMode.dark, module: 'compass');
    await shot(
      'phone-currency-list-light',
      phone,
      ThemeMode.light,
      module: 'currency',
      scroll: 1200,
    );
    await shot(
      'phone-compass-light',
      phone,
      ThemeMode.light,
      module: 'compass',
    );
    await shot('phone-level-dark', phone, ThemeMode.dark, module: 'level');
    await shot('phone-keypad-light', phone, ThemeMode.light, tab: 'Keypad');
    await shot(
      'phone-scientific-dark',
      phone,
      ThemeMode.dark,
      module: 'scientific',
      inputs: {'expression': '2×sin(30)+√(16'},
    );
    await shot('phone-sip-light', phone, ThemeMode.light, module: 'sip');
    await shot('phone-area-light', phone, ThemeMode.light, module: 'area');
    await shot(
      'phone-currency-dark',
      phone,
      ThemeMode.dark,
      module: 'currency',
      inputs: {'fees': true},
    );
    await shot('desktop-bmi-light', desk, ThemeMode.light, module: 'bmi');
    addTearDown(t.view.reset);
  });
}

/// Facing north-east, lying almost flat.
class _StillPhone extends NativeBridge {
  const _StillPhone();
  @override
  Stream<List<double>> motion(MotionSensor sensor) => Stream.value(
    sensor == MotionSensor.compass ? [38, 3] : [0.31, 0.52, 9.79],
  );
}
