import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/ui/code_theme.dart';

double _ratio(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  test('code colours keep 4.5:1 contrast', () {
    for (final c in [CodeColors.light, CodeColors.dark, CodeColors.amoled]) {
      final text = [
        c.plain, c.keyword, c.string, c.number, c.comment, c.type,
        c.addSign, c.delSign,
      ];
      final backgrounds = [
        c.background, c.picked, c.addBg, c.delBg, c.addWord, c.delWord,
      ];
      for (final t in text) {
        for (final b in backgrounds) {
          expect(_ratio(t, b), greaterThanOrEqualTo(4.5), reason: '$t on $b');
        }
      }
      expect(c.addBg, isNot(c.delBg));
    }
  });
}
