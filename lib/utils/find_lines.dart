/// Indexes of lines containing [query], ignoring case.
List<int> findLines(List<String> lines, String query) {
  final q = query.toLowerCase();
  if (q.isEmpty) return const [];
  return [
    for (var i = 0; i < lines.length; i++)
      if (lines[i].toLowerCase().contains(q)) i,
  ];
}
