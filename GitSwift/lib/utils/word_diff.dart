/// Word level difference between a removed line and the added line that
/// replaced it.
typedef Piece = ({String text, bool changed});

List<String> _words(String s) => [
      for (final m in RegExp(r'\w+|\s+|[^\w\s]').allMatches(s)) m[0]!,
    ];

(List<Piece>, List<Piece>) wordDiff(String before, String after) {
  final a = _words(before), b = _words(after);
  // Very long lines are marked whole, to keep the table small.
  if (a.length * b.length > 40000) {
    return ([(text: before, changed: true)], [(text: after, changed: true)]);
  }
  final t = List.generate(a.length + 1, (_) => List.filled(b.length + 1, 0));
  for (var i = a.length - 1; i >= 0; i--) {
    for (var j = b.length - 1; j >= 0; j--) {
      t[i][j] = a[i] == b[j]
          ? t[i + 1][j + 1] + 1
          : (t[i + 1][j] >= t[i][j + 1] ? t[i + 1][j] : t[i][j + 1]);
    }
  }
  final left = <Piece>[], right = <Piece>[];
  var i = 0, j = 0;
  while (i < a.length || j < b.length) {
    if (i < a.length && j < b.length && a[i] == b[j]) {
      left.add((text: a[i++], changed: false));
      right.add((text: b[j++], changed: false));
    } else if (j >= b.length || (i < a.length && t[i + 1][j] >= t[i][j + 1])) {
      left.add((text: a[i++], changed: true));
    } else {
      right.add((text: b[j++], changed: true));
    }
  }
  return (left, right);
}
