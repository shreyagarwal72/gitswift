import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/ui/readme_view.dart';

void main() {
  group('resolvePictures', () {
    const sample = '''
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="dark.png">
  <source srcset="light.png" media="(prefers-color-scheme: light)">
  <img alt="logo" width="120" src="fallback.png">
</picture>
''';

    test('picks dark source when dark=true', () {
      final out = resolvePictures(sample, true);
      expect(out, contains('src="dark.png"'));
      expect(out, contains('width="120"'));
      expect(out, isNot(contains('<picture>')));
    });

    test('picks light source regardless of attribute order', () {
      final out = resolvePictures(sample, false);
      expect(out, contains('src="light.png"'));
      expect(out, contains('alt="logo"'));
    });

    test('keeps fallback img when no <source> matches', () {
      const noSource = '<picture><img src="fallback.png" alt="x"></picture>';
      final out = resolvePictures(noSource, true);
      expect(out, contains('src="fallback.png"'));
    });
  });

  testWidgets('ReadmeView renders centered image link, table, and task list without overflow at 320px and 2.0x scale',
      (tester) async {
    const md = '''
<p align="center">
  <a href="https://github.com/shreyagarwal72/Spectra">
    <img src="https://example.com/logo.png" width="100" alt="Spectra"/>
  </a>
</p>

| Feature | Status |
| --- | --- |
| Tweaks | Done |

- [x] Material 3
- [ ] More
''';

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2.0),
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              child: ReadmeView(
                markdown: md,
                owner: 'shreyagarwal72',
                repo: 'Spectra',
                branch: 'main',
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}
