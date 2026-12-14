import 'package:flutter/widgets.dart';
import 'tokens.dart';

/// Circuit-style git branches in the corners of the sign-in screen.
class LoginBackdrop extends CustomPainter {
  static const background = Color(0xFF0B0B0B);
  static const orange = Color(0xFFFF6B00);

  final Color? accent;
  const LoginBackdrop({this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final line = Paint()
      ..color = (accent ?? Gs.accent).withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.5;

    void trace(List<Offset> points) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, line);
      canvas.drawCircle(points.last, 4.5, Paint()..color = background);
      canvas.drawCircle(points.last, 4.5, line);
    }

    // Kept to the edges so they never cross the form.
    // Level with the mascot, well clear of the header.
    trace([Offset(0, h * 0.30), Offset(26, h * 0.30)]);
    trace([
      Offset(0, h * 0.325),
      Offset(12, h * 0.325),
      Offset(24, h * 0.34),
      Offset(40, h * 0.34),
    ]);
    trace([
      Offset(w, h * 0.30),
      Offset(w - 16, h * 0.32),
      Offset(w - 34, h * 0.32),
    ]);
    trace([
      Offset(w, h * 0.34),
      Offset(w - 30, h * 0.37),
      Offset(w - 62, h * 0.37),
    ]);
    trace([
      Offset(w, h - 34),
      Offset(w - 60, h - 34),
      Offset(w - 78, h - 16),
      Offset(w - 108, h - 16),
    ]);
  }

  @override
  bool shouldRepaint(LoginBackdrop old) => false;
}

/// Glowing floor under the mascot, with a few sparks.
class MascotStage extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.width / 2;
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(centre, size.height - 8), width: 180, height: 14),
      Paint()
        ..color = LoginBackdrop.orange.withOpacity(0.75)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    final spark = Paint()..color = LoginBackdrop.orange;
    for (final (dx, dy, r) in [
      (-118.0, 0.40, 6.0),
      (-136.0, 0.62, 4.0),
      (120.0, 0.28, 7.0),
      (104.0, 0.50, 3.0),
    ]) {
      final c = Offset(centre + dx, size.height * dy);
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - r)
          ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
          ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r),
        spark,
      );
    }
  }

  @override
  bool shouldRepaint(MascotStage old) => false;
}
