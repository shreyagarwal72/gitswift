/// Pure-Dart version comparison & update verdict logic.
class VersionMath {
  static String normalize(String tag) {
    var s = tag.trim();
    if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
    final plusIdx = s.indexOf('+');
    if (plusIdx != -1) s = s.substring(0, plusIdx);
    return s;
  }

  static int compare(String a, String b) {
    final na = normalize(a).split('-');
    final nb = normalize(b).split('-');

    final partsA = na[0].split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final partsB = nb[0].split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final len = partsA.length > partsB.length ? partsA.length : partsB.length;

    for (var i = 0; i < len; i++) {
      final va = i < partsA.length ? partsA[i] : 0;
      final vb = i < partsB.length ? partsB[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }

    // Stable (no pre-release) > pre-release
    if (na.length == 1 && nb.length > 1) return 1;
    if (na.length > 1 && nb.length == 1) return -1;
    if (na.length > 1 && nb.length > 1) return na[1].compareTo(nb[1]);
    return 0;
  }

  static bool isUpdate(String installed, String candidate) =>
      compare(candidate, installed) > 0;

  static bool isDowngrade(String installed, String candidate) =>
      compare(candidate, installed) < 0;
}
