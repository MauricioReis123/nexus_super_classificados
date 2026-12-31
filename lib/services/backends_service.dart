import '../config/omni_integration_contracts.dart';
import 'backend_service.dart';

/// Serviço 09 — Fachada padronizada de comunicação com Backends PHP/REST/AJAX e Python Worker.
/// Reutiliza integralmente `OmniBackendService` (zero duplicação de HTTP, nonce, cache de IP LAN ou outbox).
class BackendsService {
  final OmniBackendService backend;

  const BackendsService(this.backend);

  String get configuredDomain => backend.configuredDomain;
  String get configuredScheme => backend.configuredScheme;
  String get activeAjaxUrl => backend.resolvedAjaxUrl;
  bool get hasSessionToken => backend.hasAuthToken;

  Future<void> ensureDomainLoaded() => backend.loadConfiguredDomain();

  Future<bool> saveDomainConfig(String domainOrIp, {String? scheme}) async {
    final res = await backend.saveConfiguredDomain(domainOrIp, scheme: scheme);
    return (res['domain'] ?? '').trim().isNotEmpty;
  }

  Future<Map<String, dynamic>> testRouterConnection() {
    return backend.testRouterConnection();
  }

  Future<Map<String, dynamic>> executeRouter({
    required String method,
    Map<String, dynamic> arguments = const {},
    bool requireAuth = false,
  }) async {
    if (requireAuth && !hasSessionToken) {
      return {
        'success': false,
        'error': 'Sessão autenticada necessária para esta operação.',
      };
    }
    return backend.executar(
      targetMethod: method,
      arguments: arguments,
    );
  }

  // Métodos padronizados de API / Upgrade / Checkout Mercado Pago
  Future<Map<String, dynamic>> getPublicUpgradeCatalog({
    String userId = '',
    String segmentId = '',
  }) {
    return executeRouter(
      method: OmniBackendMethods.matrizGetPublicUpgradeCatalog,
      arguments: {
        'user_id': userId,
        'segment_id': segmentId,
      },
    );
  }

  Future<Map<String, dynamic>> quoteAndCreateUpgradeCheckout({
    required String userId,
    required String userEmail,
    required String billingCycle, // 'monthly' | 'lifetime'
    required List<String> selectedCapabilities,
    required String paymentMethod, // 'pix' | 'checkout_pro'
    String? ownerSessionToken,
  }) {
    return executeRouter(
      method: OmniBackendMethods.matrizCreateUpgradeCheckout,
      arguments: {
        'user_id': userId,
        'email': userEmail,
        'billing_cycle': billingCycle,
        'selected_capabilities': selectedCapabilities,
        'payment_method': paymentMethod,
        if (ownerSessionToken != null && ownerSessionToken.isNotEmpty)
          'owner_session_token': ownerSessionToken,
      },
    );
  }

  Future<Map<String, dynamic>> confirmUpgradePayment({
    required String orderId,
    required String userId,
    String externalPaymentId = '',
  }) {
    return executeRouter(
      method: OmniBackendMethods.matrizConfirmUpgradeOrder,
      arguments: {
        'order_id': orderId,
        'user_id': userId,
        'external_payment_id': externalPaymentId,
      },
    );
  }

  // Hardware & Impressão
  Future<Map<String, dynamic>> getHardwareCatalog() {
    return executeRouter(method: OmniBackendMethods.matrizGetHardwareCatalog);
  }

  Future<Map<String, dynamic>> saveCustomHardwareProfile(
    Map<String, dynamic> hardwareProfile,
  ) {
    return executeRouter(
      method: OmniBackendMethods.matrizSaveCustomHardware,
      arguments: hardwareProfile,
    );
  }

  Future<Map<String, dynamic>> dispatchRemotePrintJob(
    Map<String, dynamic> printJob,
  ) {
    return executeRouter(
      method: OmniBackendMethods.matrizEnqueuePrintJob,
      arguments: printJob,
    );
  }

  // PDF & OCR
  Future<Map<String, dynamic>> uploadAndProcessPdf(
    Map<String, dynamic> payload,
  ) {
    return executeRouter(
      method: OmniBackendMethods.matrizPdfProcess,
      arguments: payload,
    );
  }

  // Marketing Híbrido & Worker Python
  Future<Map<String, dynamic>> publishHybridMarketingAd(
    Map<String, dynamic> payload,
  ) {
    return executeRouter(
      method: OmniBackendMethods.matrizMarketingPublish,
      arguments: payload,
    );
  }

  Future<Map<String, dynamic>> getMarketingConfigAndRates({
    String userId = '',
    String ownerSessionToken = '',
    String ownerEmail = '',
  }) {
    return executeRouter(
      method: OmniBackendMethods.matrizMarketingGetConfig,
      arguments: {
        if (userId.isNotEmpty) 'user_id': userId,
        if (ownerSessionToken.isNotEmpty) 'session_token': ownerSessionToken,
        if (ownerSessionToken.isNotEmpty)
          'owner_session_token': ownerSessionToken,
        if (ownerEmail.isNotEmpty) 'email': ownerEmail,
        if (ownerEmail.isNotEmpty) 'owner_email': ownerEmail,
      },
    );
  }

  Future<Map<String, dynamic>> getMarketingUserOAuthUrl({
    required String userId,
    required String channelId,
    String redirectUri = '',
  }) {
    return executeRouter(
      method: OmniBackendMethods.matrizMarketingUserOAuthUrl,
      arguments: {
        'user_id': userId,
        'channel_id': channelId,
        if (redirectUri.isNotEmpty) 'redirect_uri': redirectUri,
      },
    );
  }

  Future<Map<String, dynamic>> connectMarketingUserChannel({
    required String userId,
    required String channelId,
    required String action, // 'connect' | 'disconnect' | 'oauth_callback'
    Map<String, dynamic> credentials = const {},
    String accountLabel = '',
    String code = '',
    String redirectUri = '',
  }) {
    return executeRouter(
      method: OmniBackendMethods.matrizMarketingUserConnect,
      arguments: {
        'user_id': userId,
        'channel_id': channelId,
        'action': action,
        'credentials': credentials,
        if (accountLabel.isNotEmpty) 'account_label': accountLabel,
        if (code.isNotEmpty) 'code': code,
        if (redirectUri.isNotEmpty) 'redirect_uri': redirectUri,
      },
    );
  }

  Future<Map<String, dynamic>> listMarketingUserConnections({
    required String userId,
  }) {
    return executeRouter(
      method: OmniBackendMethods.matrizMarketingUserConnections,
      arguments: {'user_id': userId},
    );
  }

  Future<Map<String, dynamic>> syncHotmartProducts({
    String userId = '',
    bool asOwner = false,
    String ownerSessionToken = '',
    String ownerEmail = '',
  }) {
    return executeRouter(
      method: OmniBackendMethods.matrizHotmartSyncProducts,
      arguments: {
        if (userId.isNotEmpty) 'user_id': userId,
        'source_owner': asOwner ? 'app_owner' : 'user',
        if (ownerSessionToken.isNotEmpty)
          'owner_session_token': ownerSessionToken,
        if (ownerEmail.isNotEmpty) 'owner_email': ownerEmail,
      },
    );
  }

  // Crédito / Bureaus
  Future<Map<String, dynamic>> queryCreditBureau({
    required String documentNumber,
    required String providerId,
    required String userId,
  }) {
    return executeRouter(
      method: OmniBackendMethods.matrizCreditBureauLookup,
      arguments: {
        'document': documentNumber,
        'provider_id': providerId,
        'user_id': userId,
      },
    );
  }

  // Live Help / IA Proxy Seguro
  Future<Map<String, dynamic>> invokeHelpLiveSession(
    Map<String, dynamic> payload,
  ) {
    return executeRouter(
      method: OmniBackendMethods.matrizHelpLiveBridge,
      arguments: payload,
    );
  }

  // Governança Exclusiva do Dono (wp-admin) — Catálogo de APIs, Margens, Pedidos & Taxas de Marketing
  Future<Map<String, dynamic>> getOwnerApiCatalog({
    String ownerSessionToken = '',
    String email = '',
  }) {
    return executeRouter(
      method: OmniBackendMethods.matrizGetOwnerApiCatalog,
      arguments: {
        if (ownerSessionToken.isNotEmpty) 'session_token': ownerSessionToken,
        if (ownerSessionToken.isNotEmpty) 'owner_session_token': ownerSessionToken,
        if (email.isNotEmpty) 'email': email,
        if (email.isNotEmpty) 'owner_email': email,
      },
    );
  }

  Future<Map<String, dynamic>> saveOwnerApiCatalog(
    Map<String, dynamic> payload,
  ) {
    return executeRouter(
      method: OmniBackendMethods.matrizSaveOwnerApiCatalog,
      arguments: payload,
    );
  }

  Future<Map<String, dynamic>> listUpgradeOrdersForOwner({
    String ownerSessionToken = '',
    String email = '',
  }) {
    return executeRouter(
      method: OmniBackendMethods.matrizListUpgradeOrders,
      arguments: {
        if (ownerSessionToken.isNotEmpty) 'session_token': ownerSessionToken,
        if (ownerSessionToken.isNotEmpty) 'owner_session_token': ownerSessionToken,
        if (email.isNotEmpty) 'email': email,
        if (email.isNotEmpty) 'owner_email': email,
      },
    );
  }

  Future<Map<String, dynamic>> saveOwnerMarketingConfig(
    Map<String, dynamic> payload,
  ) {
    return executeRouter(
      method: OmniBackendMethods.matrizSaveMarketingConfig,
      arguments: payload,
    );
  }

  // =========================================================================
  // CONTRATOS NEXUS SUPER CLASSIFICADOS (Anúncios, Propostas, Visitas, Vitrines)
  // =========================================================================
  Future<Map<String, dynamic>> upsertClassifiedListing(
    Map<String, dynamic> listingJson,
  ) {
    return executeRouter(
      method: ClassifiedsBackendMethods.listingUpsert,
      arguments: listingJson,
    );
  }

  Future<Map<String, dynamic>> searchClassifiedListings(
    Map<String, dynamic> filters,
  ) {
    return executeRouter(
      method: ClassifiedsBackendMethods.listingSearch,
      arguments: filters,
    );
  }

  Future<Map<String, dynamic>> createListingBoost(
    Map<String, dynamic> boostOrderJson,
  ) {
    return executeRouter(
      method: ClassifiedsBackendMethods.listingBoost,
      arguments: boostOrderJson,
    );
  }

  Future<Map<String, dynamic>> submitProposalOffer(
    Map<String, dynamic> proposalJson,
  ) {
    return executeRouter(
      method: ClassifiedsBackendMethods.proposalSubmit,
      arguments: proposalJson,
    );
  }

  Future<Map<String, dynamic>> respondProposalOffer(
    Map<String, dynamic> proposalResponseJson,
  ) {
    return executeRouter(
      method: ClassifiedsBackendMethods.proposalRespond,
      arguments: proposalResponseJson,
    );
  }

  Future<Map<String, dynamic>> scheduleVisitInspection(
    Map<String, dynamic> visitJson,
  ) {
    return executeRouter(
      method: ClassifiedsBackendMethods.visitSchedule,
      arguments: visitJson,
    );
  }

  Future<Map<String, dynamic>> toggleWatchlistFavorite(
    Map<String, dynamic> favoritePayload,
  ) {
    return executeRouter(
      method: ClassifiedsBackendMethods.favoriteToggle,
      arguments: favoritePayload,
    );
  }

  Future<Map<String, dynamic>> saveSearchAlertRule(
    Map<String, dynamic> alertJson,
  ) {
    return executeRouter(
      method: ClassifiedsBackendMethods.alertSave,
      arguments: alertJson,
    );
  }

  Future<Map<String, dynamic>> upsertSellerStorefront(
    Map<String, dynamic> storefrontJson,
  ) {
    return executeRouter(
      method: ClassifiedsBackendMethods.storefrontUpsert,
      arguments: storefrontJson,
    );
  }

  Future<Map<String, dynamic>> upsertStockBatch(
    Map<String, dynamic> batchJson,
  ) {
    return executeRouter(
      method: ClassifiedsBackendMethods.stockBatchUpsert,
      arguments: batchJson,
    );
  }

  Future<Map<String, dynamic>> submitModerationReport(
    Map<String, dynamic> reportJson,
  ) {
    return executeRouter(
      method: ClassifiedsBackendMethods.moderationReport,
      arguments: reportJson,
    );
  }

  Future<Map<String, dynamic>> saveWeatherAdvisory(
    Map<String, dynamic> advisoryJson,
  ) {
    return executeRouter(
      method: ClassifiedsBackendMethods.weatherAdvisory,
      arguments: advisoryJson,
    );
  }

  // RTDB bridge
  Future<void> syncRtdb(String path, Map<String, dynamic> value) {
    return backend.syncToFirebaseRtdb(path, value);
  }

  Future<dynamic> readRtdb(String path) {
    return backend.readFromFirebaseRtdb(path);
  }
}
