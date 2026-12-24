// Checks the real Windows recogniser: once left silent, once stopped early.
// Run: flutter run -d windows --release -t tool/speech_main.dart --dart-define=OUT=<file>
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:omnicalc/core/converters/catalog.dart';
import 'package:omnicalc/core/converters/speech_grammar.dart';
import 'package:omnicalc/core/converters/spoken_words.dart';
import 'package:omnicalc/data/platform/native_bridge.dart';
import 'package:omnicalc/data/repositories/fx_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox());
  const native = NativeBridge();
  final out = StringBuffer();
  Future<void> listen(String label, {Duration? stopAfter}) async {
    final w = Stopwatch()..start();
    if (stopAfter != null) Future.delayed(stopAfter, native.stopListening);
    final r = await native.listen(
      prompt: '',
      hint: speechHint,
      grammar: () =>
          buildSpeechGrammar(buildUnitRegistry(), bundledRates.rates.keys),
    );
    out.writeln(
      '$label: ${r.problem?.name ?? 'heard a sentence'} '
      'after ${w.elapsedMilliseconds} ms',
    );
  }

  await listen('silence');
  await listen('stopped at 2 s', stopAfter: const Duration(seconds: 2));
  File(const String.fromEnvironment('OUT')).writeAsStringSync('$out');
  exit(0);
}
