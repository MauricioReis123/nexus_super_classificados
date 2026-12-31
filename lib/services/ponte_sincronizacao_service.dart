import '../config/omni_integration_contracts.dart';

/// Serviço 14 — Ponte Centralizada de Sincronização (Firebase RTDB, Canais & Tópicos FCM).
/// Concentra caminhos, constantes de canal, tópicos e estruturas compartilhadas evitando strings soltas.
class PonteSincronizacaoService {
  // Canais de notificação padronizados
  static const String channelHighPriority = 'omni_matriz_high_channel';
  static const String channelLegacyCampaigns = 'omni_matriz_campanhas_high';
  static const String channelLiveHelp = 'omni_live_help_channel';
  static const String channelHardwarePrint = 'omni_hardware_print_channel';
  static const String channelMarketingJobs = 'omni_marketing_jobs_channel';

  static const String channelClassifiedsNegotiations = 'nexus_classifieds_negotiations';

  static const List<String> allNotificationChannels = [
    channelHighPriority,
    channelLegacyCampaigns,
    channelLiveHelp,
    channelHardwarePrint,
    channelMarketingJobs,
    channelClassifiedsNegotiations,
  ];

  // Tópicos globais e dinâmicos FCM
  static const String topicGlobalOperators = 'nexus_classificados_all';
  static const String topicAppOwners = 'matriz_owners';
  static const String topicSystemUpdates = 'matriz_updates';
  static const String topicMarketingAlerts = 'nexus_classificados_alertas';

  static List<String> buildDefaultTopicsForUser({
    required String segmentId,
    String cityTopic = '',
    bool isOwner = false,
  }) {
    final cleanSeg = segmentId.trim().isEmpty ? 'white_label' : segmentId.trim();
    return <String>[
      topicGlobalOperators,
      'matriz_seg_$cleanSeg',
      if (cityTopic.trim().isNotEmpty) cityTopic.trim(),
      if (isOwner) topicAppOwners,
    ];
  }

  // Caminhos Firebase RTDB centralizados (espelhando OmniRtdbPaths e MatrizRtdbPaths)
  static String get pathMatrizPlugavel => MatrizRtdbPaths.matrizPlugavel;
  static String get pathVoiceSynthesisConfig =>
      OmniRtdbPaths.voiceSynthesisConfig;
  static String get pathCampanhasMatriz => OmniRtdbPaths.campanhasMatriz;

  static String pathUserSegmentConfig(String userId) =>
      'omni_config/users/$userId/preferences';

  static String pathLiveHelpConfig() => 'omni_config/help_live';

  static String pathLiveHelpSession(String userId, String sessionId) =>
      'live_help_sessions/$userId/$sessionId';

  static String pathHardwarePrintQueue(String tenantOrUserId) =>
      'hardware_print_jobs/$tenantOrUserId';

  static String pathHardwarePrintJob(String tenantOrUserId, String jobId) =>
      'hardware_print_jobs/$tenantOrUserId/$jobId';

  static String pathMarketingCampaigns(String ownerType, String ownerId) =>
      'marketing_campaigns/$ownerType/$ownerId';

  static String pathMarketingJobStatus(String jobId) =>
      'marketing_jobs/$jobId';

  static String pathUpgradePublicCatalog() => 'omni_config/upgrade_public_catalog';

  static String pathUserEntitlement(String userId) =>
      'user_entitlements/$userId';

  static String pathComplianceConsent(String userId, String countryCode) =>
      'compliance_consents/$userId/$countryCode';

  static String pathEntityNode(String entityType, String entityId) =>
      MatrizRtdbPaths.entityNode(entityType, entityId);

  static String pathWorkflowNode(String workflowId) =>
      MatrizRtdbPaths.workflowNode(workflowId);

  static String pathChatRoom(String roomId) =>
      MatrizRtdbPaths.chatRoomMessages(roomId);

  static String pathListingItem(String listingId) =>
      ClassifiedsRtdbPaths.listingItem(listingId);

  static String pathNegotiationThread(String threadId) =>
      ClassifiedsRtdbPaths.negotiationThread(threadId);

  static String pathStorefront(String sellerId) =>
      ClassifiedsRtdbPaths.storefront(sellerId);

  static String pathVisitSchedule(String visitId) =>
      ClassifiedsRtdbPaths.visitSchedule(visitId);

  static String pathUserAlerts(String userId) =>
      ClassifiedsRtdbPaths.userAlerts(userId);

  static String pathBoostOrder(String orderId) =>
      ClassifiedsRtdbPaths.boostOrder(orderId);

  /// Constrói payload padronizado compatível com RTDB + Outbox Offline + Webhook HMAC.
  static Map<String, dynamic> buildSyncEnvelope({
    required String domain,
    required String eventType,
    required String actorId,
    required String segmentId,
    required Map<String, dynamic> payload,
  }) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    return <String, dynamic>{
      'domain': domain,
      'event_type': eventType,
      'actor_id': actorId,
      'segment_id': segmentId,
      'timestamp_ms': nowMs,
      'payload': payload,
    };
  }
}
