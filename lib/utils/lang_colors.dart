import 'package:flutter/material.dart';

Color colorForLanguage(String language) {
  return switch (language.toLowerCase()) {
    'dart' => const Color(0xFF00B4AB),
    'rust' => const Color(0xFFDEA584),
    'kotlin' => const Color(0xFFA97BFF),
    'typescript' => const Color(0xFF3178C6),
    'javascript' => const Color(0xFFF1E05A),
    'python' => const Color(0xFF3572A5),
    'java' => const Color(0xFFB07219),
    'swift' => const Color(0xFFF05138),
    'go' => const Color(0xFF00ADD8),
    _ => const Color(0xFFFF6B00),
  };
}
