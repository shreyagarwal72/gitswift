import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum OctoMood { happy, searching, sleeping }

/// Lightweight custom-painted Octopus developer mascot for GitSwift.
class GsOctoMascot extends StatelessWidget {
  final double size;
  final OctoMood mood;

  const GsOctoMascot({
    super.key,
    this.size = 76,
    this.mood = OctoMood.happy,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'GitSwift Octo mascot',
      child: Center(
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
            size: Size.square(size),
            painter: _OctoPainter(mood: mood),
          ),
        ),
      ),
    );
  }
}

class _OctoPainter extends CustomPainter {
  final OctoMood mood;

  _OctoPainter({required this.mood});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final glowPaint = Paint()..color = AppColors.orange.withOpacity(0.14);
    canvas.drawCircle(Offset(w * 0.5, h * 0.48), w * 0.46, glowPaint);

    final bodyPaint = Paint()..color = AppColors.orange;
    // Head
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.42),
        width: w * 0.58,
        height: h * 0.50,
      ),
      bodyPaint,
    );

    // Tentacles
    for (var i = 0; i < 4; i++) {
      final x = w * (0.28 + i * 0.145);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - w * 0.05, h * 0.58, w * 0.10, h * 0.24),
          Radius.circular(w * 0.05),
        ),
        bodyPaint,
      );
    }

    // Eyes
    final eyePaint = Paint()..color = AppColors.white;
    if (mood == OctoMood.sleeping) {
      final linePaint = Paint()
        ..color = AppColors.white
        ..strokeWidth = w * 0.04
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
          Offset(w * 0.35, h * 0.42), Offset(w * 0.43, h * 0.42), linePaint);
      canvas.drawLine(
          Offset(w * 0.57, h * 0.42), Offset(w * 0.65, h * 0.42), linePaint);
    } else {
      canvas.drawCircle(Offset(w * 0.39, h * 0.41), w * 0.055, eyePaint);
      canvas.drawCircle(Offset(w * 0.61, h * 0.41), w * 0.055, eyePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _OctoPainter oldDelegate) =>
      oldDelegate.mood != mood;
}
