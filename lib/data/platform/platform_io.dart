/// Android and Windows, through the runners' own code.
library;

import 'dart:io';

import 'package:flutter/services.dart';

import '../storage/file_store.dart';
import '../storage/key_value_store.dart';
import 'platform_types.dart';

const _channel = MethodChannel('omnicalc/native');
const _sensors = EventChannel('omnicalc/sensors');

Future<KeyValueStore> openStore() async => FileStore(await _dataDirectory());

Future<Directory> _dataDirectory() async {
  if (Platform.isAndroid) {
    final path = await _channel.invokeMethod<String>('filesDir');
    return Directory('$path/omnicalc');
  }
  final base =
      Platform.environment['APPDATA'] ??
      Platform.environment['HOME'] ??
      Directory.systemTemp.path;
  final here = Directory('$base${Platform.pathSeparator}Ganiq');
  // The app was called OmniCalc before version 1.2.
  await adoptOldFolder(
    Directory('$base${Platform.pathSeparator}OmniCalc'),
    here,
  );
  return here;
}

Future<ByteData> siteFile(String path) => throw UnsupportedError('Web only');

bool get hasShareSheet => Platform.isAndroid;

Future<bool> share(String text) async {
  if (!hasShareSheet) return false;
  try {
    return await _channel.invokeMethod<bool>('share', {'text': text}) ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

bool get motionNeedsTap => false;
Future<bool> allowMotion() async => true;

Stream<List<double>> motion(MotionSensor sensor) => _sensors
    .receiveBroadcastStream(sensor.name)
    .map((v) => (v as List).cast<double>());

bool get hasSpeech => Platform.isAndroid || Platform.isWindows;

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
      final dir = await (await _dataDirectory()).create(recursive: true);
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

Future<void> stopListening() async {
  try {
    await _channel.invokeMethod<void>('stopListening');
  } on PlatformException {
    // Nothing was listening.
  } on MissingPluginException {
    // No speech on this platform.
  }
}
