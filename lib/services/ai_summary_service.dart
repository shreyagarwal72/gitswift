import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// BYOK (Bring Your Own Key) AI summary service using Gemini's REST API.
class AiSummaryService {
  AiSummaryService._();
  static final instance = AiSummaryService._();

  static const _storage = FlutterSecureStorage();
  static const _prefKey = 'gitswift_byok_gemini_key';

  Future<String?> getApiKey() async {
    final key = (await _storage.read(key: _prefKey))?.trim();
    return (key == null || key.isEmpty) ? null : key;
  }

  Future<void> setApiKey(String key) async {
    final trimmed = key.trim();
    if (trimmed.isEmpty) {
      await _storage.delete(key: _prefKey);
    } else {
      await _storage.write(key: _prefKey, value: trimmed);
    }
  }

  Future<String> summarize({
    required String kind,
    required String title,
    required String body,
  }) async {
    final key = await getApiKey();
    if (key == null) {
      throw StateError(
          'No AI API key configured. Add your Gemini API key in Profile.');
    }
    final dio = Dio();
    final res = await dio.post(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$key',
      data: {
        'contents': [
          {
            'parts': [
              {
                'text':
                    'Summarize this GitHub $kind concisely in 3-5 bullet points:\n\nTitle: $title\n\n$body'
              }
            ]
          }
        ],
      },
    );
    final candidates = res.data?['candidates'] as List?;
    final text =
        candidates?.firstOrNull?['content']?['parts']?.firstOrNull?['text'];
    return (text ?? 'No summary returned.').toString().trim();
  }
}
