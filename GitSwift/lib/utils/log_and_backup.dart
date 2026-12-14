import 'dart:convert';

final _secrets = RegExp(
    r'gh[pousr]_[A-Za-z0-9]{16,}|github_pat_[A-Za-z0-9_]{20,}'
    r'|(?<=(?:bearer|token|authorization:)\s)[^\s,}]{8,}'
    r'|(?<=[?&](?:token|sig|signature|access_token|code)=)[^&\s]+',
    caseSensitive: false);

/// Removes tokens and signed-URL secrets before anything is stored.
String redact(String text) => text.replaceAll(_secrets, '[redacted]');

String encodeBackup(
        {required bool dark, required bool amoled, required int accent}) =>
    jsonEncode({
      'app': 'gitswift',
      'version': 1,
      'dark': dark,
      'amoled': amoled,
      'accent': accent,
    });

/// Throws [FormatException] unless the text is a complete version 1 backup.
({bool dark, bool amoled, int accent}) decodeBackup(String text) {
  final raw = jsonDecode(text.trim());
  if (raw case {
        'app': 'gitswift',
        'version': 1,
        'dark': bool dark,
        'amoled': bool amoled,
        'accent': int accent,
      }) {
    return (dark: dark, amoled: amoled, accent: accent.clamp(0, 3));
  }
  throw const FormatException('Not a GitSwift settings backup.');
}
