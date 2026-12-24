import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Uses the real Roboto and icon fonts, so layout tests measure true widths.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await loadAppFonts();
  await testMain();
}

Future<void> loadAppFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final files = Directory('$root/bin/cache/artifacts/material_fonts')
      .listSync()
      .whereType<File>();
  Future<void> load(String family, RegExp pattern) async {
    final loader = FontLoader(family);
    for (final f in files) {
      if (pattern.hasMatch(f.uri.pathSegments.last.toLowerCase())) {
        loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
    }
    await loader.load();
  }

  await load('Roboto', RegExp(r'^roboto-(regular|medium|bold|black)\.ttf$'));
  await load('MaterialIcons', RegExp(r'^materialicons'));
}
