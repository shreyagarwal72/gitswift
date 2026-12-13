import 'package:flutter/material.dart';
import 'tokens.dart';

/// GitSwift icon set. Every glyph is a 24x24 stroked path drawn in code, so
/// there is no icon font and no Material [Icons] dependency.
///
/// Two modes:
///  * `GsIcon(GsGlyph.repo)` is duotone: ink strokes plus orange accent parts
///    (the style used in the design sheet).
///  * `GsIcon(GsGlyph.repo, color: c)` is a single colour, for muted, danger
///    or status uses. Pass `accent:` as well to keep two colours.
enum GsGlyph {
  repo,
  branch,
  pr,
  merge,
  star,
  bell,
  issue,
  file,
  folder,
  commit,
  release,
  back,
  chevronDown,
  search,
  add,
  close,
  check,
  checkAll,
  edit,
  trash,
  copy,
  undo,
  redo,
  eye,
  code,
  more,
  upload,
  refresh,
  external,
  northEast,
  arrowUp,
  home,
  person,
  moon,
  logout,
  userAdd,
  switchAccount,
  apps,
  work,
  gist,
  error,
  checkCircle,
  cancel,
  timer,
  key,
  noteAdd,
  addComment,
  list,
  filter,
}

abstract class _El {
  final bool accent;
  const _El(this.accent);
}

class _P extends _El {
  final String d;
  const _P(this.d, {bool accent = false}) : super(accent);
}

class _C extends _El {
  final double cx, cy, r;
  final bool fill;
  const _C(this.cx, this.cy, this.r, {bool accent = false, this.fill = false})
      : super(accent);
}

class GsIcon extends StatelessWidget {
  final GsGlyph glyph;
  final double size;
  final Color? color;
  final Color? accent;
  const GsIcon(this.glyph, {super.key, this.size = 22, this.color, this.accent});

  @override
  Widget build(BuildContext context) {
    final ink = color ?? Gs.of(context).text;
    final acc = accent ?? (color == null ? Gs.accent : ink);
    return Semantics(
      excludeSemantics: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: _GlyphPainter(glyph, ink, acc),
      ),
    );
  }
}

final _pathCache = <String, Path>{};
final _token = RegExp(r'[MLHVQCZ]|-?\d*\.?\d+');
final _isCmd = RegExp(r'[A-Z]');

/// Parses the absolute SVG path commands used by the glyph table
/// (M L H V Q C Z).
Path _parse(String d) => _pathCache.putIfAbsent(d, () {
      final t = _token.allMatches(d).map((m) => m.group(0)!).toList();
      final p = Path();
      var i = 0;
      var x = 0.0, y = 0.0;
      var cmd = 'M';
      double n() => double.parse(t[i++]);
      while (i < t.length) {
        if (_isCmd.hasMatch(t[i])) cmd = t[i++];
        switch (cmd) {
          case 'M':
            x = n();
            y = n();
            p.moveTo(x, y);
            cmd = 'L';
          case 'L':
            x = n();
            y = n();
            p.lineTo(x, y);
          case 'H':
            x = n();
            p.lineTo(x, y);
          case 'V':
            y = n();
            p.lineTo(x, y);
          case 'Q':
            final cx = n(), cy = n();
            x = n();
            y = n();
            p.quadraticBezierTo(cx, cy, x, y);
          case 'C':
            final x1 = n(), y1 = n(), x2 = n(), y2 = n();
            x = n();
            y = n();
            p.cubicTo(x1, y1, x2, y2, x, y);
          default:
            p.close();
            cmd = 'M';
        }
      }
      return p;
    });

class _GlyphPainter extends CustomPainter {
  final GsGlyph glyph;
  final Color ink;
  final Color accent;
  _GlyphPainter(this.glyph, this.ink, this.accent);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..style = PaintingStyle.fill;
    for (final e in _glyphs[glyph]!) {
      final c = e.accent ? accent : ink;
      if (e is _P) {
        canvas.drawPath(_parse(e.d), stroke..color = c);
      } else if (e is _C) {
        canvas.drawCircle(Offset(e.cx, e.cy), e.r,
            e.fill ? (fill..color = c) : (stroke..color = c));
      }
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.ink != ink || old.accent != accent;
}

const _glyphs = <GsGlyph, List<_El>>{
  GsGlyph.repo: [
    _P('M3.5 7.5 Q3.5 5.5 5.5 5.5 H9.5 L11.5 8 H18.5 Q20.5 8 20.5 10 V17.5 Q20.5 19.5 18.5 19.5 H5.5 Q3.5 19.5 3.5 17.5 Z'),
    _P('M10.2 11.6 L8.4 13.6 L10.2 15.6', accent: true),
    _P('M13.8 11.6 L15.6 13.6 L13.8 15.6', accent: true),
  ],
  GsGlyph.branch: [
    _C(6.5, 5.5, 2),
    _C(6.5, 18.5, 2),
    _C(17.5, 6.5, 2, accent: true),
    _P('M6.5 7.5 V16.5'),
    _P('M17.5 8.5 Q17.5 12.5 6.5 13.5'),
  ],
  GsGlyph.pr: [
    _C(6, 5.5, 2),
    _C(6, 18.5, 2),
    _C(18, 18.5, 2, accent: true),
    _P('M6 7.5 V16.5'),
    _P('M18 16.5 V9.5 Q18 7 15.5 7 H11'),
    _P('M13.5 4.5 L11 7 L13.5 9.5'),
  ],
  GsGlyph.merge: [
    _C(6, 5.5, 2),
    _C(6, 18.5, 2),
    _C(18, 12, 2, accent: true),
    _P('M6 7.5 V16.5'),
    _P('M6 12 H16'),
  ],
  GsGlyph.star: [
    _P('M11.00 2.90 L13.17 8.51 L19.18 8.84 L14.52 12.64 L16.05 18.46 L11.00 15.20 L5.95 18.46 L7.48 12.64 L2.82 8.84 L8.83 8.51 Z'),
    _P('M18.00 14.60 L18.88 16.79 L21.23 16.95 L19.43 18.46 L20.00 20.75 L18.00 19.50 L16.00 20.75 L16.57 18.46 L14.77 16.95 L17.12 16.79 Z', accent: true),
  ],
  GsGlyph.bell: [
    _P('M5.5 17.5 H18.5 Q16.5 15.5 16.5 11 Q16.5 6.5 12 6.5 Q7.5 6.5 7.5 11 Q7.5 15.5 5.5 17.5 Z'),
    _P('M10 20.5 H14'),
    _C(18, 5.5, 2.3, accent: true, fill: true),
  ],
  GsGlyph.issue: [
    _C(12, 12, 8.5),
    _C(12, 12, 1.8, accent: true, fill: true),
  ],
  GsGlyph.file: [
    _P('M6 3.5 H13.5 L18 8 V20.5 H6 Z'),
    _P('M13.5 3.5 V8 H18'),
  ],
  GsGlyph.folder: [
    _P('M3.5 7.5 Q3.5 5.5 5.5 5.5 H9.5 L11.5 8 H18.5 Q20.5 8 20.5 10 V17.5 Q20.5 19.5 18.5 19.5 H5.5 Q3.5 19.5 3.5 17.5 Z'),
  ],
  GsGlyph.commit: [
    _C(12, 12, 3.6),
    _P('M2.5 12 H8.4'),
    _P('M15.6 12 H21.5'),
  ],
  GsGlyph.release: [
    _P('M3.5 12 L12 3.5 H20.5 V12 L12 20.5 Z'),
    _C(16, 8, 1.5, accent: true, fill: true),
  ],
  GsGlyph.back: [
    _P('M19 12 H5'),
    _P('M11 6 L5 12 L11 18'),
  ],
  GsGlyph.chevronDown: [
    _P('M6 9.5 L12 15.5 L18 9.5'),
  ],
  GsGlyph.search: [
    _C(11, 11, 6.5),
    _P('M16 16 L20.5 20.5', accent: true),
  ],
  GsGlyph.add: [
    _P('M12 5 V19'),
    _P('M5 12 H19'),
  ],
  GsGlyph.close: [
    _P('M6 6 L18 18'),
    _P('M18 6 L6 18'),
  ],
  GsGlyph.check: [
    _P('M5 12.5 L10 17.5 L19 7'),
  ],
  GsGlyph.checkAll: [
    _P('M2.5 12.5 L7 17 L15 8'),
    _P('M12 15.5 L13.5 17 L21.5 8'),
  ],
  GsGlyph.edit: [
    _P('M4 20 L4.8 16 L16.5 4.3 Q17.5 3.3 18.7 4.3 L19.7 5.3 Q20.7 6.5 19.7 7.5 L8 19.2 Z'),
    _P('M14.5 6.5 L17.5 9.5', accent: true),
  ],
  GsGlyph.trash: [
    _P('M5 7 H19'),
    _P('M10 4 H14 L14.5 7'),
    _P('M6.5 7 L7.5 19.5 Q7.6 20.5 8.7 20.5 H15.3 Q16.4 20.5 16.5 19.5 L17.5 7'),
    _P('M10 11 V16', accent: true),
    _P('M14 11 V16', accent: true),
  ],
  GsGlyph.copy: [
    _P('M10.5 8.5 H17.5 Q19.5 8.5 19.5 10.5 V17.5 Q19.5 19.5 17.5 19.5 H10.5 Q8.5 19.5 8.5 17.5 V10.5 Q8.5 8.5 10.5 8.5 Z'),
    _P('M15.5 8.5 V6.5 Q15.5 4.5 13.5 4.5 H6.5 Q4.5 4.5 4.5 6.5 V13.5 Q4.5 15.5 6.5 15.5 H8.5'),
  ],
  GsGlyph.undo: [
    _P('M9 6 L4.5 10.5 L9 15'),
    _P('M4.5 10.5 H14 Q19.5 10.5 19.5 15.5 Q19.5 19 15.5 19 H11'),
  ],
  GsGlyph.redo: [
    _P('M15 6 L19.5 10.5 L15 15'),
    _P('M19.5 10.5 H10 Q4.5 10.5 4.5 15.5 Q4.5 19 8.5 19 H13'),
  ],
  GsGlyph.eye: [
    _P('M2.5 12 Q7 5.5 12 5.5 Q17 5.5 21.5 12 Q17 18.5 12 18.5 Q7 18.5 2.5 12 Z'),
    _C(12, 12, 2.8, accent: true),
  ],
  GsGlyph.code: [
    _P('M8.5 7 L3.5 12 L8.5 17'),
    _P('M15.5 7 L20.5 12 L15.5 17', accent: true),
  ],
  GsGlyph.more: [
    _C(12, 5.5, 1.6, fill: true),
    _C(12, 12, 1.6, fill: true),
    _C(12, 18.5, 1.6, fill: true),
  ],
  GsGlyph.upload: [
    _P('M12 16 V4.5', accent: true),
    _P('M7.5 9 L12 4.5 L16.5 9', accent: true),
    _P('M5 15 V18 Q5 19.5 6.5 19.5 H17.5 Q19 19.5 19 18 V15'),
  ],
  GsGlyph.refresh: [
    _P('M19 11 Q18 5.5 12 5.5 Q7.5 5.5 5.5 9'),
    _P('M5 5 V9.5 H9.5'),
    _P('M5 13 Q6 18.5 12 18.5 Q16.5 18.5 18.5 15'),
    _P('M19 19 V14.5 H14.5'),
  ],
  GsGlyph.external: [
    _P('M14 4.5 H19.5 V10', accent: true),
    _P('M19.5 4.5 L11 13', accent: true),
    _P('M17.5 14 V17.5 Q17.5 19.5 15.5 19.5 H6.5 Q4.5 19.5 4.5 17.5 V8.5 Q4.5 6.5 6.5 6.5 H10'),
  ],
  GsGlyph.northEast: [
    _P('M7 17 L17 7'),
    _P('M9 7 H17 V15'),
  ],
  GsGlyph.arrowUp: [
    _P('M12 19 V5'),
    _P('M6 11 L12 5 L18 11'),
  ],
  GsGlyph.home: [
    _P('M4 11 L12 4.5 L20 11 V18.5 Q20 20 18.5 20 H5.5 Q4 20 4 18.5 Z'),
    _P('M10 20 V14.5 H14 V20', accent: true),
  ],
  GsGlyph.person: [
    _C(12, 8.5, 3.8),
    _P('M5 20 Q5 14.5 12 14.5 Q19 14.5 19 20'),
  ],
  GsGlyph.moon: [
    _P('M19.5 14.5 Q17.5 15.5 15.5 15.5 Q9.5 15.5 9.5 9 Q9.5 6.5 10.5 4.5 Q4.5 6 4.5 12 Q4.5 19.5 12 19.5 Q17.5 19.5 19.5 14.5 Z'),
  ],
  GsGlyph.logout: [
    _P('M10 4.5 H6.5 Q4.5 4.5 4.5 6.5 V17.5 Q4.5 19.5 6.5 19.5 H10'),
    _P('M9.5 12 H20', accent: true),
    _P('M16 8 L20 12 L16 16', accent: true),
  ],
  GsGlyph.userAdd: [
    _C(10, 8.5, 3.5),
    _P('M3.5 19.5 Q3.5 14.5 10 14.5 Q12.5 14.5 14 15.3'),
    _P('M18.5 13.5 V19.5', accent: true),
    _P('M15.5 16.5 H21.5', accent: true),
  ],
  GsGlyph.switchAccount: [
    _P('M4 8 H19'),
    _P('M15.5 4.5 L19 8 L15.5 11.5'),
    _P('M20 16 H5', accent: true),
    _P('M8.5 12.5 L5 16 L8.5 19.5', accent: true),
  ],
  GsGlyph.list: [
    _P('M9 6.5 H19.5'),
    _P('M9 12 H19.5', accent: true),
    _P('M9 17.5 H19.5'),
    _C(5, 6.5, 1.1, fill: true),
    _C(5, 12, 1.1, accent: true, fill: true),
    _C(5, 17.5, 1.1, fill: true),
  ],
  GsGlyph.filter: [
    _P('M4 7 H20'),
    _P('M7 12 H17', accent: true),
    _P('M10 17 H14'),
  ],
  GsGlyph.apps: [
    _P('M6.1 4.5 H8.9 Q10.5 4.5 10.5 6.1 V8.9 Q10.5 10.5 8.9 10.5 H6.1 Q4.5 10.5 4.5 8.9 V6.1 Q4.5 4.5 6.1 4.5 Z'),
    _P('M15.1 4.5 H17.9 Q19.5 4.5 19.5 6.1 V8.9 Q19.5 10.5 17.9 10.5 H15.1 Q13.5 10.5 13.5 8.9 V6.1 Q13.5 4.5 15.1 4.5 Z', accent: true),
    _P('M6.1 13.5 H8.9 Q10.5 13.5 10.5 15.1 V17.9 Q10.5 19.5 8.9 19.5 H6.1 Q4.5 19.5 4.5 17.9 V15.1 Q4.5 13.5 6.1 13.5 Z'),
    _P('M15.1 13.5 H17.9 Q19.5 13.5 19.5 15.1 V17.9 Q19.5 19.5 17.9 19.5 H15.1 Q13.5 19.5 13.5 17.9 V15.1 Q13.5 13.5 15.1 13.5 Z'),
  ],
  GsGlyph.work: [
    _P('M5.8 8 H18.2 Q20 8 20 9.8 V17.2 Q20 19 18.2 19 H5.8 Q4 19 4 17.2 V9.8 Q4 8 5.8 8 Z'),
    _P('M9 8 V6.5 Q9 5 10.5 5 H13.5 Q15 5 15 6.5 V8'),
    _P('M4 13 H20', accent: true),
  ],
  GsGlyph.gist: [
    _P('M7 4.5 H17 Q19 4.5 19 6.5 V17.5 Q19 19.5 17 19.5 H7 Q5 19.5 5 17.5 V6.5 Q5 4.5 7 4.5 Z'),
    _P('M9 9.5 H15', accent: true),
    _P('M9 13 H13', accent: true),
  ],
  GsGlyph.error: [
    _C(12, 12, 8.5),
    _P('M12 7.5 V12.5', accent: true),
    _C(12, 16.2, 1, accent: true, fill: true),
  ],
  GsGlyph.checkCircle: [
    _C(12, 12, 8.5),
    _P('M8.5 12.3 L11 14.8 L15.8 9.5', accent: true),
  ],
  GsGlyph.cancel: [
    _C(12, 12, 8.5),
    _P('M9.5 9.5 L14.5 14.5', accent: true),
    _P('M14.5 9.5 L9.5 14.5', accent: true),
  ],
  GsGlyph.timer: [
    _C(12, 12, 8.5),
    _P('M12 7.5 V12 L15 14', accent: true),
  ],
  GsGlyph.key: [
    _C(8, 12, 3.6),
    _P('M11.6 12 H21', accent: true),
    _P('M17.5 12 V15.5', accent: true),
    _P('M20.5 12 V14.5', accent: true),
  ],
  GsGlyph.noteAdd: [
    _P('M6 3.5 H13.5 L18 8 V20.5 H6 Z'),
    _P('M13.5 3.5 V8 H18'),
    _P('M12 11.5 V17', accent: true),
    _P('M9.3 14.3 H14.7', accent: true),
  ],
  GsGlyph.addComment: [
    _P('M5.5 5 H18.5 Q20 5 20 6.5 V14.5 Q20 16 18.5 16 H11 L7 19.5 V16 H5.5 Q4 16 4 14.5 V6.5 Q4 5 5.5 5 Z'),
    _P('M12 8 V13', accent: true),
    _P('M9.5 10.5 H14.5', accent: true),
  ],
};
