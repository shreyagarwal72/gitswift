/// A file split at its git conflict markers. Plain text parts have
/// [theirs] set to null.
typedef Chunk = ({String ours, String? theirs});

List<Chunk> parseConflicts(String content) {
  final out = <Chunk>[];
  var plain = <String>[], ours = <String>[], theirs = <String>[];
  var state = 0; // 0 plain, 1 ours, 2 base (diff3), 3 theirs
  for (final line in content.split('\n')) {
    if (state == 0 && line.startsWith('<<<<<<<')) {
      if (plain.isNotEmpty) out.add((ours: plain.join('\n'), theirs: null));
      plain = [];
      state = 1;
    } else if (state == 1 && line.startsWith('|||||||')) {
      state = 2;
    } else if ((state == 1 || state == 2) && line.startsWith('=======')) {
      state = 3;
    } else if (state == 3 && line.startsWith('>>>>>>>')) {
      out.add((ours: ours.join('\n'), theirs: theirs.join('\n')));
      ours = [];
      theirs = [];
      state = 0;
    } else if (state == 0) {
      plain.add(line);
    } else if (state == 1) {
      ours.add(line);
    } else if (state == 3) {
      theirs.add(line);
    }
  }
  if (state != 0) {
    throw const FormatException('A conflict marker is not closed.');
  }
  if (plain.isNotEmpty) out.add((ours: plain.join('\n'), theirs: null));
  return out;
}
