import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/services/alerts_service.dart';

void main() {
  test('payload carries thread and page', () {
    final p = readAlertPayload(alertPayload({
      'id': '42',
      'repository': {'full_name': 'a/b', 'html_url': 'https://github.com/a/b'},
      'subject': {'url': 'https://api.github.com/repos/a/b/issues/3'},
    }));
    expect(p.thread, '42');
    expect(p.url, 'https://github.com/a/b/issues/3');
  });

  test('an older plain thread id still works', () {
    final p = readAlertPayload('12345');
    expect(p.thread, '12345');
    expect(p.url, isNull);
    expect(readAlertPayload(null).thread, isNull);
  });
}
