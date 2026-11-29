// Renders the logo (tool/logo_painter.dart) into Android launcher icons,
// assets/logo.png (shown in the app) and docs/logo.png.
//
//   flutter test tool/gen_icons_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'logo_painter.dart';

Future<void> render(String path, int px, CustomPainter painter) async {
  final rec = ui.PictureRecorder();
  painter.paint(Canvas(rec), Size.square(px.toDouble()));
  final img = await rec.endRecording().toImage(px, px);
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}

/// Full-bleed gradient used as the adaptive icon background layer.
class _Bg extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [LogoColors.green, LogoColors.greenDark],
          ).createShader(Offset.zero & size),
      );

  @override
  bool shouldRepaint(_) => false;
}

void main() {
  testWidgets('generate icons', (t) async {
    await t.runAsync(() async {
      final font = File('tool/fonts/NotoNaskhArabic.ttf').readAsBytesSync();
      await (FontLoader(logoFont)..addFont(Future.value(ByteData.sublistView(font)))).load();
      const res = 'android/app/src/main/res';
      const densities = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};
      for (final e in densities.entries) {
        final dir = '$res/mipmap-${e.key}';
        // legacy icon (pre Android 8): 48dp, rounded square included
        await render('$dir/ic_launcher.png', (48 * e.value).round(), const LogoPainter());
        // adaptive layers: 108dp, artwork kept inside the 66dp safe zone
        final a = (108 * e.value).round();
        await render('$dir/ic_launcher_foreground.png', a,
            const LogoPainter(background: false, scale: .76));
        await render('$dir/ic_launcher_background.png', a, _Bg());
      }
      await render('../docs/logo.png', 1024, const LogoPainter());
      await render('assets/logo.png', 512, const LogoPainter());
      await render('../docs/logo-512.png', 512, const LogoPainter());
    });
  });
}
