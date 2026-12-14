import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum AiProvider { gemini, openai, anthropic, custom }

class AiConfig {
  final AiProvider provider;
  final String apiKey;
  final String baseUrl;
  final String model;

  const AiConfig({
    required this.provider,
    required this.apiKey,
    required this.baseUrl,
    required this.model,
  });

  static String defaultBaseUrl(AiProvider p) => switch (p) {
        AiProvider.gemini => 'https://generativelanguage.googleapis.com/v1beta',
        AiProvider.openai => 'https://api.openai.com/v1',
        AiProvider.anthropic => 'https://api.anthropic.com/v1',
        AiProvider.custom => 'https://api.openai.com/v1',
      };

  static String defaultModel(AiProvider p) => switch (p) {
        AiProvider.gemini => 'gemini-2.5-flash',
        AiProvider.openai => 'gpt-4o-mini',
        AiProvider.anthropic => 'claude-3-5-haiku-latest',
        AiProvider.custom => 'gpt-4o-mini',
      };
}

/// BYOK AI summary service supporting Gemini, OpenAI, Anthropic, and custom
/// OpenAI-compatible endpoints with custom model selection.
class AiSummaryService {
  AiSummaryService._();
  static final instance = AiSummaryService._();

  static const _storage = FlutterSecureStorage();
  static const _kProvider = 'gitswift_ai_provider';
  static const _kKey = 'gitswift_byok_gemini_key';
  static const _kBaseUrl = 'gitswift_ai_base_url';
  static const _kModel = 'gitswift_ai_model';

  Future<AiConfig> getConfig() async {
    final pName = await _storage.read(key: _kProvider);
    final provider = AiProvider.values.firstWhere(
      (e) => e.name == pName,
      orElse: () => AiProvider.gemini,
    );
    final apiKey = (await _storage.read(key: _kKey) ?? '').trim();
    final baseUrl = (await _storage.read(key: _kBaseUrl) ?? '').trim();
    final model = (await _storage.read(key: _kModel) ?? '').trim();
    return AiConfig(
      provider: provider,
      apiKey: apiKey,
      baseUrl: baseUrl.isEmpty ? AiConfig.defaultBaseUrl(provider) : baseUrl,
      model: model.isEmpty ? AiConfig.defaultModel(provider) : model,
    );
  }

  Future<void> saveConfig(AiConfig cfg) async {
    await _storage.write(key: _kProvider, value: cfg.provider.name);
    if (cfg.apiKey.trim().isEmpty) {
      await _storage.delete(key: _kKey);
    } else {
      await _storage.write(key: _kKey, value: cfg.apiKey.trim());
    }
    if (cfg.baseUrl.trim().isEmpty) {
      await _storage.delete(key: _kBaseUrl);
    } else {
      await _storage.write(key: _kBaseUrl, value: cfg.baseUrl.trim());
    }
    if (cfg.model.trim().isEmpty) {
      await _storage.delete(key: _kModel);
    } else {
      await _storage.write(key: _kModel, value: cfg.model.trim());
    }
  }

  Future<String> summarize({
    required String kind,
    required String title,
    required String body,
  }) async {
    final cfg = await getConfig();
    if (cfg.apiKey.isEmpty && cfg.provider != AiProvider.custom) {
      throw StateError(
          'No AI API key configured. Set your AI provider & key in Profile.');
    }
    final prompt =
        'Summarize this GitHub $kind concisely in 3-5 bullet points:\n\nTitle: $title\n\n$body';
    final base = cfg.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final dio = Dio();

    switch (cfg.provider) {
      case AiProvider.gemini:
        final res = await dio.post(
          '$base/models/${cfg.model}:generateContent?key=${cfg.apiKey}',
          data: {
            'contents': [
              {
                'parts': [
                  {'text': prompt}
                ]
              }
            ],
          },
        );
        final candidates = res.data?['candidates'] as List?;
        final text = candidates?.firstOrNull?['content']?['parts']?.firstOrNull?['text'];
        return (text ?? 'No summary returned.').toString().trim();

      case AiProvider.anthropic:
        final res = await dio.post(
          '$base/messages',
          options: Options(headers: {
            'x-api-key': cfg.apiKey,
            'anthropic-version': '2023-06-01',
          }),
          data: {
            'model': cfg.model,
            'max_tokens': 512,
            'messages': [
              {'role': 'user', 'content': prompt}
            ],
          },
        );
        final content = res.data?['content'] as List?;
        final text = content?.firstOrNull?['text'];
        return (text ?? 'No summary returned.').toString().trim();

      case AiProvider.openai:
      case AiProvider.custom:
        final res = await dio.post(
          '$base/chat/completions',
          options: Options(headers: {
            if (cfg.apiKey.isNotEmpty) 'Authorization': 'Bearer ${cfg.apiKey}',
          }),
          data: {
            'model': cfg.model,
            'messages': [
              {'role': 'user', 'content': prompt}
            ],
          },
        );
        final choices = res.data?['choices'] as List?;
        final text = choices?.firstOrNull?['message']?['content'];
        return (text ?? 'No summary returned.').toString().trim();
    }
  }
}
