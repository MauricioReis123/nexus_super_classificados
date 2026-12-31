import '../../../config/matriz_plugavel_config.dart';

class AiOrchestratorConfig {
  final bool enabled;
  final String activeProvider;
  final List<String> fallbackProviders;
  final String geminiApiKey;
  final String openaiApiKey;
  final String anthropicApiKey;
  final String groqApiKey;
  final String huggingfaceApiKey;
  final String stabilityApiKey;
  final String elevenlabsApiKey;
  final String customPhpProxyUrl;
  final double defaultTemperature;
  final int maxTokens;
  final bool preferFreeFirst;

  const AiOrchestratorConfig({
    this.enabled = true,
    this.activeProvider = 'gemini',
    this.fallbackProviders = const ['groq', 'huggingface', 'custom_php', 'local_heuristic'],
    this.geminiApiKey = '',
    this.openaiApiKey = '',
    this.anthropicApiKey = '',
    this.groqApiKey = '',
    this.huggingfaceApiKey = '',
    this.stabilityApiKey = '',
    this.elevenlabsApiKey = '',
    this.customPhpProxyUrl = '',
    this.defaultTemperature = 0.4,
    this.maxTokens = 1024,
    this.preferFreeFirst = true,
  });

  factory AiOrchestratorConfig.fromMatriz(MatrizPlugavelConfig config) {
    final mod = config.modules['ai_orchestrator_module'];
    final enabled = mod?.enabled ?? true;

    String cred(String key, [String def = '']) {
      final v = (mod?.credentials[key] ?? '').trim();
      return v.isEmpty ? def : v;
    }

    final rawFallbacks = cred(
      'fallback_providers',
      'groq,huggingface,openai,anthropic,custom_php,local_heuristic',
    );
    final fallbacks = rawFallbacks
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    return AiOrchestratorConfig(
      enabled: enabled,
      activeProvider: cred('active_provider', 'gemini'),
      fallbackProviders: fallbacks.isEmpty
          ? const ['groq', 'huggingface', 'custom_php', 'local_heuristic']
          : fallbacks,
      geminiApiKey: cred('gemini_api_key'),
      openaiApiKey: cred('openai_api_key'),
      anthropicApiKey: cred('anthropic_api_key'),
      groqApiKey: cred('groq_api_key'),
      huggingfaceApiKey: cred('huggingface_api_key'),
      stabilityApiKey: cred('stability_api_key'),
      elevenlabsApiKey: cred('elevenlabs_api_key'),
      customPhpProxyUrl: cred('custom_php_proxy_url'),
      defaultTemperature:
          (double.tryParse(cred('default_temperature', '0.4')) ?? 0.4).clamp(0.0, 1.5),
      maxTokens: (int.tryParse(cred('max_tokens', '1024')) ?? 1024).clamp(64, 8192),
      preferFreeFirst: cred('prefer_free_first', 'true').toLowerCase() != 'false',
    );
  }
}
