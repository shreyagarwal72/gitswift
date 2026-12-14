import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'tokens.dart';

enum OctoMood { sleeping, searching, empty, broken, offline, cheering, calm }

/// Picks a mood from the message shown with it.
OctoMood octoMoodFor(String message) {
  final m = message.toLowerCase();
  if (RegExp(r'offline|internet|connection|network').hasMatch(m)) {
    return OctoMood.offline;
  }
  if (RegExp(r'could not|cannot|failed|error|wrong|denied|limit|not found')
      .hasMatch(m)) {
    return OctoMood.broken;
  }
  if (RegExp(r'search|match|found').hasMatch(m)) return OctoMood.searching;
  return OctoMood.empty;
}

/// The bolt octopus. It moves for a few seconds, then rests; tap to replay.
/// Stays still when animations are turned off.
class GsOctoState extends StatefulWidget {
  final OctoMood mood;
  final double size;
  const GsOctoState(this.mood, {super.key, this.size = 96});

  @override
  State<GsOctoState> createState() => _GsOctoStateState();
}

class _GsOctoStateState extends State<GsOctoState>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 4800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _c.value = 0;
    } else if (_c.value == 0 && !_c.isAnimating) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: GestureDetector(
          onTap: () {
            if (!MediaQuery.of(context).disableAnimations) _c.forward(from: 0);
          },
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _Painter(widget.mood, _c, Gs.accent, Gs.of(context).text),
          ),
        ),
      );
}

class _Painter extends CustomPainter {
  final OctoMood mood;
  final Animation<double> t;
  final Color accent, ink;
  _Painter(this.mood, this.t, this.accent, this.ink) : super(repaint: t);

  static const _dark = Color(0xFF121212);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 200);
    // Three whole waves, so the last frame matches the first.
    final wave = math.sin(t.value * math.pi * 6);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Paint stroke(Color c, double w) => line
      ..color = c
      ..strokeWidth = w;
    final fill = Paint();
    void seg(double x1, double y1, double x2, double y2, Color c, double w) =>
        canvas.drawLine(Offset(x1, y1), Offset(x2, y2), stroke(c, w));

    canvas.save();
    canvas.translate(0, wave * 3);
    if (mood == OctoMood.broken) {
      canvas.translate(100, 100);
      canvas.rotate(-0.12 + wave * 0.05);
      canvas.translate(-100, -100);
    }

    // Tentacles end in commit nodes that sway.
    const arms = <List<double>>[
      [72, 118, 62, 150, 45, 148, 20, 150],
      [86, 124, 82, 160, 70, 172, 46, 176],
      [100, 126, 100, 144, 100, 162, 100, 180],
      [114, 124, 118, 160, 130, 172, 154, 176],
      [128, 118, 138, 150, 155, 148, 180, 150],
    ];
    for (var i = 0; i < arms.length; i++) {
      final a = arms[i];
      final dy = math.sin(t.value * math.pi * 6 + i) * 4 - math.sin(i * 1.0) * 4;
      // Cheering lifts the outer arms.
      final lift = mood == OctoMood.cheering && (i == 0 || i == 4) ? 75.0 : 0.0;
      final end = Offset(a[6], a[7] + dy - lift);
      canvas.drawPath(
          Path()
            ..moveTo(a[0], a[1])
            ..cubicTo(a[2], a[3], a[4], a[5], end.dx, end.dy),
          stroke(accent, 10));
      canvas.drawCircle(end, 6, stroke(accent, 4));
    }

    canvas.drawPath(
        Path()
          ..moveTo(45, 100)
          ..cubicTo(45, 55, 68, 30, 100, 30)
          ..cubicTo(132, 30, 155, 55, 155, 100)
          ..cubicTo(155, 125, 135, 134, 100, 134)
          ..cubicTo(65, 134, 45, 125, 45, 100)
          ..close(),
        fill..color = accent);
    canvas.drawPath(
        Path()
          ..addPolygon(const [
            Offset(108, 38), Offset(86, 70), Offset(100, 70),
            Offset(92, 94), Offset(120, 58), Offset(104, 58),
          ], true),
        fill..color = _dark);

    void eyes(double dx, double dy) {
      for (final x in const [78.0, 122.0]) {
        canvas.drawOval(
            Rect.fromCenter(center: Offset(x, 105), width: 30, height: 34),
            fill..color = const Color(0xFFFFFFFF));
        canvas.drawCircle(Offset(x + dx, 105 + dy), 7, fill..color = _dark);
      }
    }

    switch (mood) {
      case OctoMood.sleeping:
        for (final x in const [66.0, 110.0]) {
          canvas.drawPath(
              Path()
                ..moveTo(x, 105)
                ..quadraticBezierTo(x + 12, 118, x + 24, 105),
              stroke(_dark, 5));
        }
      case OctoMood.cheering:
        for (final x in const [66.0, 110.0]) {
          canvas.drawPath(
              Path()
                ..moveTo(x, 110)
                ..quadraticBezierTo(x + 12, 92, x + 24, 110),
              stroke(_dark, 6));
        }
      case OctoMood.calm:
        eyes(0, wave * 3);
      case OctoMood.searching:
        eyes(wave * 6, 3);
      case OctoMood.empty:
        eyes(wave * 3, 5);
      case OctoMood.broken:
        for (final x in const [78.0, 122.0]) {
          seg(x - 10, 95, x + 10, 115, _dark, 6);
          seg(x + 10, 95, x - 10, 115, _dark, 6);
        }
      case OctoMood.offline:
        eyes(0, 4);
        seg(62, 88, 88, 78, _dark, 5);
        seg(138, 88, 112, 78, _dark, 5);
    }
    canvas.restore();

    switch (mood) {
      case OctoMood.calm:
        break;
      case OctoMood.cheering:
        for (final p in const [
          Offset(24, 30), Offset(176, 34), Offset(50, 14), Offset(155, 12),
        ]) {
          canvas.drawCircle(
              p.translate(0, wave * 5), 5, stroke(accent, 4));
        }
      case OctoMood.sleeping:
        void z(double x, double y, double s) => canvas.drawPath(
            Path()
              ..moveTo(x, y)
              ..relativeLineTo(s, 0)
              ..relativeLineTo(-s, s)
              ..relativeLineTo(s, 0),
            stroke(ink, 4));
        z(150, 45 - wave * 4, 16);
        z(172, 18 - wave * 7, 11);
      case OctoMood.searching:
        final c = Offset(160 + wave * 8, 125);
        canvas.drawCircle(c, 22, stroke(ink, 7));
        seg(c.dx + 16, 141, c.dx + 32, 158, ink, 9);
      case OctoMood.empty:
        canvas.drawRect(const Rect.fromLTRB(68, 148, 132, 188),
            fill..color = _dark);
        canvas.drawRect(
            const Rect.fromLTRB(68, 148, 132, 188), stroke(const Color(0xFFFFFFFF), 5));
        seg(68, 148, 52, 134 + wave * 4, ink, 5);
        seg(132, 148, 148, 134 + wave * 4, ink, 5);
      case OctoMood.broken:
        final s = 1 + wave.abs() * 3;
        seg(28 - s, 40, 36 - s, 52, accent, 5);
        seg(24 - s, 66, 38 - s, 66, accent, 5);
        seg(172 + s, 40, 164 + s, 52, accent, 5);
        seg(176 + s, 66, 162 + s, 66, accent, 5);
      case OctoMood.offline:
        void arc(double x, double y, double w) => canvas.drawPath(
            Path()
              ..moveTo(x, y)
              ..quadraticBezierTo(x + w / 2, y - 17, x + w, y),
            stroke(ink, 5));
        arc(140, 22, 50);
        if (wave >= -0.3) arc(150, 35, 30);
        seg(145, 48, 188, 8, accent, 7);
    }
  }

  @override
  bool shouldRepaint(_Painter old) =>
      old.mood != mood || old.accent != accent || old.ink != ink;
}
