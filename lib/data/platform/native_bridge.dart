/// The few platform services OmniCalc needs, without third-party plugins.
library;

import 'dart:io';

import 'package:flutter/services.dart';

class NativeBridge {
  const NativeBridge();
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
}
