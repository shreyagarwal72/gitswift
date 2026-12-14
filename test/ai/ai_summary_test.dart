import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswift/services/ai_summary_service.dart';
import 'package:gitswift/utils/redact.dart';

class MemKv implements AiKv {
  final Map<String, String> m;
  MemKv([Map<String, String>? init]) : m = {...?init};
  @override
  Future<String?> read(String key) async => m[key];
  @override
  Future<void> write(String key, String value) async => m[key] = value;
  @override
  Future<void> delete(String key) async => m.remove(key);
}

/// Answers every request with [status] and [data], and records the request.
class FakeAdapter implements HttpClientAdapter {
  final int status;
  final Object? data;
  RequestOptions? last;
  FakeAdapter(this.status, this.data);
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<List<int>>? requestStream, Future<void>? cancelFuture) async {
    last = options;
    return ResponseBody.fromString(
      data is String ? data as String : _json(data),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json']
      },
    );
  }

  static String _json(Object? d) => d == null ? '' : jsonEncode(d);
}

AiConfig cfg(AiProvider p, {String key = 'sk-secret-1234', String? model}) =>
    AiConfig(
      provider: p,
      apiKey: key,
      baseUrl: p.isCustom ? 'https://my.host/v1' : p.baseUrl,
      model: model ?? (p.isCustom ? 'm1' : p.defaultModel),
    );

AiSummaryService svcWith(FakeAdapter a, [MemKv? kv]) {
  final dio = Dio()..httpClientAdapter = a;
  return AiSummaryService(dio: dio, kv: kv ?? MemKv());
}

void main() {
  group('buildRequest', () {
    test('gemini sends the key in a header, never the URL', () {
      final r = AiSummaryService.buildRequest(cfg(AiProvider.gemini), 'hi');
      expect(r.url, isNot(contains('sk-secret')));
      expect(r.url, contains(':generateContent'));
      expect(r.headers['x-goog-api-key'], 'sk-secret-1234');
    });

    test('anthropic uses x-api-key and a system prompt', () {
      final r = AiSummaryService.buildRequest(cfg(AiProvider.anthropic), 'hi');
      expect(r.url, endsWith('/messages'));
      expect(r.headers['x-api-key'], 'sk-secret-1234');
      expect(r.headers['anthropic-version'], isNotEmpty);
      expect(r.body['system'], isA<String>());
      expect(r.body['max_tokens'], isA<int>());
    });

    test('openai uses max_completion_tokens, others max_tokens', () {
      final o = AiSummaryService.buildRequest(cfg(AiProvider.openai), 'hi');
      expect(o.body.containsKey('max_completion_tokens'), isTrue);
      expect(o.body.containsKey('max_tokens'), isFalse);
      expect(o.headers['Authorization'], 'Bearer sk-secret-1234');
      final g = AiSummaryService.buildRequest(cfg(AiProvider.groq), 'hi');
      expect(g.body.containsKey('max_tokens'), isTrue);
      expect(g.url, 'https://api.groq.com/openai/v1/chat/completions');
    });

    test('custom without a key sends no Authorization header', () {
      final r =
          AiSummaryService.buildRequest(cfg(AiProvider.custom, key: ''), 'hi');
      expect(r.headers, isEmpty);
      expect(r.url, 'https://my.host/v1/chat/completions');
    });
  });

  group('parseReply', () {
    test('gemini skips thought parts', () {
      final t = AiSummaryService.parseReply(AiProvider.gemini, {
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': 'thinking...', 'thought': true},
                {'text': '- real summary'},
              ]
            }
          }
        ]
      });
      expect(t, '- real summary');
    });

    test('gemini block reason is reported as blocked', () {
      expect(
        () => AiSummaryService.parseReply(AiProvider.gemini, {
          'promptFeedback': {'blockReason': 'SAFETY'}
        }),
        throwsA(isA<AiException>()
            .having((e) => e.kind, 'kind', AiErrorKind.blocked)),
      );
    });

    test('anthropic joins text blocks', () {
      final t = AiSummaryService.parseReply(AiProvider.anthropic, {
        'content': [
          {'type': 'text', 'text': 'a'},
          {'type': 'text', 'text': 'b'},
        ]
      });
      expect(t, 'ab');
    });

    test('openai style reads message content and strips <think>', () {
      final t = AiSummaryService.parseReply(AiProvider.deepseek, {
        'choices': [
          {
            'message': {'content': '<think>hmm</think>\n- point'}
          }
        ]
      });
      expect(t, '- point');
    });

    test('empty replies throw empty', () {
      expect(
        () => AiSummaryService.parseReply(AiProvider.openai, {
          'choices': [
            {
              'message': {'content': ''}
            }
          ]
        }),
        throwsA(isA<AiException>()
            .having((e) => e.kind, 'kind', AiErrorKind.empty)),
      );
    });
  });

  group('errors', () {
    test('status codes map to kinds', () {
      expect(aiErrorFromStatus(401, null).kind, AiErrorKind.auth);
      expect(aiErrorFromStatus(402, null).kind, AiErrorKind.credits);
      expect(aiErrorFromStatus(404, null).kind, AiErrorKind.modelNotFound);
      expect(aiErrorFromStatus(429, null).kind, AiErrorKind.rateLimit);
      expect(aiErrorFromStatus(503, null).kind, AiErrorKind.server);
      expect(aiErrorFromStatus(400, null).kind, AiErrorKind.other);
    });

    test('provider message is extracted and secrets are scrubbed', () {
      final e = aiErrorFromStatus(
        400,
        {
          'error': {'message': 'bad key sk-secret-1234 given'}
        },
        secrets: ['sk-secret-1234'],
      );
      expect(e.message, contains('bad key ***'));
      expect(e.message, isNot(contains('sk-secret')));
    });

    test('scrubSecrets ignores very short secrets', () {
      expect(scrubSecrets('abc', ['a']), 'abc');
    });
  });

  group('clipForAi', () {
    test('keeps short text and cuts long text', () {
      expect(clipForAi('  hi  '), 'hi');
      final long = 'x' * (aiMaxInputChars + 500);
      final out = clipForAi(long);
      expect(out.length, lessThan(long.length));
      expect(out, endsWith('[…truncated]'));
    });
  });

  group('streaming', () {
    test('request asks for a stream', () {
      final g = AiSummaryService.buildStreamRequest(cfg(AiProvider.gemini), 'x');
      expect(g.url, endsWith(':streamGenerateContent?alt=sse'));
      final o = AiSummaryService.buildStreamRequest(cfg(AiProvider.openai), 'x');
      expect(o.body['stream'], isTrue);
    });

    test('reads deltas for each format', () {
      expect(
          AiSummaryService.parseDelta(AiProvider.openai, {
            'choices': [
              {
                'delta': {'content': 'a'}
              }
            ]
          }),
          'a');
      expect(
          AiSummaryService.parseDelta(AiProvider.anthropic, {
            'delta': {'type': 'text_delta', 'text': 'b'}
          }),
          'b');
    });

    test('unclosed thinking stays hidden', () {
      expect(AiSummaryService.visibleText('<think>hmm'), '');
      expect(AiSummaryService.visibleText('<think>h</think>ok'), 'ok');
    });
  });

  group('redaction', () {
    test('removes tokens and quoted secrets, keeps code', () {
      final token = 'ghp_${'a' * 36}';
      final out = buildUserPrompt(
          'issue', 't', 'use $token and password = "hunter2hunter2"');
      expect(out, isNot(contains(token)));
      expect(out, isNot(contains('hunter2')));
      expect(redactSecrets('token = readToken();'), 'token = readToken();');
    });
  });

  group('storage', () {
    test('each provider keeps its own key', () async {
      final s = svcWith(FakeAdapter(200, {}), MemKv());
      await s.saveConfig(cfg(AiProvider.gemini, key: 'gem-key-1111'));
      await s.saveConfig(cfg(AiProvider.openai, key: 'oai-key-2222'));
      expect((await s.getConfigFor(AiProvider.gemini)).apiKey, 'gem-key-1111');
      expect((await s.getConfigFor(AiProvider.openai)).apiKey, 'oai-key-2222');
      expect(await s.activeProvider(), AiProvider.openai);
    });

    test('default model is not stored, a custom one is', () async {
      final kv = MemKv();
      final s = svcWith(FakeAdapter(200, {}), kv);
      await s.saveConfig(cfg(AiProvider.openai));
      expect(kv.m.containsKey('gitswift_ai_model_openai'), isFalse);
      await s.saveConfig(cfg(AiProvider.openai, model: 'gpt-x'));
      expect((await s.getConfigFor(AiProvider.openai)).model, 'gpt-x');
    });

    test('old single key slot moves to the provider it belonged to', () async {
      final kv = MemKv({
        'gitswift_ai_provider': 'openai',
        'gitswift_byok_gemini_key': 'old-key-9999',
        'gitswift_ai_model': 'gpt-4o-mini',
      });
      final s = svcWith(FakeAdapter(200, {}), kv);
      final c = await s.getConfig();
      expect(c.provider, AiProvider.openai);
      expect(c.apiKey, 'old-key-9999');
      expect(c.model, 'gpt-4o-mini');
      expect(kv.m.containsKey('gitswift_byok_gemini_key'), isFalse);
      expect(
          (await s.getConfigFor(AiProvider.gemini)).apiKey, isEmpty);
    });

    test('isConfigured needs a key unless custom', () async {
      final s = svcWith(FakeAdapter(200, {}), MemKv());
      expect(await s.isConfigured(), isFalse);
      await s.saveConfig(cfg(AiProvider.gemini));
      expect(await s.isConfigured(), isTrue);
    });
  });

  group('summarize', () {
    test('returns text, caches it, and fresh skips the cache', () async {
      final a = FakeAdapter(200, {
        'choices': [
          {
            'message': {'content': '- one'}
          }
        ]
      });
      final s = svcWith(a);
      final c = cfg(AiProvider.openai);
      expect(
          await s.summarizeWith(c, kind: 'issue', title: 't', body: 'b'),
          '- one');
      a.last = null;
      await s.summarizeWith(c, kind: 'issue', title: 't', body: 'b');
      expect(a.last, isNull, reason: 'second call came from the cache');
      await s.summarizeWith(c,
          kind: 'issue', title: 't', body: 'b', fresh: true);
      expect(a.last, isNotNull);
    });

    test('missing key throws before any request', () async {
      final a = FakeAdapter(200, {});
      final s = svcWith(a);
      await expectLater(
        s.summarizeWith(cfg(AiProvider.gemini, key: ''),
            kind: 'issue', title: 't', body: 'b'),
        throwsA(isA<AiException>()
            .having((e) => e.kind, 'kind', AiErrorKind.missingKey)),
      );
      expect(a.last, isNull);
    });

    test('http endpoint is refused', () async {
      final s = svcWith(FakeAdapter(200, {}));
      final bad = AiConfig(
          provider: AiProvider.custom,
          apiKey: '',
          baseUrl: 'http://insecure.host/v1',
          model: 'm');
      await expectLater(
        s.summarizeWith(bad, kind: 'issue', title: 't', body: 'b'),
        throwsA(isA<AiException>()
            .having((e) => e.kind, 'kind', AiErrorKind.badEndpoint)),
      );
    });

    test('a 401 becomes an auth error with no key or URL in it', () async {
      final s = svcWith(FakeAdapter(401, {
        'error': {'message': 'nope'}
      }));
      try {
        await s.summarizeWith(cfg(AiProvider.gemini),
            kind: 'issue', title: 't', body: 'b');
        fail('should throw');
      } on AiException catch (e) {
        expect(e.kind, AiErrorKind.auth);
        expect(e.message, isNot(contains('sk-secret')));
        expect(e.message, isNot(contains('http')));
      }
    });
  });
}
