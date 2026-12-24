/// The few platform services OmniCalc needs, without third-party plugins.
library;

import 'dart:io';

import 'package:flutter/services.dart';

/// Why listening gave no text.
enum SpeechProblem {
  cancelled,
  notHeard,
  noPermission,
  noMicrophone,
  unavailable,
}

/// What was heard, best guess first, or why nothing was.
class SpeechOutcome {
  const SpeechOutcome.heard(this.guesses) : problem = null;
  const SpeechOutcome.failed(SpeechProblem this.problem) : guesses = const [];
  final List<String> guesses;
  final SpeechProblem? problem;
}

/// The phone sensors behind the compass and the level.
enum MotionSensor { compass, level }

class NativeBridge {
  const NativeBridge();
  static const _sensors = EventChannel('omnicalc/sensors');
  static const _channel = MethodChannel('omnicalc/native');

  /// App-private storage: `files/` on Android, %APPDATA%\OmniCalc on Windows.
  Future<Directory> dataDirectory() async {
    if (Platform.isAndroid) {
      final path = await _channel.invokeMethod<String>('filesDir');
      return Directory('$path/omnicalc');
    }
    final base =
        Platform.environment['APPDATA'] ??
        Platform.environment['HOME'] ??
        Directory.systemTemp.path;
    return Directory('$base${Platform.pathSeparator}OmniCalc');
  }

  bool get hasShareSheet => Platform.isAndroid;

  /// Opens the Android share sheet. Returns false where there is none, so the
  /// caller can copy to the clipboard instead.
  Future<bool> share(String text) async {
    if (!hasShareSheet) return false;
    try {
      return await _channel.invokeMethod<bool>('share', {'text': text}) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Readings while someone listens. Compass: degrees from magnetic north, then
  /// accuracy from 0 to 3. Level: gravity along the screen's right, top and
  /// front. Ends with a [PlatformException] on a phone without the sensor.
  Stream<List<double>> motion(MotionSensor sensor) => _sensors
      .receiveBroadcastStream(sensor.name)
      .map((v) => (v as List).cast<double>());

  bool get hasSpeech => Platform.isAndroid || Platform.isWindows;

  /// Listens for one sentence and reads it offline with Whisper, using [hint]
  /// for likely words. Without Whisper, Android shows the phone's own speech
  /// prompt, and Windows its own recogniser, limited to [grammar].
  /// [onRecorded] runs when recording has ended and reading takes a moment.
  Future<SpeechOutcome> listen({
    required String prompt,
    required String hint,
    required String Function() grammar,
    void Function()? onRecorded,
  }) async {
    try {
      final args = <String, String>{'prompt': prompt, 'hint': hint};
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'speechRecorded') onRecorded?.call();
      });
      if (Platform.isWindows) {
        final dir = await (await dataDirectory()).create(recursive: true);
        final file = File('${dir.path}\\speech.grxml');
        await file.writeAsString(grammar());
        args['grammar'] = file.path;
      }
      final heard = await _channel.invokeListMethod<String>('listen', args);
      return heard == null || heard.isEmpty
          ? const SpeechOutcome.failed(SpeechProblem.notHeard)
          : SpeechOutcome.heard(heard);
    } on PlatformException catch (e) {
      return SpeechOutcome.failed(switch (e.code) {
        'cancelled' => SpeechProblem.cancelled,
        'not_heard' => SpeechProblem.notHeard,
        'no_permission' => SpeechProblem.noPermission,
        'no_microphone' => SpeechProblem.noMicrophone,
        _ => SpeechProblem.unavailable,
      });
    } on MissingPluginException {
      return const SpeechOutcome.failed(SpeechProblem.unavailable);
    } on FileSystemException {
      return const SpeechOutcome.failed(SpeechProblem.unavailable);
    }
  }

  /// Ends [listen] early. With Whisper, words already said are still read.
  Future<void> stopListening() async {
    try {
      await _channel.invokeMethod<void>('stopListening');
    } on PlatformException {
      // Nothing was listening.
    } on MissingPluginException {
      // No speech on this platform.
    }
  }
}
