import '../../theme/app_theme.dart';
import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import '../colors.dart';

/// Draws the GitSwift logo in 3D. [time] is in seconds from 0 to [length].
/// Coordinates follow the 1024x1024 app icon.
class SplashPainter extends CustomPainter {
  final double time;
  SplashPainter(this.time);

  static const length = 1.5;

  static const _orange = Color(0xFFFF6B00);
  static const _deep = Color(0xFF9E3D00);
  static const _light = Color(0xFFFF8A2E);
  static const _ink = Color(0xFF121212);
  static const _hole = Color(0xFF1E1E1E);
  static const _camera = 1600.0;

  static const _tentacles = <List<Offset>>[
    [Offset(380, 545), Offset(350, 650), Offset(290, 668), Offset(235, 625)],
    [Offset(644, 545), Offset(674, 650), Offset(734, 668), Offset(789, 625)],
    [Offset(450, 570), Offset(447, 665), Offset(410, 728), Offset(340, 755)],
    [Offset(574, 570), Offset(577, 665), Offset(614, 728), Offset(684, 755)],
    [Offset(512, 575), Offset(512, 640), Offset(512, 710), Offset(512, 775)],
  ];

  /// Progress of the part of the timeline between [from] and [to] seconds.
  double _phase(double from, double to, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((time - from) / (to - from)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final unit = math.min(size.width / 850, size.height / 1500);
    final turn = _phase(0, 1.1);
    final yaw = -0.85 * (1 - turn);
    final pitch = 0.35 * (1 - turn);

    // Rotates a logo point around the middle of the mascot and projects it.
    Offset project(double x, double y, double z) {
      final dx = x - 512, dy = y - 490;
      final rx = dx * math.cos(yaw) + z * math.sin(yaw);
      final rz = z * math.cos(yaw) - dx * math.sin(yaw);
      final ry = dy * math.cos(pitch) - rz * math.sin(pitch);
      final depth = dy * math.sin(pitch) + rz * math.cos(pitch);
      final f = _camera / (_camera - depth);
      return Offset(rx * f, ry * f);
    }

    canvas.save();
    canvas.translate(size.width / 2, size.height * 0.44);
    canvas.scale(unit);

    final head = _phase(0.35, 0.95, Curves.easeOutBack);
    _shadow(canvas, _phase(0.3, 1.0));
    _drawTentacles(canvas, project);
    if (head > 0) {
      _drawHead(canvas, project, head);
      _drawFace(canvas, project, head);
      _drawBolt(canvas, project);
    }
    canvas.restore();

    _drawName(canvas, size, unit);
  }

  void _shadow(Canvas canvas, double amount) {
    if (amount <= 0) return;
    canvas.drawOval(
      Rect.fromCenter(
          center: const Offset(0, 370), width: 520 * amount, height: 56),
      Paint()
        ..color = Colors.black.withOpacity(0.5 * amount)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
    );
  }

  void _drawTentacles(
      Canvas canvas, Offset Function(double, double, double) project) {
    for (var i = 0; i < _tentacles.length; i++) {
      final p = _tentacles[i];
      final start = 0.03 * i;
      final grow = _phase(start, start + 0.45);
      if (grow <= 0) continue;

      Offset at(double t) {
        final u = 1 - t;
        final flat = p[0] * (u * u * u) +
            p[1] * (3 * u * u * t) +
            p[2] * (3 * u * t * t) +
            p[3] * (t * t * t);
        // Each branch bows toward the viewer and sways as it grows.
        final z = 120 * math.sin(math.pi * t) + 50 * t * (1 - grow);
        return project(flat.dx, flat.dy, z);
      }

      const steps = 24;
      var previous = at(0);
      for (var s = 1; s <= steps; s++) {
        final t = grow * s / steps;
        final next = at(t);
        canvas.drawLine(
          previous,
          next,
          Paint()
            ..color = Color.lerp(_deep, _orange, math.min(1.0, t * 1.6))!
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 58,
        );
        previous = next;
      }

      // Commit node at the tip.
      final pop = _phase(start + 0.35, start + 0.6, Curves.easeOutBack);
      if (pop > 0) {
        canvas.drawCircle(previous, 40 * pop, Paint()..color = Colors.white);
        canvas.drawCircle(previous, 20 * pop, Paint()..color = _hole);
      }
    }
  }

  Path _headOutline(Offset Function(double, double, double) project,
      double scale, double z, Offset shift) {
    const curves = [
      [Offset(512, 190), Offset(640, 190), Offset(732, 280), Offset(732, 420)],
      [Offset(732, 420), Offset(732, 540), Offset(650, 608), Offset(512, 608)],
      [Offset(512, 608), Offset(374, 608), Offset(292, 540), Offset(292, 420)],
      [Offset(292, 420), Offset(292, 280), Offset(384, 190), Offset(512, 190)],
    ];
    const middle = Offset(512, 400);
    final path = Path();
    var first = true;
    for (final c in curves) {
      for (var s = 0; s < 14; s++) {
        final t = s / 14, u = 1 - t;
        final flat = c[0] * (u * u * u) +
            c[1] * (3 * u * u * t) +
            c[2] * (3 * u * t * t) +
            c[3] * (t * t * t);
        final q = middle + (flat - middle) * scale + shift;
        final o = project(q.dx, q.dy, z);
        first ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
        first = false;
      }
    }
    return path..close();
  }

  /// Stacked slices of the head outline give it thickness and a domed front.
  void _drawHead(Canvas canvas,
      Offset Function(double, double, double) project, double grow) {
    for (var i = 8; i >= 1; i--) {
      canvas.drawPath(
        _headOutline(project, grow, -12.0 * i, Offset.zero),
        Paint()..color = Color.lerp(_orange, _deep, i / 8)!,
      );
    }
    const layers = 16;
    for (var i = 0; i <= layers; i++) {
      final k = i / layers;
      final angle = k * 1.25;
      canvas.drawPath(
        _headOutline(project, grow * math.cos(angle),
            110 * math.sin(angle), Offset(-28 * k, -36 * k)),
        Paint()..color = Color.lerp(_orange, _light, k * k)!,
      );
    }
  }

  Path _polygon(
      Offset Function(double, double, double) project, List<Offset> points) {
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final o = project(points[i].dx, points[i].dy, 122);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    return path..close();
  }

  List<Offset> _ellipse(Offset c, double rx, double ry) => [
        for (var i = 0; i < 32; i++)
          c +
              Offset(rx * math.cos(i * math.pi / 16),
                  ry * math.sin(i * math.pi / 16)),
      ];

  void _drawFace(Canvas canvas,
      Offset Function(double, double, double) project, double grow) {
    final blink = math.sin(math.pi * _phase(1.15, 1.32, Curves.linear));
    final open = math.max(0.08, 1 - blink) * grow;
    // The pupils glance to the side, then settle on the viewer.
    final look = _phase(0.9, 1.15);
    for (final left in const [true, false]) {
      final eye = Offset(left ? 420 : 604, 460);
      final pupil = Offset(left ? 432 : 592, 470) +
          Offset(-20 * (1 - look), 0);
      canvas.drawPath(_polygon(project, _ellipse(eye, 52 * grow, 60 * open)),
          Paint()..color = Colors.white);
      canvas.drawPath(
          _polygon(project, _ellipse(pupil, 28 * grow, 28 * open)),
          Paint()..color = _ink);
    }
  }

  void _drawBolt(
      Canvas canvas, Offset Function(double, double, double) project) {
    final strike = _phase(0.95, 1.1, Curves.easeInCubic);
    if (strike <= 0) return;
    final fall = Offset(0, -140 * (1 - strike));
    final bolt = _polygon(project, [
      for (final p in const [
        Offset(530, 220),
        Offset(568, 220),
        Offset(525, 300),
        Offset(580, 300),
        Offset(490, 425),
        Offset(515, 335),
        Offset(465, 335),
      ])
        p + fall,
    ]);
    final flash = 1 - _phase(1.1, 1.4);
    if (strike == 1 && flash > 0) {
      canvas.drawPath(
        bolt,
        Paint()
          ..color = Colors.white.withOpacity(flash)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30),
      );
    }
    canvas.drawPath(bolt, Paint()..color = Colors.white.withOpacity(strike));
  }

  void _drawName(Canvas canvas, Size size, double unit) {
    final show = _phase(1.15, 1.45);
    if (show <= 0) return;
    final text = TextPainter(
      text: TextSpan(
        text: 'GitSwift',
        style: TextStyle(
          fontFamily: AppTheme.uiFont,
          fontSize: 112 * unit,
          fontWeight: FontWeight.w900,
          color: Colors.white.withOpacity(show),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(
      canvas,
      Offset((size.width - text.width) / 2,
          size.height * 0.44 + (430 + 50 * (1 - show)) * unit),
    );
    text.dispose();
  }

  @override
  bool shouldRepaint(SplashPainter old) => old.time != time;
}
