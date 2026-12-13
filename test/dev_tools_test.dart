import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/screens/code_search_screen.dart';
import 'package:gitswift/screens/palette.dart';
import 'package:gitswift/services/github_more.dart';
import 'package:gitswift/utils/conflicts.dart';
import 'package:gitswift/utils/word_diff.dart';
import 'package:pinenacl/x25519.dart';

void main() {
  test('wordDiff marks only the changed word', () {
    final (a, b) = wordDiff('int a = 1;', 'int b = 1;');
    expect(a.where((p) => p.changed).map((p) => p.text), ['a']);
    expect(b.where((p) => p.changed).map((p) => p.text), ['b']);
  });

  test('parseConflicts splits ours and theirs', () {
    final c = parseConflicts('x\n<<<<<<< a\n1\n=======\n2\n>>>>>>> b\ny');
    expect(c.length, 3);
    expect(c[1].ours, '1');
    expect(c[1].theirs, '2');
    expect(() => parseConflicts('<<<<<<< a\n1'), throwsFormatException);
  });

  test('codeQuery and directLink', () {
    expect(codeQuery('foo', language: 'dart', repo: 'a/b'),
        'foo language:dart repo:a/b');
    expect(directLink('a/b#4'), 'https://github.com/a/b/issues/4');
    expect(directLink('hello'), isNull);
  });

  test('sealSecret can be opened with the private key', () {
    final key = PrivateKey.generate();
    final sealed = sealSecret(base64.encode(key.publicKey.asTypedList), 'hi');
    final opened = SealedBox(key).decrypt(
        EncryptedMessage.fromList(base64.decode(sealed)));
    expect(utf8.decode(opened), 'hi');
  });
}
