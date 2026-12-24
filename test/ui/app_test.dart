import 'dart:async';

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omnicalc/app/navigation.dart';
import 'package:omnicalc/app/omni_app.dart';
import 'package:omnicalc/app/services.dart';
import 'package:omnicalc/core/format/number_formatter.dart';
import 'package:omnicalc/core/registry/calculator_module.dart';
import 'package:omnicalc/data/platform/native_bridge.dart';
import 'package:omnicalc/data/repositories/metal_repository.dart';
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
  NativeBridge native = const FakeSpeech(SpeechOutcome.heard([])),
  MetalFetcher? metals,
}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  final s = AppServices(
    store: MemoryStore(),
    registry: buildRegistry(onPhone: true),
    clock: () => DateTime(2026, 12, 24, 10),
    fxFetcher: () async => throw Exception('offline'),
    fundFetcher: (_) async => throw Exception('offline'),
    metalFetcher: metals ?? (_) async => throw Exception('offline'),
    native: native,
  );
  s.settings
    ..themeMode = mode
    ..reduceMotion = true;
  await t.pumpWidget(OmniApp(services: s));
  await t.pumpAndSettle();
  return s;
}

class FakeSpeech extends NativeBridge {
  const FakeSpeech(
    this.outcome, {
    this.readings = const {},
    this.motionNeedsTap = false,
  });
  @override
  final bool motionNeedsTap;
  @override
  Future<bool> allowMotion() async => true;
  final SpeechOutcome outcome;
  final Map<MotionSensor, Stream<List<double>>> readings;
  @override
  Stream<List<double>> motion(MotionSensor sensor) =>
      readings[sensor] ?? Stream.error(PlatformException(code: 'unavailable'));
  @override
  bool get hasSpeech => true;
  @override
  Future<SpeechOutcome> listen({
    required String prompt,
    required String hint,
    required String Function() grammar,
    void Function()? onRecorded,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    onRecorded?.call();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return outcome;
  }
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

  Future<void> speak(WidgetTester t) async {
    await t.tap(find.byIcon(Icons.mic_rounded));
    await t.pump();
    expect(find.textContaining('Listening…'), findsOneWidget);
    expect(find.byIcon(Icons.stop_rounded), findsOneWidget);
    await t.pump(const Duration(milliseconds: 110));
    expect(find.text('Working out what you said…'), findsOneWidget);
    await t.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Working out what you said…'), findsNothing);
  }

  testWidgets('a spoken conversion shows its answer and opens the converter', (
    t,
  ) async {
    await pump(
      t,
      const Size(420, 900),
      native: const FakeSpeech(
        SpeechOutcome.heard(['five kilometres two miles', '5 km to miles']),
      ),
    );
    await speak(t);
    expect(find.text('3.106855961 mi'), findsOneWidget);
    expect(find.textContaining('Nothing matches'), findsNothing);
    await t.tap(find.text('3.106855961 mi'));
    await t.pumpAndSettle();
    expect(find.text('Length & Distance'), findsWidgets);
    expect(find.text('5 km is'), findsOneWidget);
  });

  testWidgets('spoken money shows the rate date and opens Currency', (t) async {
    await pump(
      t,
      const Size(320, 568),
      text: 1.6,
      native: const FakeSpeech(SpeechOutcome.heard([r'$100 to rupees'])),
    );
    await speak(t);
    expect(find.text('INR 9,291.34'), findsOneWidget);
    expect(find.textContaining('24 Dec 2026'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tap(find.text('INR 9,291.34'));
    await t.pumpAndSettle();
    expect(find.text('USD 100.00 is about'), findsOneWidget);
  });

  for (final (problem, note) in [
    (SpeechProblem.notHeard, 'Didn’t catch a conversion'),
    (SpeechProblem.noPermission, 'isn’t allowed to use the microphone'),
    (SpeechProblem.noMicrophone, 'Another app may be using it'),
    (SpeechProblem.unavailable, 'Speech isn’t available'),
    (SpeechProblem.cancelled, null),
  ]) {
    testWidgets('speech problem is explained: ${problem.name}', (t) async {
      await pump(
        t,
        const Size(320, 568),
        text: 1.6,
        native: FakeSpeech(SpeechOutcome.failed(problem)),
      );
      await speak(t);
      expect(t.takeException(), isNull);
      if (note != null) {
        expect(find.textContaining(note), findsOneWidget);
        await t.enterText(find.byType(TextField), 'loan');
        await t.pumpAndSettle();
        expect(find.textContaining(note), findsNothing);
      }
    });
  }

  testWidgets('a weight shows today’s gold value and follows new prices', (
    t,
  ) async {
    var online = false;
    final s = await pump(
      t,
      const Size(420, 900),
      metals: (symbol) async => online
          ? '{"symbol":"$symbol","currency":"USD",'
                '"price":${symbol == 'XAU' ? 4000 : 45},'
                '"updatedAt":"2026-12-26T05:00:00Z"}'
          : throw Exception('offline'),
    );
    await t.enterText(find.byType(TextField), '2.783 grams');
    await t.pumpAndSettle();
    expect(find.text('2.783 g of 24K gold is about'), findsOneWidget);
    expect(find.text('₹34,771.44'), findsOneWidget);
    expect(find.text('Gram to Pound'), findsOneWidget);
    await t.tap(find.text('₹34,771.44'));
    await t.pumpAndSettle();
    expect(find.text('24K gold value'), findsOneWidget);
    expect(find.text('₹34,771.44'), findsOneWidget);
    online = true;
    await s.metals.refresh();
    await t.pumpAndSettle();
    expect(find.text('₹38,241.98'), findsOneWidget);
    expect(find.text('for 2.783 g'), findsOneWidget);
  });

  testWidgets('fund comparison opens offline and follows the choices', (
    t,
  ) async {
    final s = await pump(t, const Size(420, 900));
    await t.enterText(find.byType(TextField), 'mutual funds');
    await t.pumpAndSettle();
    await t.tap(find.text('Compare Funds'));
    await t.pumpAndSettle();
    expect(s.funds.isBundled, isTrue);
    await t.tap(find.text('Large cap'));
    await t.pumpAndSettle();
    await t.tap(find.text('Flexi cap').last);
    await t.pumpAndSettle();
    expect(find.text('₹4,55,171.03'), findsWidgets);
    expect(find.text('Bank of India Flexi Cap Fund'), findsWidgets);
  });

  testWidgets('the compass turns, and says when it is unsure', (t) async {
    final readings = StreamController<List<double>>();
    addTearDown(readings.close);
    final s = await pump(
      t,
      const Size(360, 720),
      native: FakeSpeech(
        const SpeechOutcome.heard([]),
        readings: {MotionSensor.compass: readings.stream},
      ),
    );
    openModule(t.element(find.byType(AppShell)), s.registry.find('compass')!);
    await t.pumpAndSettle();
    expect(find.text('Waiting for the sensor…'), findsOneWidget);
    readings.add([359.7, 3]);
    await t.pumpAndSettle();
    expect(find.text('0° N'), findsOneWidget);
    expect(find.textContaining('figure of eight'), findsNothing);
    for (var i = 0; i < 40; i++) {
      readings.add([92, 1]);
    }
    await t.pumpAndSettle();
    expect(find.text('92° E'), findsOneWidget);
    expect(find.textContaining('figure of eight'), findsOneWidget);
  });

  testWidgets('the level reads flat and on edge, and can be zeroed', (t) async {
    final readings = StreamController<List<double>>();
    addTearDown(readings.close);
    final s = await pump(
      t,
      const Size(360, 720),
      native: FakeSpeech(
        const SpeechOutcome.heard([]),
        readings: {MotionSensor.level: readings.stream},
      ),
    );
    openModule(t.element(find.byType(AppShell)), s.registry.find('level')!);
    await t.pumpAndSettle();
    // sin 1.5° × 9.81: the right side is 1.5° higher.
    readings.add([0.25679, 0, 9.80664]);
    await t.pumpAndSettle();
    expect(find.text('1.5°'), findsOneWidget);
    expect(find.text('Rises 26 mm over a metre'), findsOneWidget);
    await t.ensureVisible(find.text('Set this as zero'));
    await t.tap(find.text('Set this as zero'));
    readings.add([0.25679, 0, 9.80664]);
    await t.pumpAndSettle();
    expect(find.text('0.0°'), findsOneWidget);
    expect(find.text('Level'), findsWidgets);
    // Standing upright: the correction for lying flat no longer applies.
    for (var i = 0; i < 60; i++) {
      readings.add([0, 9.81, 0]);
    }
    await t.pumpAndSettle();
    expect(find.text('0.0°'), findsOneWidget);
    expect(find.text('Set this as zero'), findsNothing);
  });

  testWidgets('an iPhone browser asks before using the sensors', (t) async {
    final s = await pump(
      t,
      const Size(360, 720),
      native: FakeSpeech(
        const SpeechOutcome.heard([]),
        motionNeedsTap: true,
        readings: {
          MotionSensor.compass: Stream.value([180, 3]),
        },
      ),
    );
    openModule(t.element(find.byType(AppShell)), s.registry.find('compass')!);
    await t.pumpAndSettle();
    expect(find.text('180° S'), findsNothing);
    await t.tap(find.text('Turn on sensors'));
    await t.pumpAndSettle();
    expect(find.text('180° S'), findsOneWidget);
  });

  testWidgets('a phone without the sensors says so', (t) async {
    final s = await pump(t, const Size(360, 720));
    final home = t.element(find.byType(AppShell));
    for (final (id, text) in [
      ('compass', 'This phone has no compass sensor.'),
      ('level', 'This phone has no tilt sensor.'),
    ]) {
      openModule(home, s.registry.find(id)!);
      await t.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('Currency lists what one of each costs in rupees', (t) async {
    final s = await pump(t, const Size(420, 900));
    openModule(t.element(find.byType(AppShell)), s.registry.find('currency')!);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('1 UAE dirham'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('What 1 of each costs in INR'), findsOneWidget);
    await t.ensureVisible(find.text('1 UAE dirham'));
    await t.pumpAndSettle();
    await t.tap(find.text('1 UAE dirham'));
    await t.pumpAndSettle();
    expect(
      find.textContaining('1 AED = 25.2', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('impossible conversions explain themselves', (t) async {
    await pump(t, const Size(420, 900));
    await t.enterText(find.byType(TextField), '-500 celsius to fahrenheit');
    await t.pumpAndSettle();
    expect(find.text('Below absolute zero'), findsOneWidget);
    await t.enterText(find.byType(TextField), '-5 km to miles');
    await t.pumpAndSettle();
    expect(find.text('Must be 0 or more'), findsOneWidget);
    await t.enterText(find.byType(TextField), '0 km/h to min/km');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('microphone help names Windows settings on a PC', (t) async {
    await pump(
      t,
      const Size(1280, 800),
      native: const FakeSpeech(
        SpeechOutcome.failed(SpeechProblem.noPermission),
      ),
    );
    await t.tap(find.byIcon(Icons.mic_rounded));
    await t.pumpAndSettle();
    expect(find.textContaining('Windows is blocking'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('dashboard search answers sums and reports no match', (t) async {
    await pump(t, const Size(420, 900));
    await t.enterText(find.byType(TextField), '1200*18%');
    await t.pumpAndSettle();
    expect(find.text('= 216'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'zebra');
    await t.pumpAndSettle();
    expect(find.textContaining('Nothing matches'), findsOneWidget);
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
