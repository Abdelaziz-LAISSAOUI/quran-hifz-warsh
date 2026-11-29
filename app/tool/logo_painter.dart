// The app logo artwork. Rendered to PNGs by tool/gen_icons_test.dart
// (launcher icons, app/assets/logo.png, docs/logo.png).
//
// A mushaf page being memorized: the opening of Al-Fatiha is revealed up to
// the end of ayah 2 (gold star), the next ayah is the highlighted block and
// the rest of the page is still hidden, which is exactly what the app does.

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const logoFont = 'LogoNaskh'; // loaded from tool/fonts by the generator

class LogoColors {
  static const green = Color(0xFF2E6B4F);
  static const greenDark = Color(0xFF173F2F);
  static const ink = Color(0xFF173F2F);
  static const paper = Color(0xFFFBF6EA);
  static const block = Color(0xFFE6D9BE);
  static const gold = Color(0xFFC9A04E);
}

class LogoPainter extends CustomPainter {
  /// Draw the green rounded square. Off for the adaptive-icon foreground layer.
  final bool background;

  /// Scale of the page artwork (adaptive icons need it inside the safe zone).
  final double scale;

  const LogoPainter({this.background = true, this.scale = 1});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    canvas.save();
    canvas.scale(s);
    if (background) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 1, 1), const Radius.circular(.22)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [LogoColors.green, LogoColors.greenDark],
          ).createShader(const Rect.fromLTWH(0, 0, 1, 1)),
      );
    }
    canvas.translate(.5, .5);
    canvas.scale(scale);
    canvas.translate(-.5, -.5);
    _page(canvas);
    canvas.restore();
  }

  void _page(Canvas canvas) {
    const page = Rect.fromLTRB(.21, .15, .79, .85);
    canvas.drawRRect(
      RRect.fromRectAndRadius(page.shift(const Offset(0, .025)), const Radius.circular(.05)),
      Paint()
        ..color = Colors.black.withValues(alpha: .28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .02),
    );
    canvas.drawRRect(RRect.fromRectAndRadius(page, const Radius.circular(.05)),
        Paint()..color = LogoColors.paper);
    canvas.drawRRect(
      RRect.fromRectAndRadius(page.deflate(.03), const Radius.circular(.025)),
      Paint()
        ..color = LogoColors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = .012,
    );

    const left = .30, right = .70, rowH = .1;
    const rows = [.255, .375, .51, .63]; // row tops

    // Text is laid out at 1000x (unit-sized fonts lay out badly) and scaled
    // down; size chosen so the first line fills the page width.
    const k = 1000.0;
    const starR = .027, minNext = .07, gap = .01;
    final p1 = _text('ٱلْحَمْدُ لِلَّهِ', 100), p2 = _text('رَبِّ ٱلْعَٰلَمِينَ', 100);
    final fontSize = [
      (right - left) * k / p1.width * 100, // line 1 fits the width
      (right - left - minNext - 2 * starR - 2 * gap) * k / p2.width * 100, // line 2 + star + next block
      rowH * 1.15 * k / p1.height * 100, // fits the row height
    ].reduce(math.min);
    final t1 = _text('ٱلْحَمْدُ لِلَّهِ', fontSize);
    final t2 = _text('رَبِّ ٱلْعَٰلَمِينَ', fontSize);

    void drawRow(TextPainter t, double rightEdge, double top) {
      canvas.save();
      canvas.translate(rightEdge - t.width / k, top + rowH / 2 - t.height / k / 2);
      canvas.scale(1 / k);
      t.paint(canvas, Offset.zero);
      canvas.restore();
    }

    drawRow(t1, right, rows[0]);
    drawRow(t2, right, rows[1]);
    final starX = right - t2.width / k - gap - starR;
    _star(canvas, Offset(starX, rows[1] + rowH * .55), starR);

    RRect bar(double l, double r, double top) => RRect.fromRectAndRadius(
        Rect.fromLTRB(l, top + .018, r, top + rowH - .018), const Radius.circular(.02));
    canvas.drawRRect(bar(left, starX - starR - gap, rows[1]), Paint()..color = LogoColors.gold);
    final block = Paint()..color = LogoColors.block;
    canvas.drawRRect(bar(left, right, rows[2]), block);
    canvas.drawRRect(bar(left + .11, right, rows[3]), block);
    canvas.drawRRect(bar(left, left + .09, rows[3]), block);
  }

  TextPainter _text(String s, double size) => TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontFamily: logoFont,
            fontSize: size,
            height: 1,
            fontWeight: FontWeight.w700,
            color: LogoColors.ink,
            fontVariations: const [FontVariation('wght', 700)],
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();

  /// Eight-pointed star used as the ayah-end marker.
  void _star(Canvas canvas, Offset c, double r) {
    final p = Path();
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8 - math.pi / 2;
      final rr = i.isEven ? r : r * .72;
      final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(p..close(), Paint()..color = LogoColors.gold);
    canvas.drawCircle(c, r * .4, Paint()..color = LogoColors.paper);
  }

  @override
  bool shouldRepaint(LogoPainter old) => old.background != background || old.scale != scale;
}
