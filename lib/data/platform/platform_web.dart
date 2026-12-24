/// Browsers, mainly Safari on iPhone. The browser objects used here are in
/// web/bridge.js, which hides the differences between Safari and Chrome.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import '../storage/key_value_store.dart';
import 'platform_types.dart';

@JS('omni')
external _Omni get _omni;

extension type _Omni._(JSObject _) implements JSObject {
  external JSString? read(String key);
  external void write(String key, String value);
  external void remove(String key);

  external JSPromise<JSArrayBuffer> file(String path);

  external bool get canShare;
  external JSPromise<JSBoolean> share(String text);

  external bool get canListen;
  external JSPromise<JSArray<JSString>> listen(JSFunction onRecorded);
  external void stopListening();

  external bool get motionNeedsTap;
  external JSPromise<JSBoolean> allowMotion();
  external void startMotion(
    String sensor,
    JSFunction onReading,
    JSFunction onMissing,
  );
  external void stopMotion();
}

/// The site's own storage. Private windows may refuse or forget it.
class BrowserStore implements KeyValueStore {
  static String _name(String key) => 'omnicalc.$key';

  @override
  Future<Object?> read(String key) async {
    final text = _omni.read(_name(key))?.toDart;
    if (text == null) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> write(String key, Object json) async =>
      _omni.write(_name(key), jsonEncode(json));

  @override
  Future<void> delete(String key) async => _omni.remove(_name(key));
}

Future<KeyValueStore> openStore() async => BrowserStore();

/// A file published beside the app.
Future<ByteData> siteFile(String path) async =>
    (await _omni.file(path).toDart).toDart.asByteData();

bool get hasShareSheet => _omni.canShare;
Future<bool> share(String text) async =>
    (await _omni.share(text).toDart).toDart;

bool get motionNeedsTap => _omni.motionNeedsTap;
Future<bool> allowMotion() async => (await _omni.allowMotion().toDart).toDart;

Stream<List<double>> motion(MotionSensor sensor) {
  late final StreamController<List<double>> out;
  out = StreamController(
    onListen: () => _omni.startMotion(
      sensor.name,
      ((JSArray<JSNumber> r) {
        if (!out.isClosed) {
          out.add([for (final n in r.toDart) n.toDartDouble]);
        }
      }).toJS,
      (() {
        if (!out.isClosed) out.addError(StateError('No such sensor'));
      }).toJS,
    ),
    onCancel: () => _omni.stopMotion(),
  );
  return out.stream;
}

bool get hasSpeech => _omni.canListen;

Future<SpeechOutcome> listen({
  required String prompt,
  required String hint,
  required String Function() grammar,
  void Function()? onRecorded,
}) async {
  // The first item is an error code, or empty when words follow.
  final reply = [
    for (final s
        in (await _omni.listen((() => onRecorded?.call()).toJS).toDart).toDart)
      s.toDart,
  ];
  return switch (reply.first) {
    '' => SpeechOutcome.heard(reply.sublist(1)),
    'cancelled' => const SpeechOutcome.failed(SpeechProblem.cancelled),
    'not_heard' => const SpeechOutcome.failed(SpeechProblem.notHeard),
    'no_permission' => const SpeechOutcome.failed(SpeechProblem.noPermission),
    'no_microphone' => const SpeechOutcome.failed(SpeechProblem.noMicrophone),
    _ => const SpeechOutcome.failed(SpeechProblem.unavailable),
  };
}

Future<void> stopListening() async => _omni.stopListening();
