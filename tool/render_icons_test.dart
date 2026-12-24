// Draws the app icon and writes every size Windows, Android and iPhone need.
// Run: flutter test tool/render_icons_test.dart
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:omnicalc/design/tokens.dart';

void paintGlyph(Canvas canvas, double s, {double scale = 1}) {
  canvas
    ..save()
    ..translate(s / 2, s / 2)
    ..scale(scale)
    ..translate(-s / 2, -s / 2);
  void bar(double y) {
    final r = Radius.circular(s * 0.07);
    final face = RRect.fromLTRBR(s * 0.25, y, s * 0.75, y + s * 0.14, r);
    canvas
      ..drawRRect(
        RRect.fromLTRBR(s * 0.25, y, s * 0.75, y + s * 0.21, r),
        Paint()..color = Candy.sun.side,
      )
      ..drawRRect(
        face,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, Candy.sun.top],
          ).createShader(face.outerRect),
      );
  }

  bar(s * 0.25);
  bar(s * 0.51);
  canvas.restore();
}

void paintIcon(Canvas canvas, double s) {
  final r = Radius.circular(s * 0.22);
  final face = RRect.fromLTRBR(s * .04, s * .03, s * .96, s * .88, r);
  canvas
    ..drawRRect(
      RRect.fromLTRBR(s * .04, s * .1, s * .96, s * .97, r),
      Paint()..color = Candy.rose.side,
    )
    ..drawRRect(
      face,
      Paint()..shader = Candy.rose.gradient.createShader(face.outerRect),
    );
  canvas
    ..save()
    ..translate(0, -s * 0.03);
  paintGlyph(canvas, s);
  canvas.restore();
}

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
        // Adaptive foreground: 108dp canvas, artwork inside the 66dp circle.
        File('$res/mipmap-$d/ic_launcher_foreground.png').writeAsBytesSync(
          await png((108 * k).round(), (c, s) => paintGlyph(c, s, scale: 0.95)),
        );
      }
      // iPhones round the corners themselves, so these fill the square.
      void square(Canvas c, double s) {
        final all = Rect.fromLTWH(0, 0, s, s);
        c.drawRect(
          all,
          Paint()..shader = Candy.rose.gradient.createShader(all),
        );
        paintGlyph(c, s, scale: 0.95);
      }

      for (final (name, size, paint) in [
        ('icon-192', 192, paintIcon),
        ('icon-512', 512, paintIcon),
        ('icon-maskable-512', 512, square),
        ('apple-touch-icon', 180, square),
      ]) {
        File('web/icons/$name.png').writeAsBytesSync(await png(size, paint));
      }
      File('docs/icon.png').writeAsBytesSync(await png(256, paintIcon));
    });
  });
}
