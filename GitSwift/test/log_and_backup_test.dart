import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/utils/log_and_backup.dart';

void main() {
  test('redacts secrets', () {
    final out = redact('Bearer abcdefgh12345 ghp_abcdefghijklmnop1234 '
        'https://x.test/log?sig=s3cret&a=1');
    expect(out,
        'Bearer [redacted] [redacted] https://x.test/log?sig=[redacted]&a=1');
  });

  test('backup round trip', () {
    final s =
        decodeBackup(encodeBackup(dark: true, amoled: false, accent: 2));
    expect([s.dark, s.amoled, s.accent], [true, false, 2]);
    expect(() => decodeBackup('{}'), throwsFormatException);
  });
}
