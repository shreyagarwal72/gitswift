import 'package:flutter/widgets.dart';
import 'colors.dart';
import 'tokens.dart';

/// Where the mascot is shown. [onDark] is a white octopus with headphones for
/// the obsidian login hero; [onLight] is the outlined coder octopus (glasses
/// and laptop) used for empty states.
enum OctoStyle { onDark, onLight }

/// Custom-painted octopus mascot for GitSwift. No image assets needed.
class GsOctoMascot extends StatelessWidget {
  final double size;
  final OctoStyle style;

  /// Soft orange halo behind the mascot.
  final bool glow;

  /// Arms over the eyes, used while a hidden token is being entered.
  final bool coverEyes;

  const GsOctoMascot({
    super.key,
    this.size = 76,
    this.style = OctoStyle.onDark,
    this.glow = false,
    this.coverEyes = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'GitSwift Octo mascot',
      image: true,
      child: Center(
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
            size: Size.square(size),
            painter: _OctoPainter(
              outlined: style == OctoStyle.onLight,
              glow: glow,
              coverEyes: coverEyes,
            ),
          ),
        ),
      ),
    );
  }
}

class _OctoPainter extends CustomPainter {
  final bool outlined;
  final bool glow;
  final bool coverEyes;
  _OctoPainter(
      {required this.outlined,
      required this.glow,
      required this.coverEyes});

  static const _ink = Color(0xFF2B2B2B);
  static Color get _orange => Gs.accent;

  // Tentacles for the left side, as [start, control1, control2, end] in a
  // 100x100 box. The right side is mirrored around x = 50.
  static const _left = <List<Offset>>[
    [Offset(36, 55), Offset(22, 60), Offset(10, 58), Offset(9, 70)],
    [Offset(40, 58), Offset(32, 72), Offset(20, 74), Offset(22, 87)],
    [Offset(45, 59), Offset(44, 74), Offset(36, 82), Offset(40, 93)],
  ];

  Path _tentacle(List<Offset> p, {bool mirror = false}) {
    Offset o(Offset v) => mirror ? Offset(100 - v.dx, v.dy) : v;
    return Path()
      ..moveTo(o(p[0]).dx, o(p[0]).dy)
      ..cubicTo(o(p[1]).dx, o(p[1]).dy, o(p[2]).dx, o(p[2]).dy, o(p[3]).dx,
          o(p[3]).dy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100);

    final bodyColor =
        outlined ? const Color(0xFFFFF6EE) : const Color(0xFFFFFFFF);

    if (glow) {
      final rect = Rect.fromCircle(center: const Offset(50, 52), radius: 50);
      canvas.drawCircle(
        const Offset(50, 52),
        50,
        Paint()
          ..shader = RadialGradient(colors: [
            _orange.withOpacity(0.20),
            _orange.withOpacity(0.0),
          ]).createShader(rect),
      );
    }

    // Tentacles: optional ink outline first, then the body colour on top.
    final paths = <Path>[
      for (final t in _left) _tentacle(t),
      for (final t in _left) _tentacle(t, mirror: true),
    ];
    if (outlined) {
      final ink = Paint()
        ..color = _ink
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 8.6;
      for (final p in paths) {
        canvas.drawPath(p, ink);
      }
    }
    final tentacle = Paint()
      ..color = bodyColor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 6.4;
    final sucker = Paint()..color = outlined ? _orange.withOpacity(0.45) : _orange;
    for (final p in paths) {
      canvas.drawPath(p, tentacle);
      for (final m in p.computeMetrics()) {
        for (final t in const [0.42, 0.62, 0.82]) {
          final tan = m.getTangentForOffset(m.length * t);
          if (tan != null) canvas.drawCircle(tan.position, 1.25, sucker);
        }
      }
    }

    // Headphones band (behind the head).
    final band = Paint()
      ..color = outlined ? const Color(0xFF5A5A5A) : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4;
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(50, 36), width: 58, height: 58),
      3.14159,
      3.14159,
      false,
      band,
    );

    // Head.
    final head = Rect.fromCenter(
        center: const Offset(50, 38), width: 46, height: 50);
    canvas.drawOval(head, Paint()..color = bodyColor);
    if (outlined) {
      canvas.drawOval(
        head,
        Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    // Ear cups.
    final cup = Paint()..color = _orange;
    for (final x in const [17.5, 72.5]) {
      final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 28, 10, 24), const Radius.circular(5));
      canvas.drawRRect(r, cup);
      canvas.drawRRect(
        r.deflate(2),
        Paint()
          ..color = Colors.white.withOpacity(0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }

    // Eyes and smile.
    final eye = Paint()..color = _ink;
    const eyeY = 40.0;
    if (outlined) {
      final lens = Paint()
        ..color = _ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(const Offset(40, eyeY), 7, lens);
      canvas.drawCircle(const Offset(60, eyeY), 7, lens);
      canvas.drawLine(const Offset(47, eyeY), const Offset(53, eyeY), lens);
      canvas.drawCircle(const Offset(40, eyeY), 2.2, eye);
      canvas.drawCircle(const Offset(60, eyeY), 2.2, eye);
    } else {
      canvas.drawCircle(const Offset(41, eyeY), 3, eye);
      canvas.drawCircle(const Offset(59, eyeY), 3, eye);
      final shine = Paint()..color = Colors.white;
      canvas.drawCircle(const Offset(42, eyeY - 1), 0.9, shine);
      canvas.drawCircle(const Offset(60, eyeY - 1), 0.9, shine);
    }
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(50, 48), width: 10, height: 7),
      0.3,
      2.5,
      false,
      Paint()
        ..color = _ink
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.5,
    );

    if (coverEyes) {
      final edge = Paint()
        ..color = _ink
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 8.6;
      final arm = Paint()
        ..color = bodyColor
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 7;
      for (final mirror in const [false, true]) {
        final p = _tentacle(const [
          Offset(30, 58),
          Offset(22, 46),
          Offset(30, 40),
          Offset(43, 40),
        ], mirror: mirror);
        canvas.drawPath(p, edge);
        canvas.drawPath(p, arm);
      }
    }

    // Laptop held in the right tentacles (coder variant).
    if (outlined) {
      canvas.save();
      canvas.translate(70, 72);
      canvas.rotate(-0.16);
      final screen = RRect.fromRectAndRadius(
          const Rect.fromLTWH(-15, -10, 30, 18), const Radius.circular(2));
      canvas.drawRRect(screen, Paint()..color = const Color(0xFFD9DCE1));
      canvas.drawRRect(
        screen,
        Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(-18, 8, 36, 3.2), const Radius.circular(1.6)),
        Paint()..color = const Color(0xFFB4B8BF),
      );
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OctoPainter old) =>
      old.outlined != outlined ||
      old.glow != glow ||
      old.coverEyes != coverEyes;
}
