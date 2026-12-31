import '../matriz_module_contract.dart';

enum AiProviderTier {
  free,
  paid,
  selfHosted,
}

enum AiTaskMode {
  textGeneration,
  chat,
  visionOcr,
  financialSummary,
  classification,
  creativeCopy,
  musicPrompt,
  codeHelper,
}

class AiProviderSpec {
  final String providerId;
  final String displayName;
  final AiProviderTier tier;
  final String defaultModel;
  final bool isConfigured;

  const AiProviderSpec({
    required this.providerId,
    required this.displayName,
    required this.tier,
    required this.defaultModel,
    required this.isConfigured,
  });
}

class AiPromptRequest {
  final AiTaskMode mode;
  final String prompt;
  final String systemInstruction;
  final String? preferredProviderId;
  final String? imageBase64;
  final double? temperature;
  final int? maxTokens;
  final Map<String, dynamic> contextData;

  const AiPromptRequest({
    required this.mode,
    required this.prompt,
    this.systemInstruction = '',
    this.preferredProviderId,
    this.imageBase64,
    this.temperature,
    this.maxTokens,
    this.contextData = const {},
  });
}

class AiOrchestratorResponse {
  final bool success;
  final String providerUsed;
  final String modelUsed;
  final String content;
  final int latencyMs;
  final bool usedFallback;
  final String? error;
  final Map<String, dynamic> rawMeta;

  const AiOrchestratorResponse({
    required this.success,
    required this.providerUsed,
    required this.modelUsed,
    required this.content,
    required this.latencyMs,
    this.usedFallback = false,
    this.error,
    this.rawMeta = const {},
  });

  String get text => content;
}

abstract class AiOrchestratorContract extends MatrizCoreModuleContract {
  String get activeProviderId;
  List<AiProviderSpec> get availableProviders;
  List<AiOrchestratorResponse> get recentResponses;

  void setActiveProvider(String providerId);
  Future<AiOrchestratorResponse> execute(AiPromptRequest request);
}
