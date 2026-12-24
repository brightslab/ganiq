import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/omni_app.dart';
import 'app/services.dart';
import 'data/platform/native_bridge.dart';
import 'data/storage/key_value_store.dart';
import 'features/modules.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const native = NativeBridge();
  if (kIsWeb) await loadWebFonts(native);
  KeyValueStore store;
  try {
    store = await native.openStore();
  } on Exception {
    store = MemoryStore(); // still a working calculator, just forgetful
  }
  final services = AppServices(store: store, registry: buildRegistry());
  await services.load();
  runApp(OmniApp(services: services));
}

/// iPhones have no Roboto, and browsers cannot use the system font here. The
/// files sit in web/fonts, so the other apps do not carry them.
Future<void> loadWebFonts(NativeBridge native) async {
  final loader = FontLoader('Roboto');
  for (final weight in ['regular', 'medium', 'bold', 'black']) {
    loader.addFont(native.siteFile('fonts/roboto-$weight.ttf'));
  }
  try {
    await loader.load();
  } on Object {
    // Shows the browser engine's plain font instead.
  }
}
