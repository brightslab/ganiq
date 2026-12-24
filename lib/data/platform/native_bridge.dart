/// The few platform services OmniCalc needs, without third-party plugins.
library;

import 'dart:typed_data';

import '../storage/key_value_store.dart';
import 'platform_io.dart'
    if (dart.library.js_interop) 'platform_web.dart'
    as platform;
import 'platform_types.dart';

export 'platform_types.dart';

class NativeBridge {
  const NativeBridge();

  /// App-private storage: `files/` on Android, %APPDATA%\OmniCalc on Windows,
  /// the site's own storage in a browser.
  Future<KeyValueStore> openStore() => platform.openStore();

  /// A file published beside the web app.
  Future<ByteData> siteFile(String path) => platform.siteFile(path);

  bool get hasShareSheet => platform.hasShareSheet;

  /// Opens the share sheet. Returns false where there is none, so the caller can
  /// copy to the clipboard instead.
  Future<bool> share(String text) => platform.share(text);

  /// True where the sensors stay off until the person taps a button, as on
  /// iPhones.
  bool get motionNeedsTap => platform.motionNeedsTap;

  /// Call straight from a tap. False when the person refuses.
  Future<bool> allowMotion() => platform.allowMotion();

  /// Readings while someone listens. Compass: degrees from magnetic north, then
  /// accuracy from 0 to 3. Level: gravity along the screen's right, top and
  /// front. Ends with an error on a phone without the sensor.
  Stream<List<double>> motion(MotionSensor sensor) => platform.motion(sensor);

  bool get hasSpeech => platform.hasSpeech;

  /// Listens for one sentence and reads it offline with Whisper, using [hint]
  /// for likely words. Without Whisper, Android shows the phone's own speech
  /// prompt, and Windows its own recogniser, limited to [grammar]. Browsers use
  /// their own recogniser.
  /// [onRecorded] runs when recording has ended and reading takes a moment.
  Future<SpeechOutcome> listen({
    required String prompt,
    required String hint,
    required String Function() grammar,
    void Function()? onRecorded,
  }) => platform.listen(
    prompt: prompt,
    hint: hint,
    grammar: grammar,
    onRecorded: onRecorded,
  );

  /// Ends [listen] early. With Whisper, words already said are still read.
  Future<void> stopListening() => platform.stopListening();
}
