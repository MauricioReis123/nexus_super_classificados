import 'dart:async';
import 'dart:typed_data';

/// Camada de contratos plugáveis para reconhecimento musical e acessibilidade (Libras + TTS + FCM).
/// Totalmente incremental: não altera nem substitui contratos já existentes no projeto.

enum AudioCaptureSourceKind {
  micAmbient('mic_ambient'),
  internalAudio('internal_audio'),
  manualSample('manual_sample');

  final String wireName;
  const AudioCaptureSourceKind(this.wireName);

  static AudioCaptureSourceKind fromWire(String? raw) {
    for (final v in values) {
      if (v.wireName == raw) return v;
    }
    return AudioCaptureSourceKind.micAmbient;
  }
}

class AppOutputConfig {
  final bool enableMusicRecognition;
  final bool sourceMicAmbient;
  final bool sourceInternalAudio;
  final bool outputFcmPush;
  final bool outputLocalBanner;
  final bool outputTts;
  final bool outputLibras;
  final bool outputWebhookOrLog;
  final bool useServerProxyForPaid;
  final int listenDurationSeconds;
  final int listenPauseSeconds;
  final int dedupWindowSeconds;
  final String webhookUrl;
  final bool webhookUrlPending;

  const AppOutputConfig({
    this.enableMusicRecognition = false,
    this.sourceMicAmbient = true,
    this.sourceInternalAudio = false,
    this.outputFcmPush = false,
    this.outputLocalBanner = true,
    this.outputTts = true,
    this.outputLibras = true,
    this.outputWebhookOrLog = true,
    this.useServerProxyForPaid = true,
    this.listenDurationSeconds = 8,
    this.listenPauseSeconds = 22,
    this.dedupWindowSeconds = 90,
    this.webhookUrl = '',
    this.webhookUrlPending = true,
  });

  AppOutputConfig copyWith({
    bool? enableMusicRecognition,
    bool? sourceMicAmbient,
    bool? sourceInternalAudio,
    bool? outputFcmPush,
    bool? outputLocalBanner,
    bool? outputTts,
    bool? outputLibras,
    bool? outputWebhookOrLog,
    bool? useServerProxyForPaid,
    int? listenDurationSeconds,
    int? listenPauseSeconds,
    int? dedupWindowSeconds,
    String? webhookUrl,
    bool? webhookUrlPending,
  }) {
    final nextWebhook = webhookUrl ?? this.webhookUrl;
    return AppOutputConfig(
      enableMusicRecognition:
          enableMusicRecognition ?? this.enableMusicRecognition,
      sourceMicAmbient: sourceMicAmbient ?? this.sourceMicAmbient,
      sourceInternalAudio: sourceInternalAudio ?? this.sourceInternalAudio,
      outputFcmPush: outputFcmPush ?? this.outputFcmPush,
      outputLocalBanner: outputLocalBanner ?? this.outputLocalBanner,
      outputTts: outputTts ?? this.outputTts,
      outputLibras: outputLibras ?? this.outputLibras,
      outputWebhookOrLog: outputWebhookOrLog ?? this.outputWebhookOrLog,
      useServerProxyForPaid:
          useServerProxyForPaid ?? this.useServerProxyForPaid,
      listenDurationSeconds:
          (listenDurationSeconds ?? this.listenDurationSeconds).clamp(3, 30),
      listenPauseSeconds:
          (listenPauseSeconds ?? this.listenPauseSeconds).clamp(5, 600),
      dedupWindowSeconds:
          (dedupWindowSeconds ?? this.dedupWindowSeconds).clamp(10, 600),
      webhookUrl: nextWebhook,
      webhookUrlPending: webhookUrlPending ?? nextWebhook.trim().isEmpty,
    );
  }

  factory AppOutputConfig.fromJson(Map<String, dynamic> json) {
    final webhook = (json['webhookUrl'] ?? '').toString().trim();
    return AppOutputConfig(
      enableMusicRecognition: json['enableMusicRecognition'] == true,
      sourceMicAmbient: json['sourceMicAmbient'] != false,
      sourceInternalAudio: json['sourceInternalAudio'] == true,
      outputFcmPush: json['outputFcmPush'] == true,
      outputLocalBanner: json['outputLocalBanner'] != false,
      outputTts: json['outputTts'] != false,
      outputLibras: json['outputLibras'] != false,
      outputWebhookOrLog: json['outputWebhookOrLog'] != false,
      useServerProxyForPaid: json['useServerProxyForPaid'] != false,
      listenDurationSeconds:
          (_toInt(json['listenDurationSeconds'], 8)).clamp(3, 30),
      listenPauseSeconds: (_toInt(json['listenPauseSeconds'], 22)).clamp(5, 600),
      dedupWindowSeconds:
          (_toInt(json['dedupWindowSeconds'], 90)).clamp(10, 600),
      webhookUrl: webhook,
      webhookUrlPending:
          json['webhookUrlPending'] == true || webhook.isEmpty,
    );
  }

  Map<String, dynamic> toJson() => {
        'enableMusicRecognition': enableMusicRecognition,
        'sourceMicAmbient': sourceMicAmbient,
        'sourceInternalAudio': sourceInternalAudio,
        'outputFcmPush': outputFcmPush,
        'outputLocalBanner': outputLocalBanner,
        'outputTts': outputTts,
        'outputLibras': outputLibras,
        'outputWebhookOrLog': outputWebhookOrLog,
        'useServerProxyForPaid': useServerProxyForPaid,
        'listenDurationSeconds': listenDurationSeconds,
        'listenPauseSeconds': listenPauseSeconds,
        'dedupWindowSeconds': dedupWindowSeconds,
        'webhookUrl': webhookUrl,
        'webhookUrlPending': webhookUrlPending,
      };
}

class UserOutputPreferences {
  final bool enableMusicRecognition;
  final bool sourceMicAmbient;
  final bool sourceInternalAudio;
  final bool outputFcmPush;
  final bool outputLocalBanner;
  final bool outputTts;
  final bool outputLibras;

  const UserOutputPreferences({
    this.enableMusicRecognition = false,
    this.sourceMicAmbient = true,
    this.sourceInternalAudio = false,
    this.outputFcmPush = true,
    this.outputLocalBanner = true,
    this.outputTts = true,
    this.outputLibras = true,
  });

  UserOutputPreferences copyWith({
    bool? enableMusicRecognition,
    bool? sourceMicAmbient,
    bool? sourceInternalAudio,
    bool? outputFcmPush,
    bool? outputLocalBanner,
    bool? outputTts,
    bool? outputLibras,
  }) {
    return UserOutputPreferences(
      enableMusicRecognition:
          enableMusicRecognition ?? this.enableMusicRecognition,
      sourceMicAmbient: sourceMicAmbient ?? this.sourceMicAmbient,
      sourceInternalAudio: sourceInternalAudio ?? this.sourceInternalAudio,
      outputFcmPush: outputFcmPush ?? this.outputFcmPush,
      outputLocalBanner: outputLocalBanner ?? this.outputLocalBanner,
      outputTts: outputTts ?? this.outputTts,
      outputLibras: outputLibras ?? this.outputLibras,
    );
  }

  factory UserOutputPreferences.fromJson(Map<String, dynamic> json) =>
      UserOutputPreferences(
        enableMusicRecognition: json['enableMusicRecognition'] == true,
        sourceMicAmbient: json['sourceMicAmbient'] != false,
        sourceInternalAudio: json['sourceInternalAudio'] == true,
        outputFcmPush: json['outputFcmPush'] != false,
        outputLocalBanner: json['outputLocalBanner'] != false,
        outputTts: json['outputTts'] != false,
        outputLibras: json['outputLibras'] != false,
      );

  Map<String, dynamic> toJson() => {
        'enableMusicRecognition': enableMusicRecognition,
        'sourceMicAmbient': sourceMicAmbient,
        'sourceInternalAudio': sourceInternalAudio,
        'outputFcmPush': outputFcmPush,
        'outputLocalBanner': outputLocalBanner,
        'outputTts': outputTts,
        'outputLibras': outputLibras,
      };
}

class EffectiveOutputFlags {
  final bool musicRecognition;
  final bool micAmbient;
  final bool internalAudio;
  final bool fcmPush;
  final bool localBanner;
  final bool tts;
  final bool libras;
  final bool webhookOrLog;

  const EffectiveOutputFlags({
    required this.musicRecognition,
    required this.micAmbient,
    required this.internalAudio,
    required this.fcmPush,
    required this.localBanner,
    required this.tts,
    required this.libras,
    required this.webhookOrLog,
  });

  factory EffectiveOutputFlags.resolve(
    AppOutputConfig owner,
    UserOutputPreferences user,
  ) {
    final active = owner.enableMusicRecognition && user.enableMusicRecognition;
    return EffectiveOutputFlags(
      musicRecognition: active,
      micAmbient: active && owner.sourceMicAmbient && user.sourceMicAmbient,
      internalAudio:
          active && owner.sourceInternalAudio && user.sourceInternalAudio,
      fcmPush: active && owner.outputFcmPush && user.outputFcmPush,
      localBanner: active && owner.outputLocalBanner && user.outputLocalBanner,
      tts: active && owner.outputTts && user.outputTts,
      libras: active && owner.outputLibras && user.outputLibras,
      webhookOrLog: active && owner.outputWebhookOrLog,
    );
  }
}

class ProviderEndpointConfig {
  final String providerId;
  final String label;
  final String tier;
  final String authType;
  final String endpointUrl;
  final bool endpointConfirmed;
  final String verificationNote;
  final int timeoutMs;
  final String languageCode;
  final String voiceId;
  final String region;
  final bool enabled;
  final bool hasCredentials;
  final String apiKeyMasked;
  final String apiSecretMasked;
  final String customHeadersJson;

  const ProviderEndpointConfig({
    required this.providerId,
    required this.label,
    this.tier = 'free_tier',
    this.authType = 'none',
    this.endpointUrl = '',
    this.endpointConfirmed = false,
    this.verificationNote = '',
    this.timeoutMs = 8000,
    this.languageCode = 'pt-BR',
    this.voiceId = '',
    this.region = '',
    this.enabled = false,
    this.hasCredentials = false,
    this.apiKeyMasked = '',
    this.apiSecretMasked = '',
    this.customHeadersJson = '',
  });

  ProviderEndpointConfig copyWith({
    String? label,
    String? tier,
    String? authType,
    String? endpointUrl,
    bool? endpointConfirmed,
    String? verificationNote,
    int? timeoutMs,
    String? languageCode,
    String? voiceId,
    String? region,
    bool? enabled,
    bool? hasCredentials,
    String? apiKeyMasked,
    String? apiSecretMasked,
    String? customHeadersJson,
  }) {
    return ProviderEndpointConfig(
      providerId: providerId,
      label: label ?? this.label,
      tier: tier ?? this.tier,
      authType: authType ?? this.authType,
      endpointUrl: endpointUrl ?? this.endpointUrl,
      endpointConfirmed: endpointConfirmed ?? this.endpointConfirmed,
      verificationNote: verificationNote ?? this.verificationNote,
      timeoutMs: (timeoutMs ?? this.timeoutMs).clamp(1000, 30000),
      languageCode: languageCode ?? this.languageCode,
      voiceId: voiceId ?? this.voiceId,
      region: region ?? this.region,
      enabled: enabled ?? this.enabled,
      hasCredentials: hasCredentials ?? this.hasCredentials,
      apiKeyMasked: apiKeyMasked ?? this.apiKeyMasked,
      apiSecretMasked: apiSecretMasked ?? this.apiSecretMasked,
      customHeadersJson: customHeadersJson ?? this.customHeadersJson,
    );
  }

  factory ProviderEndpointConfig.fromJson(Map<String, dynamic> json) =>
      ProviderEndpointConfig(
        providerId: (json['providerId'] ?? '').toString(),
        label: (json['label'] ?? json['providerId'] ?? '').toString(),
        tier: (json['tier'] ?? 'custom').toString(),
        authType: (json['authType'] ?? 'none').toString(),
        endpointUrl: (json['endpointUrl'] ?? '').toString().trim(),
        endpointConfirmed: json['endpointConfirmed'] == true,
        verificationNote: (json['verificationNote'] ?? '').toString(),
        timeoutMs: (_toInt(json['timeoutMs'], 8000)).clamp(1000, 30000),
        languageCode: (json['languageCode'] ?? 'pt-BR').toString().trim(),
        voiceId: (json['voiceId'] ?? '').toString().trim(),
        region: (json['region'] ?? '').toString().trim(),
        enabled: json['enabled'] == true,
        hasCredentials: json['hasCredentials'] == true,
        apiKeyMasked: (json['apiKeyMasked'] ?? '').toString(),
        apiSecretMasked: (json['apiSecretMasked'] ?? '').toString(),
        customHeadersJson: (json['customHeadersJson'] ?? '').toString(),
      );

  Map<String, dynamic> toJson({
    String? apiKeyOverride,
    String? apiSecretOverride,
    bool clearCredentials = false,
  }) {
    final map = <String, dynamic>{
      'providerId': providerId,
      'label': label,
      'tier': tier,
      'authType': authType,
      'endpointUrl': endpointUrl,
      'endpointConfirmed': endpointConfirmed,
      'verificationNote': verificationNote,
      'timeoutMs': timeoutMs,
      'languageCode': languageCode,
      'voiceId': voiceId,
      'region': region,
      'enabled': enabled,
      'hasCredentials': hasCredentials,
      'apiKeyMasked': apiKeyMasked,
      'apiSecretMasked': apiSecretMasked,
      'customHeadersJson': customHeadersJson,
    };
    if (apiKeyOverride != null && apiKeyOverride.trim().isNotEmpty) {
      map['apiKey'] = apiKeyOverride.trim();
    }
    if (apiSecretOverride != null && apiSecretOverride.trim().isNotEmpty) {
      map['apiSecret'] = apiSecretOverride.trim();
    }
    if (clearCredentials) {
      map['clearCredentials'] = true;
    }
    return map;
  }
}

class ProviderRegistryConfig {
  final String activeMusicProviderId;
  final String activeLibrasProviderId;
  final String activeTtsProviderId;
  final List<ProviderEndpointConfig> music;
  final List<ProviderEndpointConfig> libras;
  final List<ProviderEndpointConfig> tts;

  const ProviderRegistryConfig({
    this.activeMusicProviderId = 'audd',
    this.activeLibrasProviderId = 'vlibras_webview',
    this.activeTtsProviderId = 'native_flutter_tts',
    this.music = const [],
    this.libras = const [],
    this.tts = const [],
  });

  factory ProviderRegistryConfig.defaults() => const ProviderRegistryConfig(
        activeMusicProviderId: 'audd',
        activeLibrasProviderId: 'vlibras_webview',
        activeTtsProviderId: 'native_flutter_tts',
        music: [
          ProviderEndpointConfig(
            providerId: 'audd',
            label: 'AudD Music Recognition API',
            tier: 'paid',
            authType: 'api_token_form',
            endpointUrl: 'https://api.audd.io/',
            endpointConfirmed: true,
            verificationNote:
                'Endpoint oficial confirmado (POST api_token + audio/file/url).',
            timeoutMs: 8000,
            enabled: true,
          ),
          ProviderEndpointConfig(
            providerId: 'acrcloud',
            label: 'ACRCloud Identify API (/v1/identify)',
            tier: 'paid',
            authType: 'hmac_sha1',
            endpointUrl: '',
            endpointConfirmed: false,
            verificationNote:
                'Pendente de configuração: informe o host regional do seu projeto ACRCloud.',
            timeoutMs: 8000,
            enabled: false,
          ),
          ProviderEndpointConfig(
            providerId: 'acoustid',
            label: 'AcoustID / Chromaprint Lookup',
            tier: 'free_tier',
            authType: 'client_key',
            endpointUrl: 'https://api.acoustid.org/v2/lookup',
            endpointConfirmed: true,
            verificationNote:
                'Endpoint oficial confirmado; exige fingerprint Chromaprint + duração (s).',
            timeoutMs: 8000,
            enabled: false,
          ),
          ProviderEndpointConfig(
            providerId: 'custom_music',
            label: 'Provedor Musical Customizado (HTTP)',
            tier: 'custom',
            authType: 'bearer',
            endpointUrl: '',
            endpointConfirmed: false,
            verificationNote:
                'Pendente de confirmação: informe URL HTTPS real antes de ativar.',
            timeoutMs: 8000,
            enabled: false,
          ),
        ],
        libras: [
          ProviderEndpointConfig(
            providerId: 'vlibras_webview',
            label: 'VLibras Widget Oficial (Gov.br)',
            tier: 'free_tier',
            authType: 'none',
            endpointUrl: 'https://vlibras.gov.br/app/vlibras-plugin.js',
            endpointConfirmed: true,
            verificationNote:
                'Script oficial confirmado (WebView JS/WebGL). Sem WebView, usa legenda + datilologia nativa.',
            timeoutMs: 6000,
            voiceId: 'icaro',
            region: 'BR',
            enabled: true,
          ),
          ProviderEndpointConfig(
            providerId: 'native_caption_datilologia',
            label: 'Legenda + Datilologia Nativa (Offline)',
            tier: 'free_tier',
            authType: 'none',
            endpointUrl: '',
            endpointConfirmed: true,
            verificationNote:
                'Fallback local 100% nativo em Flutter (legenda + soletração em Libras).',
            timeoutMs: 1000,
            voiceId: 'local_avatar',
            region: 'BR',
            enabled: true,
          ),
          ProviderEndpointConfig(
            providerId: 'custom_libras',
            label: 'Avatar / API Libras Customizada',
            tier: 'custom',
            authType: 'bearer',
            endpointUrl: '',
            endpointConfirmed: false,
            verificationNote:
                'Pendente de confirmação: informe endpoint real do provedor de avatar/glosa.',
            timeoutMs: 8000,
            region: 'BR',
            enabled: false,
          ),
        ],
        tts: [
          ProviderEndpointConfig(
            providerId: 'native_flutter_tts',
            label: 'TTS Nativo do Dispositivo (flutter_tts)',
            tier: 'free_tier',
            authType: 'none',
            endpointUrl: '',
            endpointConfirmed: true,
            verificationNote:
                'Motor nativo Android/iOS gratuito via flutter_tts.',
            timeoutMs: 8000,
            voiceId: 'pt-BR-default',
            region: 'local',
            enabled: true,
          ),
          ProviderEndpointConfig(
            providerId: 'google_cloud_tts',
            label: 'Google Cloud Text-to-Speech (Neural2)',
            tier: 'paid',
            authType: 'api_key',
            endpointUrl:
                'https://texttospeech.googleapis.com/v1/text:synthesize',
            endpointConfirmed: true,
            verificationNote:
                'Endpoint REST oficial confirmado (X-Goog-Api-Key).',
            timeoutMs: 8000,
            voiceId: 'pt-BR-Neural2-C',
            region: 'global',
            enabled: false,
          ),
          ProviderEndpointConfig(
            providerId: 'elevenlabs',
            label: 'ElevenLabs Multilingual v2',
            tier: 'paid',
            authType: 'xi_api_key',
            endpointUrl:
                'https://api.elevenlabs.io/v1/text-to-speech/{voice_id}',
            endpointConfirmed: true,
            verificationNote:
                'Endpoint oficial confirmado (header xi-api-key).',
            timeoutMs: 10000,
            voiceId: '21m00Tcm4TlvDq8ikWAM',
            region: 'global',
            enabled: false,
          ),
          ProviderEndpointConfig(
            providerId: 'azure_speech_tts',
            label: 'Azure AI Speech TTS (REST SSML)',
            tier: 'paid',
            authType: 'ocp_apim_key',
            endpointUrl: '',
            endpointConfirmed: false,
            verificationNote:
                'Pendente de configuração: informe região (ex.: brazilsouth) para https://{region}.tts.speech.microsoft.com/cognitiveservices/v1.',
            timeoutMs: 8000,
            voiceId: 'pt-BR-FranciscaNeural',
            region: '',
            enabled: false,
          ),
          ProviderEndpointConfig(
            providerId: 'custom_tts',
            label: 'TTS HTTP Customizado',
            tier: 'custom',
            authType: 'bearer',
            endpointUrl: '',
            endpointConfirmed: false,
            verificationNote:
                'Pendente de confirmação: informe endpoint HTTPS real antes de ativar.',
            timeoutMs: 8000,
            enabled: false,
          ),
        ],
      );

  ProviderEndpointConfig? findMusic(String id) => _find(music, id);
  ProviderEndpointConfig? findLibras(String id) => _find(libras, id);
  ProviderEndpointConfig? findTts(String id) => _find(tts, id);

  ProviderEndpointConfig? get activeMusic =>
      findMusic(activeMusicProviderId) ?? (music.isNotEmpty ? music.first : null);
  ProviderEndpointConfig? get activeLibras =>
      findLibras(activeLibrasProviderId) ??
      (libras.isNotEmpty ? libras.first : null);
  ProviderEndpointConfig? get activeTts =>
      findTts(activeTtsProviderId) ?? (tts.isNotEmpty ? tts.first : null);

  ProviderRegistryConfig copyWith({
    String? activeMusicProviderId,
    String? activeLibrasProviderId,
    String? activeTtsProviderId,
    List<ProviderEndpointConfig>? music,
    List<ProviderEndpointConfig>? libras,
    List<ProviderEndpointConfig>? tts,
  }) {
    return ProviderRegistryConfig(
      activeMusicProviderId:
          activeMusicProviderId ?? this.activeMusicProviderId,
      activeLibrasProviderId:
          activeLibrasProviderId ?? this.activeLibrasProviderId,
      activeTtsProviderId: activeTtsProviderId ?? this.activeTtsProviderId,
      music: music ?? this.music,
      libras: libras ?? this.libras,
      tts: tts ?? this.tts,
    );
  }

  factory ProviderRegistryConfig.fromJson(Map<String, dynamic> json) {
    final defaults = ProviderRegistryConfig.defaults();
    List<ProviderEndpointConfig> parseList(
        String key, List<ProviderEndpointConfig> fallback) {
      final raw = json[key];
      if (raw is! List || raw.isEmpty) return fallback;
      final out = <ProviderEndpointConfig>[];
      for (final item in raw) {
        if (item is Map) {
          out.add(
            ProviderEndpointConfig.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
      return out.isEmpty ? fallback : out;
    }

    return ProviderRegistryConfig(
      activeMusicProviderId: (json['activeMusicProviderId'] ??
              defaults.activeMusicProviderId)
          .toString(),
      activeLibrasProviderId: (json['activeLibrasProviderId'] ??
              defaults.activeLibrasProviderId)
          .toString(),
      activeTtsProviderId:
          (json['activeTtsProviderId'] ?? defaults.activeTtsProviderId)
              .toString(),
      music: parseList('music', defaults.music),
      libras: parseList('libras', defaults.libras),
      tts: parseList('tts', defaults.tts),
    );
  }

  Map<String, dynamic> toJson({
    Map<String, String> apiKeyOverrides = const {},
    Map<String, String> apiSecretOverrides = const {},
    Set<String> clearCredentialIds = const {},
  }) =>
      {
        'activeMusicProviderId': activeMusicProviderId,
        'activeLibrasProviderId': activeLibrasProviderId,
        'activeTtsProviderId': activeTtsProviderId,
        'music': music
            .map((p) => p.toJson(
                  apiKeyOverride: apiKeyOverrides[p.providerId],
                  apiSecretOverride: apiSecretOverrides[p.providerId],
                  clearCredentials: clearCredentialIds.contains(p.providerId),
                ))
            .toList(),
        'libras': libras
            .map((p) => p.toJson(
                  apiKeyOverride: apiKeyOverrides[p.providerId],
                  apiSecretOverride: apiSecretOverrides[p.providerId],
                  clearCredentials: clearCredentialIds.contains(p.providerId),
                ))
            .toList(),
        'tts': tts
            .map((p) => p.toJson(
                  apiKeyOverride: apiKeyOverrides[p.providerId],
                  apiSecretOverride: apiSecretOverrides[p.providerId],
                  clearCredentials: clearCredentialIds.contains(p.providerId),
                ))
            .toList(),
      };

  static ProviderEndpointConfig? _find(
      List<ProviderEndpointConfig> list, String id) {
    for (final p in list) {
      if (p.providerId == id) return p;
    }
    return null;
  }
}

class MusicAccessibilityPayload {
  final int schemaVersion;
  final String appId;
  final String updatedAtIso;
  final AppOutputConfig outputs;
  final ProviderRegistryConfig providers;

  const MusicAccessibilityPayload({
    this.schemaVersion = 1,
    required this.appId,
    required this.updatedAtIso,
    required this.outputs,
    required this.providers,
  });

  factory MusicAccessibilityPayload.defaults(String appId) =>
      MusicAccessibilityPayload(
        schemaVersion: 1,
        appId: appId,
        updatedAtIso: DateTime.now().toUtc().toIso8601String(),
        outputs: const AppOutputConfig(),
        providers: ProviderRegistryConfig.defaults(),
      );

  factory MusicAccessibilityPayload.fromJson(
    Map<String, dynamic> json, {
    required String fallbackAppId,
  }) {
    final outputsRaw = json['outputs'];
    final providersRaw = json['providers'];
    return MusicAccessibilityPayload(
      schemaVersion: _toInt(json['schemaVersion'], 1),
      appId: (json['appId'] ?? fallbackAppId).toString(),
      updatedAtIso: (json['updatedAtIso'] ??
              DateTime.now().toUtc().toIso8601String())
          .toString(),
      outputs: outputsRaw is Map
          ? AppOutputConfig.fromJson(Map<String, dynamic>.from(outputsRaw))
          : const AppOutputConfig(),
      providers: providersRaw is Map
          ? ProviderRegistryConfig.fromJson(
              Map<String, dynamic>.from(providersRaw),
            )
          : ProviderRegistryConfig.defaults(),
    );
  }

  Map<String, dynamic> toJson({
    Map<String, String> apiKeyOverrides = const {},
    Map<String, String> apiSecretOverrides = const {},
    Set<String> clearCredentialIds = const {},
  }) =>
      {
        'schemaVersion': schemaVersion,
        'appId': appId,
        'updatedAtIso': updatedAtIso,
        'outputs': outputs.toJson(),
        'providers': providers.toJson(
          apiKeyOverrides: apiKeyOverrides,
          apiSecretOverrides: apiSecretOverrides,
          clearCredentialIds: clearCredentialIds,
        ),
      };
}

class MusicMatchResult {
  final String matchId;
  final String title;
  final String artist;
  final double confidence;
  final AudioCaptureSourceKind source;
  final DateTime detectedAt;
  final String providerId;

  const MusicMatchResult({
    required this.matchId,
    required this.title,
    required this.artist,
    required this.confidence,
    required this.source,
    required this.detectedAt,
    this.providerId = '',
  });

  String get spokenAnnouncement =>
      'Foi reconhecida a música $title do artista $artist';

  String get dedupSignature =>
      '${matchId.trim().toLowerCase()}|${title.trim().toLowerCase()}|${artist.trim().toLowerCase()}';

  factory MusicMatchResult.fromJson(Map<String, dynamic> json) =>
      MusicMatchResult(
        matchId: (json['matchId'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        artist: (json['artist'] ?? 'Artista desconhecido').toString(),
        confidence: (json['confidence'] is num)
            ? (json['confidence'] as num).toDouble().clamp(0.0, 1.0)
            : 0.0,
        source: AudioCaptureSourceKind.fromWire(json['source']?.toString()),
        detectedAt: DateTime.tryParse((json['detectedAt'] ?? '').toString()) ??
            DateTime.now().toUtc(),
        providerId: (json['providerId'] ?? '').toString(),
      );

  Map<String, dynamic> toJson() => {
        'matchId': matchId,
        'title': title,
        'artist': artist,
        'confidence': confidence,
        'source': source.wireName,
        'detectedAt': detectedAt.toUtc().toIso8601String(),
        'providerId': providerId,
      };
}

class LibrasTranslationPayload {
  final String providerId;
  final String captionText;
  final List<String> fingerspellingTokens;
  final String avatarSlotId;
  final String? webViewHtml;
  final bool usedFallback;
  final DateTime generatedAt;

  const LibrasTranslationPayload({
    required this.providerId,
    required this.captionText,
    required this.fingerspellingTokens,
    required this.avatarSlotId,
    this.webViewHtml,
    this.usedFallback = false,
    required this.generatedAt,
  });
}

class AudioRecognitionInput {
  final Uint8List? wavBytes;
  final String? audioBase64;
  final String? audioUrl;
  final String? chromaprintFingerprint;
  final int durationSeconds;
  final AudioCaptureSourceKind source;

  const AudioRecognitionInput({
    this.wavBytes,
    this.audioBase64,
    this.audioUrl,
    this.chromaprintFingerprint,
    this.durationSeconds = 0,
    required this.source,
  });
}

abstract class MusicRecognitionProvider {
  String get providerId;
  Future<MusicMatchResult?> recognize(AudioRecognitionInput input);
}

abstract class LibrasProvider {
  String get providerId;
  Future<LibrasTranslationPayload> translate(String text);
}

abstract class TtsProvider {
  String get providerId;
  Future<void> speak(
    String text, {
    String? voiceId,
    String? languageCode,
    double rate = 0.5,
    double pitch = 1.0,
  });
  Future<void> stop();
}

int _toInt(dynamic value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}
