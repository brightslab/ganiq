import 'package:material_ui/material_ui.dart';

import 'app/omni_app.dart';
import 'app/services.dart';
import 'data/platform/native_bridge.dart';
import 'data/storage/key_value_store.dart';
import 'features/modules.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const native = NativeBridge();
  KeyValueStore store;
  try {
    store = FileStore(await native.dataDirectory());
  } on Exception {
    store = MemoryStore(); // still a working calculator, just forgetful
  }
  final services = AppServices(store: store, registry: buildRegistry());
  await services.load();
  runApp(OmniApp(services: services));
}
