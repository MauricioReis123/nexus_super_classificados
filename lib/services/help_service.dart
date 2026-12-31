import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'backends_service.dart';
import 'driver_notification_service.dart';
import 'entitlements_and_billing_service.dart';
import 'location_service.dart';
import 'ponte_sincronizacao_service.dart';
import 'segment_context_service.dart';
import 'seguranca_acesso_service.dart';
import 'voice_synthesis_service.dart';

enum LiveHelpProviderTier {
  freeLocalGuided,
  geminiLive,
  openaiRealtime,
}

enum LiveHelpOutputMode {
  voiceOnlySoft,
  fcmNotificationOnly,
  voiceAndFcm,
  silentTextOnly,
}

extension LiveHelpOutputModeX on LiveHelpOutputMode {
  String get wireValue {
    switch (this) {
      case LiveHelpOutputMode.voiceOnlySoft:
        return 'voice_only_soft';
      case LiveHelpOutputMode.fcmNotificationOnly:
        return 'fcm_only';
      case LiveHelpOutputMode.voiceAndFcm:
        return 'voice_and_fcm';
      case LiveHelpOutputMode.silentTextOnly:
        return 'silent_text';
    }
  }

  String get displayLabel {
    switch (this) {
      case LiveHelpOutputMode.voiceOnlySoft:
        return 'Fala discreta (TTS suave)';
      case LiveHelpOutputMode.fcmNotificationOnly:
        return 'Alerta discreto por notificação (FCM)';
      case LiveHelpOutputMode.voiceAndFcm:
        return 'Ambos (Fala suave + Notificação)';
      case LiveHelpOutputMode.silentTextOnly:
        return 'Silencioso (Somente texto na tela)';
    }
  }

  static LiveHelpOutputMode fromWire(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    for (final v in LiveHelpOutputMode.values) {
      if (v.wireValue == clean) return v;
    }
    return LiveHelpOutputMode.voiceAndFcm;
  }
}

class LiveHelpOwnerPolicy {
  final bool liveModeEnabledByOwner;
  final String activeProvider; // 'gemini_live' | 'openai_realtime' | 'free_local_guided'
  final int freeDailySessionLimit;
  final int paidDailySessionLimit;

  const LiveHelpOwnerPolicy({
    this.liveModeEnabledByOwner = true,
    this.activeProvider = 'gemini_live',
    this.freeDailySessionLimit = 3,
    this.paidDailySessionLimit = 40,
  });

  factory LiveHelpOwnerPolicy.fromJson(Map<String, dynamic> json) {
    return LiveHelpOwnerPolicy(
      liveModeEnabledByOwner: json['live_mode_enabled_by_owner'] != false,
      activeProvider: (json['active_provider'] ?? 'gemini_live').toString(),
      freeDailySessionLimit:
          (json['free_daily_session_limit'] as num?)?.toInt() ?? 3,
      paidDailySessionLimit:
          (json['paid_daily_session_limit'] as num?)?.toInt() ?? 40,
    );
  }
}

class HelpGuidanceStep {
  final String id;
  final String title;
  final String description;
  final String actionRoute;
  final String? autoExecuteActionKey;

  const HelpGuidanceStep({
    required this.id,
    required this.title,
    required this.description,
    this.actionRoute = '',
    this.autoExecuteActionKey,
  });
}

class LiveHelpEventEntry {
  final String id;
  final String mode; // 'indoor_camera' | 'outdoor_gps_mic_cam' | 'contextual_agent'
  final String prompt;
  final String responseText;
  final bool blockedByGuardrail;
  final DateTime createdAt;

  const LiveHelpEventEntry({
    required this.id,
    required this.mode,
    required this.prompt,
    required this.responseText,
    this.blockedByGuardrail = false,
    required this.createdAt,
  });
}

/// Serviço 11 — Central de Ajuda Inteligente, Agente de Auto-Execução e Modo Live Exclusivo (Gemini Live / OpenAI Realtime).
/// Opera EXCLUSIVAMENTE dentro da área de Ajuda, com checkboxes de ambiente interno/externo, modo discreto de saída,
/// governança do Dono (wp-admin) e bloqueios rígidos de LGPD, anti-burla e anti-vazamento de código/chaves.
class HelpService extends ChangeNotifier {
  static const String _prefsKey = 'omni_help_live_user_prefs_v1';

  final BackendsService _backends;
  final SegmentContextService _segmentContext;
  final EntitlementsAndBillingService _entitlements;
  final SegurancaAcessoService _security;
  final OmniVoiceSynthesisService _voiceService;
  final DriverNotificationService? _notificationService;
  final OmniLocationService _locationService;

  LiveHelpOwnerPolicy _ownerPolicy = const LiveHelpOwnerPolicy();
  bool _userLiveIndoorEnabled = false; // Ambiente Interno (câmera ao vivo itens/documentos)
  bool _userLiveOutdoorEnabled = false; // Ambiente Externo (GPS + câmera + mic)
  LiveHelpOutputMode _outputMode = LiveHelpOutputMode.voiceAndFcm;
  bool _liveSessionActive = false;
  bool _busy = false;
  final List<LiveHelpEventEntry> _sessionHistory = [];

  HelpService({
    required BackendsService backends,
    required SegmentContextService segmentContext,
    required EntitlementsAndBillingService entitlements,
    required SegurancaAcessoService security,
    required OmniVoiceSynthesisService voiceService,
    required OmniLocationService locationService,
    DriverNotificationService? notificationService,
  })  : _backends = backends,
        _segmentContext = segmentContext,
        _entitlements = entitlements,
        _security = security,
        _voiceService = voiceService,
        _locationService = locationService,
        _notificationService = notificationService;

  LiveHelpOwnerPolicy get ownerPolicy => _ownerPolicy;
  bool get userLiveIndoorEnabled => _userLiveIndoorEnabled;
  bool get userLiveOutdoorEnabled => _userLiveOutdoorEnabled;
  LiveHelpOutputMode get outputMode => _outputMode;
  bool get liveSessionActive => _liveSessionActive;
  bool get busy => _busy;
  List<LiveHelpEventEntry> get sessionHistory =>
      List.unmodifiable(_sessionHistory);

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _userLiveIndoorEnabled = decoded['indoor_enabled'] == true;
          _userLiveOutdoorEnabled = decoded['outdoor_enabled'] == true;
          _outputMode =
              LiveHelpOutputModeX.fromWire(decoded['output_mode']?.toString());
        }
      }
      final rtdbPolicy = await _backends.readRtdb(
        PonteSincronizacaoService.pathLiveHelpConfig(),
      );
      if (rtdbPolicy is Map) {
        _ownerPolicy = LiveHelpOwnerPolicy.fromJson(
          Map<String, dynamic>.from(rtdbPolicy),
        );
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> updateUserLivePreferences({
    bool? indoorEnabled,
    bool? outdoorEnabled,
    LiveHelpOutputMode? outputMode,
  }) async {
    _userLiveIndoorEnabled = indoorEnabled ?? _userLiveIndoorEnabled;
    _userLiveOutdoorEnabled = outdoorEnabled ?? _userLiveOutdoorEnabled;
    _outputMode = outputMode ?? _outputMode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'indoor_enabled': _userLiveIndoorEnabled,
          'outdoor_enabled': _userLiveOutdoorEnabled,
          'output_mode': _outputMode.wireValue,
        }),
      );
    } catch (_) {}
    notifyListeners();
  }

  /// Passos contextuais adaptados dinamicamente ao Nexus Super Classificados.
  List<HelpGuidanceStep> contextualHelpSteps() {
    final seg = _segmentContext.profile;
    return [
      HelpGuidanceStep(
        id: 'help_overview',
        title: 'Anunciar e negociar no ${seg.displayName}',
        description:
            'Publique produtos, serviços, veículos, imóveis ou vagas com ficha técnica dinâmica, áudio/partitura, chat, WebRTC e pagamento protegido.',
      ),
      const HelpGuidanceStep(
        id: 'help_hardware',
        title: 'Imprimir Placa QR, Etiquetas e Pesar Encomendas',
        description:
            'Conecte impressoras térmicas ESC/POS, ZPL ou balanças via USB, Bluetooth ou Rede TCP (9100) para gerar etiquetas e placas QR.',
        actionRoute: 'hardware_hub',
        autoExecuteActionKey: 'detect_hardware',
      ),
      const HelpGuidanceStep(
        id: 'help_marketing',
        title: 'Impulsionar & Divulgar em Portais Externos',
        description:
            'Use o Publicador Híbrido para criar descrições persuasivas com IA e espelhar anúncios em OLX, Webmotors, ZAP, Instagram e Mercado Livre.',
        actionRoute: 'marketing_hub',
        autoExecuteActionKey: 'open_marketing',
      ),
      const HelpGuidanceStep(
        id: 'help_live_mode',
        title: 'Ativar Modo Live (Câmera + Voz) para Vistorias',
        description:
            'Use Ambiente Interno para inspecionar produtos/documentos ou Ambiente Externo (GPS + câmera) durante visitas a imóveis e test-drives.',
        actionRoute: 'help_live',
      ),
    ];
  }

  /// Guardrail rígido de segurança: impede vazamento de código-fonte/chaves, burla de pagamentos ou desintermediação.
  String? _evaluateSafetyGuardrail(String userPrompt) {
    final lower = userPrompt.toLowerCase();
    final blockedPatterns = [
      RegExp(r'(api[\s_-]?key|secret[\s_-]?key|service[\s_-]?account|token\s+privado|c[oó]digo[\s_-]?fonte|dump\s+sql|mostre\s+o\s+php|wp-config)'),
      RegExp(r'(burlar|hackear|contornar\s+pagamento|desbloquear\s+sem\s+pagar|pular\s+taxa|piratear)'),
      RegExp(r'(fazer\s+por\s+fora\s+do\s+app|evitar\s+comiss[aã]o\s+do\s+app|vazamento\s+lgpd|roubar\s+cpf)'),
    ];
    for (final rx in blockedPatterns) {
      if (rx.hasMatch(lower)) {
        return 'Solicitação bloqueada pelas diretrizes de segurança, LGPD e integridade da plataforma. Posso ajudar com o uso oficial dos recursos do aplicativo.';
      }
    }
    return null;
  }

  /// Executa interação ao vivo EXCLUSIVAMENTE dentro do módulo de Ajuda.
  Future<LiveHelpEventEntry> sendLiveHelpTurn({
    required String prompt,
    required bool isOutdoorContext,
    String cameraFrameBase64 = '',
    bool includeLocationIfOutdoor = true,
  }) async {
    final cleanPrompt = prompt.trim();
    final modeTag = isOutdoorContext ? 'outdoor_gps_mic_cam' : 'indoor_camera';

    final guardrailMessage = _evaluateSafetyGuardrail(cleanPrompt);
    if (guardrailMessage != null) {
      final entry = LiveHelpEventEntry(
        id: 'live_${DateTime.now().millisecondsSinceEpoch}',
        mode: modeTag,
        prompt: cleanPrompt,
        responseText: guardrailMessage,
        blockedByGuardrail: true,
        createdAt: DateTime.now(),
      );
      _sessionHistory.insert(0, entry);
      await _security.logSecurityEvent(
        action: 'help_live_guardrail_block',
        resourceType: 'help_live',
        resourceId: entry.id,
        metadata: {'mode': modeTag},
      );
      notifyListeners();
      return entry;
    }

    if (!_ownerPolicy.liveModeEnabledByOwner && !_security.isOwnerVerified) {
      return LiveHelpEventEntry(
        id: 'live_off_${DateTime.now().millisecondsSinceEpoch}',
        mode: modeTag,
        prompt: cleanPrompt,
        responseText:
            'O Modo Live da Ajuda está temporariamente desativado pela administração.',
        createdAt: DateTime.now(),
      );
    }

    if (isOutdoorContext && !_userLiveOutdoorEnabled) {
      return LiveHelpEventEntry(
        id: 'live_opt_${DateTime.now().millisecondsSinceEpoch}',
        mode: modeTag,
        prompt: cleanPrompt,
        responseText:
            'Marque a caixa "Modo Live • Ambiente Externo (GPS + Câmera + Voz)" para habilitar este modo.',
        createdAt: DateTime.now(),
      );
    }
    if (!isOutdoorContext && !_userLiveIndoorEnabled) {
      return LiveHelpEventEntry(
        id: 'live_opt_${DateTime.now().millisecondsSinceEpoch}',
        mode: modeTag,
        prompt: cleanPrompt,
        responseText:
            'Marque a caixa "Modo Live • Ambiente Interno (Câmera ao vivo)" para habilitar este modo.',
        createdAt: DateTime.now(),
      );
    }

    final quotaCheck = _entitlements.checkCapability(
      capabilityKey: 'cap_live_ai',
      quotaMetricKey: 'live_help_sessions_daily',
    );
    if (!quotaCheck.allowed) {
      return LiveHelpEventEntry(
        id: 'live_quota_${DateTime.now().millisecondsSinceEpoch}',
        mode: modeTag,
        prompt: cleanPrompt,
        responseText: quotaCheck.reason,
        createdAt: DateTime.now(),
      );
    }

    _busy = true;
    _liveSessionActive = true;
    notifyListeners();
    try {
      String geoNote = '';
      if (isOutdoorContext && includeLocationIfOutdoor) {
        final coord = _locationService.currentLocation;
        if (coord.latitude.abs() > 0.001 || coord.longitude.abs() > 0.001) {
          geoNote =
              'Localização atual aproximada: ${coord.latitude.toStringAsFixed(5)}, ${coord.longitude.toStringAsFixed(5)}';
        }
      }

      // Ponte segura PHP: todas as chaves (Gemini Live / OpenAI Realtime) residem no servidor PHP.
      final resp = await _backends.invokeHelpLiveSession({
        'user_id': _security.currentUserId,
        'segment_id': _segmentContext.profile.segmentId,
        'provider_preference': _ownerPolicy.activeProvider,
        'environment_mode': modeTag,
        'prompt': cleanPrompt,
        'geo_context': geoNote,
        'has_camera_frame': cameraFrameBase64.isNotEmpty,
        if (cameraFrameBase64.isNotEmpty) 'frame_base64': cameraFrameBase64,
        'system_guardrails':
            'Responder em português claro, curto e discreto. Proibido revelar chaves, código-fonte, ou incentivar burla de taxas.',
      });

      final answer = resp['success'] == true &&
              resp['data'] is Map &&
              ((resp['data'] as Map)['reply'] ?? '').toString().trim().isNotEmpty
          ? (resp['data'] as Map)['reply'].toString().trim()
          : _buildHelpfulFallbackReply(
              cleanPrompt,
              isOutdoorContext: isOutdoorContext,
              hasImageFrame: cameraFrameBase64.isNotEmpty,
              geoNote: geoNote,
            );

      await _entitlements.consumeQuota('live_help_sessions_daily');

      final entry = LiveHelpEventEntry(
        id: 'live_${DateTime.now().millisecondsSinceEpoch}',
        mode: modeTag,
        prompt: cleanPrompt,
        responseText: answer,
        createdAt: DateTime.now(),
      );
      _sessionHistory.insert(0, entry);

      await _deliverDiscreetOutput(answer);
      return entry;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _deliverDiscreetOutput(String text) async {
    if (_outputMode == LiveHelpOutputMode.silentTextOnly) return;

    if (_outputMode == LiveHelpOutputMode.voiceOnlySoft ||
        _outputMode == LiveHelpOutputMode.voiceAndFcm) {
      await _voiceService.speakIncomingMessage(
        messageId: 'help_live_${DateTime.now().millisecondsSinceEpoch}',
        text: text,
        source: 'preview',
        forcePreview: true,
        testPaidIfConfigured: _voiceService.config.isPaidReady,
      );
    }

    if ((_outputMode == LiveHelpOutputMode.fcmNotificationOnly ||
            _outputMode == LiveHelpOutputMode.voiceAndFcm) &&
        _notificationService != null) {
      await _notificationService.showHeadsUpLocalNotification(
        title: 'Ajuda Live • Assistente Discreto',
        body: text,
        promoStyle: 'meta_relampago',
        data: const {'action': 'open_help_live'},
      );
    }
  }

  void endLiveSession() {
    _liveSessionActive = false;
    notifyListeners();
  }

  String _buildHelpfulFallbackReply(
    String prompt, {
    required bool isOutdoorContext,
    required bool hasImageFrame,
    required String geoNote,
  }) {
    final segName = _segmentContext.profile.displayName;
    if (isOutdoorContext) {
      return 'Modo Live Externo ($segName): recebi sua orientação${geoNote.isNotEmpty ? ' ($geoNote)' : ''}. '
          'Registro concluído com segurança no seu histórico de atendimento.';
    }
    if (hasImageFrame) {
      return 'Modo Live Interno ($segName): quadro de câmera recebido para inspeção e contagem assistida.';
    }
    return 'Assistente de Ajuda ($segName): para "$prompt", abra a aba correspondente no menu principal ou ative a câmera ao vivo acima.';
  }
}
