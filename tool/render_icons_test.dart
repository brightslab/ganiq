// Draws the app icon and writes every size Windows, Android and iPhone need.
// Run: flutter test tool/render_icons_test.dart
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'icon_art.dart';

/// The finished icon with rounded corners, for places that do not add them.
void paintIcon(Canvas c, double s) {
  c
    ..save()
    ..clipRRect(
      RRect.fromLTRBR(
        s * .02,
        s * .02,
        s * .98,
        s * .98,
        Radius.circular(s * .22),
      ),
    );
  paintBackground(c, s);
  paintGlyph(c, s);
  c.restore();
}

/// iPhones and some Android phones round the corners themselves.
void paintSquare(Canvas c, double s) {
  paintBackground(c, s);
  paintGlyph(c, s);
}

/// Android crops an adaptive icon to its middle 72 of 108 parts.
void Function(Canvas, double) adaptive(void Function(Canvas, double) art) =>
    (c, s) {
      c
        ..save()
        ..translate(s * .12, s * .13)
        ..scale(.76);
      art(c, s);
      c.restore();
    };

Future<Uint8List> png(int size, void Function(Canvas, double) paint) async {
  final rec = ui.PictureRecorder();
  paint(Canvas(rec), size.toDouble());
  final img = await rec.endRecording().toImage(size, size);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

/// ICO files may embed PNGs directly: a header, a directory, then the images.
Uint8List ico(Map<int, Uint8List> images) {
  final head = ByteData(6 + 16 * images.length)
    ..setUint16(2, 1, Endian.little)
    ..setUint16(4, images.length, Endian.little);
  var offset = head.lengthInBytes;
  var at = 6;
  for (final MapEntry(key: size, value: bytes) in images.entries) {
    head
      ..setUint8(at, size == 256 ? 0 : size)
      ..setUint8(at + 1, size == 256 ? 0 : size)
      ..setUint16(at + 4, 1, Endian.little)
      ..setUint16(at + 6, 32, Endian.little)
      ..setUint32(at + 8, bytes.length, Endian.little)
      ..setUint32(at + 12, offset, Endian.little);
    offset += bytes.length;
    at += 16;
  }
  final out = BytesBuilder()..add(head.buffer.asUint8List());
  images.values.forEach(out.add);
  return out.takeBytes();
}

void main() {
  testWidgets('render icons', (tester) async {
    await tester.runAsync(() async {
      File('windows/runner/resources/app_icon.ico').writeAsBytesSync(
        ico({
          for (final s in [16, 24, 32, 48, 64, 128, 256])
            s: await png(s, paintIcon),
        }),
      );
      const res = 'android/app/src/main/res';
      for (final (d, k) in [
        ('mdpi', 1.0),
        ('hdpi', 1.5),
        ('xhdpi', 2.0),
        ('xxhdpi', 3.0),
        ('xxxhdpi', 4.0),
      ]) {
        File('$res/mipmap-$d/ic_launcher.png')
            .writeAsBytesSync(await png((48 * k).round(), paintIcon));
        for (final (name, paint) in [
          ('background', paintBackground),
          ('foreground', adaptive(paintGlyph)),
          ('monochrome', adaptive(paintOutline)),
        ]) {
          File('$res/mipmap-$d/ic_launcher_$name.png')
              .writeAsBytesSync(await png((108 * k).round(), paint));
        }
      }
      for (final (name, size, paint) in [
        ('icon-192', 192, paintIcon),
        ('icon-512', 512, paintIcon),
        ('icon-maskable-512', 512, paintSquare),
        ('apple-touch-icon', 180, paintSquare),
      ]) {
        File('web/icons/$name.png').writeAsBytesSync(await png(size, paint));
      }
      File('docs/icon.png').writeAsBytesSync(await png(256, paintIcon));
    });
  });
}
