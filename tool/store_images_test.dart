// Draws the cover for the download page, 630 x 500 at double size.
// Run: flutter test tool/store_images_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'icon_art.dart';

void main() {
  testWidgets('cover', (t) async {
    await t.runAsync(() async {
      for (final weight in ['medium', 'black']) {
        final font = FontLoader('R$weight')
          ..addFont(
            Future.value(
              ByteData.sublistView(
                File('web/fonts/roboto-$weight.ttf').readAsBytesSync(),
              ),
            ),
          );
        await font.load();
      }
      Future<ui.Image> shot(String name) async {
        final codec = await ui.instantiateImageCodec(
          File('docs/screenshots/$name.png').readAsBytesSync(),
        );
        return (await codec.getNextFrame()).image;
      }

      const w = 1260.0, h = 1000.0;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec)
        ..drawRect(
          const Rect.fromLTWH(0, 0, w, h),
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-.5, -.6),
              radius: 1.3,
              colors: [Color(0xFF16305A), Color(0xFF050814)],
            ).createShader(const Rect.fromLTWH(0, 0, w, h)),
        );
      void phone(ui.Image img, double x, double y, double width, double turn) {
        final height = width * img.height / img.width;
        final r = RRect.fromLTRBR(
          0,
          0,
          width,
          height,
          const Radius.circular(38),
        );
        c
          ..save()
          ..translate(x, y)
          ..rotate(turn)
          ..drawRRect(
            r.inflate(12).shift(const Offset(0, 14)),
            Paint()
              ..color = const Color(0xAA000000)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
          )
          ..drawRRect(r.inflate(12), Paint()..color = const Color(0xFF26334F))
          ..clipRRect(r)
          ..drawImageRect(
            img,
            Rect.fromLTWH(0, 0, img.width + 0.0, img.height + 0.0),
            Rect.fromLTWH(0, 0, width, height),
            Paint()..filterQuality = FilterQuality.high,
          )
          ..restore();
      }

      phone(await shot('phone-gold-light'), 905, 190, 330, .07);
      phone(await shot('phone-home-dark'), 640, 120, 370, -.05);
      c
        ..save()
        ..translate(40, 90);
      paintGlyph(c, 330);
      c.restore();
      void text(String s, double y, double size, String font, Color color) =>
          TextPainter(
              text: TextSpan(
                text: s,
                style: TextStyle(
                  fontFamily: font,
                  fontSize: size,
                  height: 1.25,
                  color: color,
                ),
              ),
              textDirection: TextDirection.ltr,
            )
            ..layout(maxWidth: 540)
            ..paint(c, Offset(80, y));
      text('Ganiq', 410, 150, 'Rblack', Colors.white);
      text(
        'Gold, loans, FD, SIP,\ncurrency and more',
        625,
        46,
        'Rmedium',
        const Color(0xFFCFE4FF),
      );
      text(
        'Speak it. Works offline. Free.',
        780,
        34,
        'Rmedium',
        const Color(0xFFFFC94A),
      );
      final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('dist/itch.io page/cover.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
