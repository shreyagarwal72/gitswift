/// Bring-your-own-key AI providers. Gemini and Anthropic have their own
/// request formats; every other provider speaks OpenAI chat/completions.
enum AiProvider {
  gemini(
    id: 'gemini',
    label: 'Google Gemini',
    keyUrl: 'https://aistudio.google.com/app/apikey',
    baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
    defaultModel: 'gemini-3.5-flash-lite',
    models: ['gemini-3.5-flash-lite', 'gemini-3.6-flash'],
  ),
  openai(
    id: 'openai',
    label: 'OpenAI',
    keyUrl: 'https://platform.openai.com/api-keys',
    baseUrl: 'https://api.openai.com/v1',
    defaultModel: 'gpt-5-mini',
    models: ['gpt-5-mini'],
  ),
  anthropic(
    id: 'anthropic',
    label: 'Anthropic',
    keyUrl: 'https://console.anthropic.com/settings/keys',
    baseUrl: 'https://api.anthropic.com/v1',
    defaultModel: 'claude-haiku-5-5',
    models: ['claude-haiku-5-5', 'claude-sonnet-5-5'],
  ),
  groq(
    id: 'groq',
    label: 'Groq',
    keyUrl: 'https://console.groq.com/keys',
    baseUrl: 'https://api.groq.com/openai/v1',
    defaultModel: 'openai/gpt-oss-120b',
    models: ['openai/gpt-oss-120b', 'qwen/qwen3.6-27b'],
  ),
  openrouter(
    id: 'openrouter',
    label: 'OpenRouter',
    keyUrl: 'https://openrouter.ai/keys',
    baseUrl: 'https://openrouter.ai/api/v1',
    defaultModel: 'openrouter/auto',
    models: ['openrouter/auto'],
  ),
  deepseek(
    id: 'deepseek',
    label: 'DeepSeek',
    keyUrl: 'https://platform.deepseek.com/api_keys',
    baseUrl: 'https://api.deepseek.com/v1',
    defaultModel: 'deepseek-chat',
    models: ['deepseek-chat'],
  ),
  mistral(
    id: 'mistral',
    label: 'Mistral',
    keyUrl: 'https://console.mistral.ai/api-keys',
    baseUrl: 'https://api.mistral.ai/v1',
    defaultModel: 'mistral-small-latest',
    models: ['mistral-small-latest'],
  ),
  custom(
    id: 'custom',
    label: 'Custom (OpenAI-compatible)',
    keyUrl: '',
    baseUrl: '',
    defaultModel: '',
    models: [],
  );

  const AiProvider({
    required this.id,
    required this.label,
    required this.keyUrl,
    required this.baseUrl,
    required this.defaultModel,
    required this.models,
  });

  final String id;
  final String label;
  final String keyUrl;
  final String baseUrl;
  final String defaultModel;
  final List<String> models;

  bool get isCustom => this == custom;

  /// A custom endpoint may be a local or self-hosted server without a key.
  bool get keyRequired => !isCustom;

  static AiProvider fromId(String? id) => AiProvider.values
      .firstWhere((p) => p.id == id, orElse: () => AiProvider.gemini);
}
