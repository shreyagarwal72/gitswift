import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Custom line icons drawn with paths (no icon font needed).
enum GsGlyph { repo, branch, pr, issue, file, folder, commit, star, release, bell }

class GsIcon extends StatelessWidget {
  final GsGlyph glyph;
  final double size;
  final Color? color;
  const GsIcon(this.glyph, {super.key, this.size = 22, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? const Color(0xFF888888);
    return Semantics(
      excludeSemantics: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: _GlyphPainter(glyph, c),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  final GsGlyph glyph;
  final Color color;
  _GlyphPainter(this.glyph, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 24;
    canvas.scale(u);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    void dot(double x, double y, {bool solid = false}) =>
        canvas.drawCircle(Offset(x, y), 2.4, solid ? fill : line);

    switch (glyph) {
      case GsGlyph.repo:
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                const Rect.fromLTWH(4.5, 3.5, 15, 17), const Radius.circular(3)),
            line);
        canvas.drawLine(const Offset(4.5, 15.5), const Offset(19.5, 15.5), line);
        canvas.drawLine(const Offset(9, 7.5), const Offset(15, 7.5), line);
      case GsGlyph.branch:
        dot(7, 5.5);
        dot(7, 18.5);
        dot(17, 9);
        canvas.drawLine(const Offset(7, 8), const Offset(7, 16), line);
        canvas.drawPath(
            Path()
              ..moveTo(17, 11.4)
              ..quadraticBezierTo(17, 14.5, 7, 15.2),
            line);
      case GsGlyph.pr:
        dot(6.5, 5.5);
        dot(6.5, 18.5);
        dot(17.5, 18.5);
        canvas.drawLine(const Offset(6.5, 8), const Offset(6.5, 16), line);
        canvas.drawPath(
            Path()
              ..moveTo(17.5, 16)
              ..lineTo(17.5, 9)
              ..quadraticBezierTo(17.5, 6.5, 14.5, 6.5)
              ..lineTo(12, 6.5),
            line);
        canvas.drawPath(
            Path()
              ..moveTo(14, 4)
              ..lineTo(11.5, 6.5)
              ..lineTo(14, 9),
            line);
      case GsGlyph.issue:
        canvas.drawCircle(const Offset(12, 12), 8.5, line);
        canvas.drawCircle(const Offset(12, 12), 1.6, fill);
      case GsGlyph.file:
        canvas.drawPath(
            Path()
              ..moveTo(6, 3.5)
              ..lineTo(13.5, 3.5)
              ..lineTo(18, 8)
              ..lineTo(18, 20.5)
              ..lineTo(6, 20.5)
              ..close(),
            line);
        canvas.drawPath(
            Path()
              ..moveTo(13.5, 3.5)
              ..lineTo(13.5, 8)
              ..lineTo(18, 8),
            line);
      case GsGlyph.folder:
        canvas.drawPath(
            Path()
              ..moveTo(3.5, 7)
              ..quadraticBezierTo(3.5, 5, 5.5, 5)
              ..lineTo(9.5, 5)
              ..lineTo(11.5, 7.5)
              ..lineTo(18.5, 7.5)
              ..quadraticBezierTo(20.5, 7.5, 20.5, 9.5)
              ..lineTo(20.5, 17.5)
              ..quadraticBezierTo(20.5, 19.5, 18.5, 19.5)
              ..lineTo(5.5, 19.5)
              ..quadraticBezierTo(3.5, 19.5, 3.5, 17.5)
              ..close(),
            line);
      case GsGlyph.commit:
        canvas.drawCircle(const Offset(12, 12), 3.6, line);
        canvas.drawLine(const Offset(2.5, 12), const Offset(8.4, 12), line);
        canvas.drawLine(const Offset(15.6, 12), const Offset(21.5, 12), line);
      case GsGlyph.star:
        final p = Path();
        for (var i = 0; i < 10; i++) {
          final r = i.isEven ? 9.0 : 4.0;
          final a = -1.5708 + i * 0.62832;
          final pt = Offset(12 + r * math.cos(a), 12.5 + r * math.sin(a));
          i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
        }
        p.close();
        canvas.drawPath(p, line);
      case GsGlyph.release:
        canvas.drawPath(
            Path()
              ..moveTo(3.5, 12)
              ..lineTo(12, 3.5)
              ..lineTo(20.5, 3.5)
              ..lineTo(20.5, 12)
              ..lineTo(12, 20.5)
              ..close(),
            line);
        canvas.drawCircle(const Offset(16, 8), 1.4, fill);
      case GsGlyph.bell:
        canvas.drawPath(
            Path()
              ..moveTo(5.5, 17.5)
              ..lineTo(18.5, 17.5)
              ..quadraticBezierTo(16.5, 15.5, 16.5, 11)
              ..quadraticBezierTo(16.5, 6, 12, 6)
              ..quadraticBezierTo(7.5, 6, 7.5, 11)
              ..quadraticBezierTo(7.5, 15.5, 5.5, 17.5),
            line);
        canvas.drawLine(const Offset(10, 20.5), const Offset(14, 20.5), line);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}
