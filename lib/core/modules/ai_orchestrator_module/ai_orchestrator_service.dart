import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'ai_orchestrator_config.dart';
import 'ai_orchestrator_contract.dart';

/// Orquestrador Plugável Unificado de IAs (Bloco B).
/// Suporta provedores gratuitos e pagos (Gemini, OpenAI, Anthropic, Groq,
/// HuggingFace, Stability/Suno/ElevenLabs, Proxy PHP customizado) com
/// cadeia automática de fallback e resumo heurístico local offline.
class AiOrchestratorService extends ChangeNotifier implements AiOrchestratorContract {
  static const MatrizModuleDescriptor _descriptor = MatrizModuleDescriptor(
    moduleId: 'ai_orchestrator_module',
    blockCode: 'B',
    category: MatrizCoreCategories.blockBMultimediaAi,
    displayName: 'Orquestrador Plugável de IAs (Gratuitas & Pagas) (Bloco B)',
    description:
        'Unifica Gemini, OpenAI, Anthropic, Groq, HuggingFace, áudio/música e Proxy PHP com fallback automático.',
    requiredCapabilities: [
      'multi_provider_ai',
      'auto_fallback',
      'vision_text_summary_classification',
    ],
    defaultCredentialsSchema: {
      'active_provider': 'gemini',
      'fallback_providers': 'groq,huggingface,openai,anthropic,custom_php,local_heuristic',
      'gemini_api_key': '',
      'openai_api_key': '',
      'anthropic_api_key': '',
      'groq_api_key': '',
      'huggingface_api_key': '',
      'stability_api_key': '',
      'elevenlabs_api_key': '',
      'custom_php_proxy_url': '',
      'default_temperature': '0.4',
      'max_tokens': '1024',
      'prefer_free_first': 'true',
    },
  );

  AiOrchestratorConfig _cfg = const AiOrchestratorConfig();
  bool _initialized = false;
  String _activeProviderId = 'gemini';
  final List<AiOrchestratorResponse> _recentResponses = [];

  @override
  MatrizModuleDescriptor get descriptor => _descriptor;

  @override
  bool get isEnabled => _cfg.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  String get activeProviderId => _activeProviderId;

  @override
  List<AiOrchestratorResponse> get recentResponses => List.unmodifiable(_recentResponses);

  @override
  List<AiProviderSpec> get availableProviders => [
        AiProviderSpec(
          providerId: 'gemini',
          displayName: 'Google Gemini',
          tier: AiProviderTier.free,
          defaultModel: 'gemini-2.5-flash',
          isConfigured: _cfg.geminiApiKey.isNotEmpty,
        ),
        AiProviderSpec(
          providerId: 'groq',
          displayName: 'Groq (Llama / Mixtral)',
          tier: AiProviderTier.free,
          defaultModel: 'llama-3.3-70b-versatile',
          isConfigured: _cfg.groqApiKey.isNotEmpty,
        ),
        AiProviderSpec(
          providerId: 'huggingface',
          displayName: 'HuggingFace Inference',
          tier: AiProviderTier.free,
          defaultModel: 'mistralai/Mistral-7B-Instruct-v0.3',
          isConfigured: _cfg.huggingfaceApiKey.isNotEmpty,
        ),
        AiProviderSpec(
          providerId: 'openai',
          displayName: 'OpenAI GPT',
          tier: AiProviderTier.paid,
          defaultModel: 'gpt-4o-mini',
          isConfigured: _cfg.openaiApiKey.isNotEmpty,
        ),
        AiProviderSpec(
          providerId: 'anthropic',
          displayName: 'Anthropic Claude',
          tier: AiProviderTier.paid,
          defaultModel: 'claude-3-5-sonnet-latest',
          isConfigured: _cfg.anthropicApiKey.isNotEmpty,
        ),
        AiProviderSpec(
          providerId: 'custom_php',
          displayName: 'Proxy Seguro PHP / Local',
          tier: AiProviderTier.selfHosted,
          defaultModel: 'matriz-php-gateway',
          isConfigured: _cfg.customPhpProxyUrl.isNotEmpty,
        ),
        const AiProviderSpec(
          providerId: 'local_heuristic',
          displayName: 'Motor Heurístico Offline',
          tier: AiProviderTier.free,
          defaultModel: 'matriz-local-rules-v1',
          isConfigured: true,
        ),
      ];

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _cfg = AiOrchestratorConfig.fromMatriz(config);
    _activeProviderId = _cfg.activeProvider;
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    _cfg = AiOrchestratorConfig.fromMatriz(config);
    _activeProviderId = _cfg.activeProvider;
    notifyListeners();
  }

  @override
  Future<MatrizModuleHealth> checkHealth() async {
    final configuredCount = availableProviders.where((p) => p.isConfigured).length;
    return MatrizModuleHealth(
      moduleId: _descriptor.moduleId,
      enabled: isEnabled,
      initialized: _initialized,
      status: !isEnabled ? 'disabled' : 'ready',
      message: isEnabled
          ? 'Provedor primário: $_activeProviderId ($configuredCount provedor(es) prontos)'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'active_provider': _activeProviderId,
        'configured_providers': configuredCount,
        'prefer_free_first': _cfg.preferFreeFirst,
      },
    );
  }

  @override
  void setActiveProvider(String providerId) {
    _activeProviderId = providerId.trim();
    notifyListeners();
  }

  String _effectiveSystemPrompt(AiPromptRequest req) {
    if (req.systemInstruction.trim().isNotEmpty) return req.systemInstruction.trim();
    switch (req.mode) {
      case AiTaskMode.financialSummary:
        return 'Você é um analista financeiro objetivo. Resuma receitas, custos, margens e alertas em tópicos curtos.';
      case AiTaskMode.classification:
        return 'Classifique o registro informado retornando categoria, prioridade e próxima ação recomendada.';
      case AiTaskMode.visionOcr:
        return 'Extraia texto estruturado, valores e datas de documentos/imagens.';
      case AiTaskMode.musicPrompt:
        return 'Crie estrutura musical (BPM, tonalidade, acordes e progressão ABC/MIDI) compatível com partituras.';
      case AiTaskMode.creativeCopy:
        return 'Gere comunicação comercial clara, direta e neutra adaptável a qualquer segmento.';
      case AiTaskMode.codeHelper:
        return 'Forneça resposta técnica direta, modular e verificável.';
      case AiTaskMode.chat:
      case AiTaskMode.textGeneration:
        return 'Assistente operacional genérico da Projeto Matriz. Responda com clareza em português.';
    }
  }

  @override
  Future<AiOrchestratorResponse> execute(AiPromptRequest request) async {
    final sw = Stopwatch()..start();
    if (!isEnabled) {
      return const AiOrchestratorResponse(
        success: false,
        providerUsed: 'none',
        modelUsed: 'none',
        content: '',
        latencyMs: 0,
        error: 'Módulo Orquestrador de IAs desplugado.',
      );
    }

    final primary = (request.preferredProviderId ?? '').trim().isNotEmpty
        ? request.preferredProviderId!.trim()
        : _activeProviderId;

    final chain = <String>[
      primary,
      ..._cfg.fallbackProviders.where((p) => p != primary),
      if (!_cfg.fallbackProviders.contains('local_heuristic')) 'local_heuristic',
    ];

    for (int i = 0; i < chain.length; i++) {
      final pid = chain[i];
      final res = await _dispatchToProvider(pid, request, usedFallback: i > 0);
      if (res != null && res.success) {
        sw.stop();
        final stamped = AiOrchestratorResponse(
          success: true,
          providerUsed: res.providerUsed,
          modelUsed: res.modelUsed,
          content: res.content,
          latencyMs: sw.elapsedMilliseconds,
          usedFallback: i > 0,
          rawMeta: res.rawMeta,
        );
        _recordResponse(stamped);
        return stamped;
      }
    }

    sw.stop();
    const errRes = AiOrchestratorResponse(
      success: false,
      providerUsed: 'none',
      modelUsed: 'none',
      content: '',
      latencyMs: 0,
      error: 'Nenhum provedor conseguiu responder.',
    );
    _recordResponse(errRes);
    return errRes;
  }

  Future<AiOrchestratorResponse?> _dispatchToProvider(
    String providerId,
    AiPromptRequest req, {
    required bool usedFallback,
  }) async {
    final sysPrompt = _effectiveSystemPrompt(req);
    final temp = req.temperature ?? _cfg.defaultTemperature;
    final maxTok = req.maxTokens ?? _cfg.maxTokens;

    try {
      switch (providerId) {
        case 'gemini':
          if (_cfg.geminiApiKey.isEmpty) return null;
          final uri = Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${_cfg.geminiApiKey}',
          );
          final parts = <Map<String, dynamic>>[
            {'text': '$sysPrompt\n\n${req.prompt}'},
            if ((req.imageBase64 ?? '').isNotEmpty)
              {
                'inline_data': {'mime_type': 'image/jpeg', 'data': req.imageBase64}
              },
          ];
          final resp = await http
              .post(
                uri,
                headers: const {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'contents': [
                    {'parts': parts}
                  ],
                  'generationConfig': {'temperature': temp, 'maxOutputTokens': maxTok},
                }),
              )
              .timeout(const Duration(seconds: 15));
          if (resp.statusCode >= 200 && resp.statusCode < 300) {
            final data = jsonDecode(resp.body) as Map;
            final text = data['candidates']?[0]?['content']?['parts']?[0]?['text']?.toString() ?? '';
            if (text.isNotEmpty) {
              return AiOrchestratorResponse(
                success: true,
                providerUsed: 'gemini',
                modelUsed: 'gemini-2.5-flash',
                content: text,
                latencyMs: 0,
                usedFallback: usedFallback,
              );
            }
          }
          return null;

        case 'openai':
          if (_cfg.openaiApiKey.isEmpty) return null;
          final resp = await http
              .post(
                Uri.parse('https://api.openai.com/v1/chat/completions'),
                headers: {
                  'Authorization': 'Bearer ${_cfg.openaiApiKey}',
                  'Content-Type': 'application/json',
                },
                body: jsonEncode({
                  'model': 'gpt-4o-mini',
                  'temperature': temp,
                  'max_tokens': maxTok,
                  'messages': [
                    {'role': 'system', 'content': sysPrompt},
                    {'role': 'user', 'content': req.prompt},
                  ],
                }),
              )
              .timeout(const Duration(seconds: 15));
          if (resp.statusCode >= 200 && resp.statusCode < 300) {
            final data = jsonDecode(resp.body) as Map;
            final text = data['choices']?[0]?['message']?['content']?.toString() ?? '';
            if (text.isNotEmpty) {
              return AiOrchestratorResponse(
                success: true,
                providerUsed: 'openai',
                modelUsed: 'gpt-4o-mini',
                content: text,
                latencyMs: 0,
                usedFallback: usedFallback,
              );
            }
          }
          return null;

        case 'groq':
          if (_cfg.groqApiKey.isEmpty) return null;
          final resp = await http
              .post(
                Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
                headers: {
                  'Authorization': 'Bearer ${_cfg.groqApiKey}',
                  'Content-Type': 'application/json',
                },
                body: jsonEncode({
                  'model': 'llama-3.3-70b-versatile',
                  'temperature': temp,
                  'max_tokens': maxTok,
                  'messages': [
                    {'role': 'system', 'content': sysPrompt},
                    {'role': 'user', 'content': req.prompt},
                  ],
                }),
              )
              .timeout(const Duration(seconds: 12));
          if (resp.statusCode >= 200 && resp.statusCode < 300) {
            final data = jsonDecode(resp.body) as Map;
            final text = data['choices']?[0]?['message']?['content']?.toString() ?? '';
            if (text.isNotEmpty) {
              return AiOrchestratorResponse(
                success: true,
                providerUsed: 'groq',
                modelUsed: 'llama-3.3-70b-versatile',
                content: text,
                latencyMs: 0,
                usedFallback: usedFallback,
              );
            }
          }
          return null;

        case 'anthropic':
          if (_cfg.anthropicApiKey.isEmpty) return null;
          final resp = await http
              .post(
                Uri.parse('https://api.anthropic.com/v1/messages'),
                headers: {
                  'x-api-key': _cfg.anthropicApiKey,
                  'anthropic-version': '2023-06-01',
                  'Content-Type': 'application/json',
                },
                body: jsonEncode({
                  'model': 'claude-3-5-sonnet-latest',
                  'max_tokens': maxTok,
                  'system': sysPrompt,
                  'messages': [
                    {'role': 'user', 'content': req.prompt},
                  ],
                }),
              )
              .timeout(const Duration(seconds: 15));
          if (resp.statusCode >= 200 && resp.statusCode < 300) {
            final data = jsonDecode(resp.body) as Map;
            final text = data['content']?[0]?['text']?.toString() ?? '';
            if (text.isNotEmpty) {
              return AiOrchestratorResponse(
                success: true,
                providerUsed: 'anthropic',
                modelUsed: 'claude-3-5-sonnet-latest',
                content: text,
                latencyMs: 0,
                usedFallback: usedFallback,
              );
            }
          }
          return null;

        case 'huggingface':
          if (_cfg.huggingfaceApiKey.isEmpty) return null;
          final resp = await http
              .post(
                Uri.parse(
                  'https://api-inference.huggingface.co/models/mistralai/Mistral-7B-Instruct-v0.3',
                ),
                headers: {
                  'Authorization': 'Bearer ${_cfg.huggingfaceApiKey}',
                  'Content-Type': 'application/json',
                },
                body: jsonEncode({
                  'inputs': '<s>[INST] $sysPrompt\n\n${req.prompt} [/INST]',
                  'parameters': {'max_new_tokens': maxTok, 'temperature': temp},
                }),
              )
              .timeout(const Duration(seconds: 15));
          if (resp.statusCode >= 200 && resp.statusCode < 300) {
            final decoded = jsonDecode(resp.body);
            final text = decoded is List && decoded.isNotEmpty
                ? (decoded.first['generated_text'] ?? '').toString()
                : '';
            if (text.isNotEmpty) {
              return AiOrchestratorResponse(
                success: true,
                providerUsed: 'huggingface',
                modelUsed: 'Mistral-7B-Instruct-v0.3',
                content: text,
                latencyMs: 0,
                usedFallback: usedFallback,
              );
            }
          }
          return null;

        case 'custom_php':
          if (_cfg.customPhpProxyUrl.isEmpty) return null;
          final resp = await http
              .post(
                Uri.parse(_cfg.customPhpProxyUrl),
                headers: const {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'mode': req.mode.name,
                  'system': sysPrompt,
                  'prompt': req.prompt,
                  'context': req.contextData,
                }),
              )
              .timeout(const Duration(seconds: 15));
          if (resp.statusCode >= 200 && resp.statusCode < 300) {
            final data = jsonDecode(resp.body);
            final text = (data is Map ? (data['content'] ?? data['text'] ?? resp.body) : resp.body)
                .toString();
            return AiOrchestratorResponse(
              success: true,
              providerUsed: 'custom_php',
              modelUsed: 'matriz-php-gateway',
              content: text,
              latencyMs: 0,
              usedFallback: usedFallback,
            );
          }
          return null;

        case 'local_heuristic':
          return _runLocalHeuristicFallback(req, usedFallback: usedFallback);

        default:
          return null;
      }
    } catch (_) {
      return null;
    }
  }

  AiOrchestratorResponse _runLocalHeuristicFallback(
    AiPromptRequest req, {
    required bool usedFallback,
  }) {
    final p = req.prompt.trim();
    final lower = p.toLowerCase();
    late final String out;
    if (req.mode == AiTaskMode.classification) {
      final prio = (lower.contains('urgente') || lower.contains('erro') || lower.contains('crítico'))
          ? 'ALTA'
          : 'NORMAL';
      out = '[Heurística Offline] Prioridade: $prio • Categoria sugerida: operacao_padrao • Entrada analisada (${p.length} chars).';
    } else if (req.mode == AiTaskMode.financialSummary) {
      out = '[Resumo Offline] Dados recebidos (${p.length} chars). Configure uma chave Gemini/Groq/Proxy PHP para análise neural completa.';
    } else if (req.mode == AiTaskMode.musicPrompt) {
      out = 'Tonalidade: C Maior | BPM: 120 | Progressão: C - G - Am - F | Notação ABC sugerida: C4 D4 E4 G4 | c2 G2';
    } else {
      out = '[Modo Offline Local] Solicitação "${p.length > 70 ? '${p.substring(0, 70)}...' : p}" processada sem API externa configurada. Adicione uma chave gratuita/paga no Painel de Plugagem para resposta de LLM em nuvem.';
    }
    return AiOrchestratorResponse(
      success: true,
      providerUsed: 'local_heuristic',
      modelUsed: 'matriz-local-rules-v1',
      content: out,
      latencyMs: 1,
      usedFallback: usedFallback,
    );
  }

  void _recordResponse(AiOrchestratorResponse res) {
    _recentResponses.insert(0, res);
    if (_recentResponses.length > 20) _recentResponses.removeLast();
    notifyListeners();
  }

  @override
  Future<void> dispose() async {
    super.dispose();
  }
}
