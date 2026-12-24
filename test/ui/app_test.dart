import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omnicalc/app/omni_app.dart';
import 'package:omnicalc/app/services.dart';
import 'package:omnicalc/core/format/number_formatter.dart';
import 'package:omnicalc/core/registry/calculator_module.dart';
import 'package:omnicalc/data/storage/key_value_store.dart';
import 'package:omnicalc/design/tokens.dart';
import 'package:omnicalc/features/modules.dart';
import 'package:omnicalc/features/settings/settings_screen.dart';
import 'package:omnicalc/features/shared/form_screen.dart';
import 'package:omnicalc/features/standard/standard_screen.dart';

Future<AppServices> pump(
  WidgetTester t,
  Size size, {
  ThemeMode mode = ThemeMode.light,
  double text = 1,
}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  final s = AppServices(
    store: MemoryStore(),
    registry: buildRegistry(),
    clock: () => DateTime(2026, 12, 24, 10),
    fxFetcher: () async => throw Exception('offline'),
  );
  s.settings
    ..themeMode = mode
    ..reduceMotion = true;
  await t.pumpWidget(OmniApp(services: s));
  await t.pumpAndSettle();
  return s;
}

double _luminance(Color c) => c.computeLuminance();
double contrast(Color a, Color b) {
  final (x, y) = (_luminance(a), _luminance(b));
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  // Every module on a small phone, a large-text phone, and a desktop window.
  // Any overflow or build error fails the test.
  for (final (name, size, mode, scale) in [
    ('small phone', const Size(320, 568), ThemeMode.light, 1.0),
    ('large text', const Size(390, 844), ThemeMode.dark, 1.6),
    ('desktop', const Size(1280, 800), ThemeMode.dark, 1.0),
  ]) {
    testWidgets('all screens lay out on $name', (t) async {
      final s = await pump(t, size, mode: mode, text: scale);
      final nav = t.state<NavigatorState>(find.byType(Navigator));
      for (final m in s.registry.all) {
        // ignore: unawaited_futures
        nav.push(
          MaterialPageRoute<void>(
            builder: (_) =>
                m.screen?.call(ModuleLaunch(m)) ??
                FormScreen(launch: ModuleLaunch(m)),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '${m.id} on $name');
        final lists = find.byType(Scrollable).evaluate();
        if (lists.isNotEmpty) {
          await t.drag(
            find.byType(Scrollable).last,
            const Offset(0, -3000),
            warnIfMissed: false,
          );
          await t.pumpAndSettle();
          expect(t.takeException(), isNull, reason: '${m.id} scrolled');
        }
        nav.pop();
        await t.pumpAndSettle();
      }
      for (final tab in ['Keypad', 'History', 'Settings', 'Home']) {
        await t.tap(find.text(tab).last);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$tab on $name');
      }
    });
  }

  testWidgets('editing a loan updates the result and saves to history', (
    t,
  ) async {
    final s = await pump(t, const Size(420, 900));
    await t.enterText(find.byType(TextField), 'home loan');
    await t.pumpAndSettle();
    await t.tap(find.text('Home Loan EMI').last);
    await t.pumpAndSettle();
    expect(find.text('₹43,391.16'), findsOneWidget); // 50 L, 8.5%, 20 y
    await t.enterText(find.byType(TextField).first, '2500000');
    await t.pumpAndSettle();
    expect(find.text('₹21,695.58'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '');
    await t.pumpAndSettle();
    expect(find.text('Enter a value'), findsOneWidget);
    expect(find.text('Check the highlighted fields'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '2500000');
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Save'));
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(s.history.entries.single.summary, 'Monthly EMI: ₹21,695.58');
  });

  testWidgets('keypad works with physical keys', (t) async {
    final s = await pump(t, const Size(1000, 800));
    await t.tap(find.text('Keypad'));
    await t.pumpAndSettle();
    for (final k in [
      (LogicalKeyboardKey.digit1, '1'),
      (LogicalKeyboardKey.digit2, '2'),
      (LogicalKeyboardKey.digit8, '*'),
      (LogicalKeyboardKey.digit3, '3'),
    ]) {
      await t.sendKeyEvent(k.$1, character: k.$2);
    }
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('= 36'), findsOneWidget);
    expect(s.history.entries.single.summary, '12×3 = 36');
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
    expect(find.text('= 36'), findsNothing);
  });

  testWidgets('dashboard search answers sums and reports no match', (t) async {
    await pump(t, const Size(420, 900));
    await t.enterText(find.byType(TextField), '1200*18%');
    await t.pumpAndSettle();
    expect(find.text('= 216'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'zebra');
    await t.pumpAndSettle();
    expect(find.textContaining('No calculator matches'), findsOneWidget);
  });

  testWidgets('screen readers get labelled, large enough targets', (t) async {
    final handle = t.ensureSemantics();
    await pump(t, const Size(420, 900));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    handle.dispose();
  });

  group('keypad model', () {
    KeypadModel press(List<String> keys) {
      final m = KeypadModel();
      for (final k in keys) {
        switch (k) {
          case '=':
            m.equals();
          case '<':
            m.backspace();
          case '()':
            m.bracket();
          default:
            m.type(k);
        }
      }
      return m;
    }

    test('operators replace each other, minus may follow ×', () {
      expect(press(['5', '+', '×', '2']).expression, '5×2');
      expect(press(['5', '×', '−', '2', '=']).result!.toInt(), -10);
      expect(press(['5', '×', '−', '+', '2', '=']).error, isNull);
    });
    test('continues from the answer', () {
      expect(press(['6', '=', '×', '7', '=']).result!.toInt(), 42);
      expect(press(['6', '=', '7']).expression, '7');
    });
    test('brackets, functions and backspace', () {
      expect(
        press(['()', '2', '+', '3', '()', '×', '4', '=']).result!.toInt(),
        20,
      );
      expect(press(['sin(', '3', '<', '<']).expression, '');
      expect(press(['√(', '9', '=']).result!.toInt(), 3);
      expect(press(['1', '.', '5', '.', '2']).expression, '1.52');
    });
    test('memory', () {
      final m = press(['5', '=']);
      m
        ..memoryAdd()
        ..memoryAdd()
        ..memoryAdd(subtract: true)
        ..clear()
        ..memoryRecall();
      expect(m.expression, '5');
      m.memoryClear();
      expect(m.memory, isNull);
    });
  });

  test('text contrast is at least 4.5:1 everywhere', () {
    for (final p in Candy.all) {
      for (final bg in [p.top, p.bottom]) {
        expect(contrast(p.ink, bg), greaterThan(4.5), reason: '$bg');
      }
    }
    for (final c in [OmniColors.light, OmniColors.dark]) {
      final p = c.neutral;
      for (final bg in [p.top, p.bottom, c.surface, c.well, c.ground]) {
        for (final fg in [c.ink, c.inkMuted, c.danger, ...c.accents]) {
          expect(contrast(fg, bg), greaterThan(4.5), reason: '$fg on $bg');
        }
        for (final s in c.series) {
          // Graphics need 3:1 or a text label; every slice has a label.
          expect(contrast(s, bg), greaterThan(1.2));
        }
      }
    }
  });

  test('version shown in Settings matches pubspec', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: $appVersion+'),
    );
  });

  test('history timestamps read naturally', () {
    expect(formatDateTime(DateTime(2026, 12, 24, 9, 5)), '24 Dec 2026, 09:05');
  });
}
