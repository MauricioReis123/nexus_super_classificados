import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'backends_service.dart';
import 'entitlements_and_billing_service.dart';
import 'ponte_sincronizacao_service.dart';
import 'segment_context_service.dart';
import 'seguranca_acesso_service.dart';

/// Item público exibido ao usuário final no fluxo de Upgrade.
/// Não contém custos brutos das APIs, chaves nem margens de lucro do dono.
class PublicUpgradeCapability {
  final String id;
  final String category;
  final String title;
  final String description;
  final double monthlyPrice;
  final double lifetimePrice;
  final bool includedInGlobalDefault;
  final bool enabledByOwner;

  const PublicUpgradeCapability({
    required this.id,
    required this.category,
    required this.title,
    required this.description,
    required this.monthlyPrice,
    required this.lifetimePrice,
    required this.includedInGlobalDefault,
    required this.enabledByOwner,
  });

  factory PublicUpgradeCapability.fromJson(Map<String, dynamic> json) {
    return PublicUpgradeCapability(
      id: (json['id'] ?? '').toString(),
      category: (json['category'] ?? 'geral').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      monthlyPrice: (json['monthly_price'] as num?)?.toDouble() ?? 0.0,
      lifetimePrice: (json['lifetime_price'] as num?)?.toDouble() ?? 0.0,
      includedInGlobalDefault: json['included_in_global_default'] != false,
      enabledByOwner: json['enabled_by_owner'] != false,
    );
  }
}

class PublicUpgradeCatalog {
  final bool customizableMode; // true = usuário escolhe capacidades | false = preço global único
  final double appBaseMonthlyPrice;
  final double appBaseLifetimePrice;
  final double globalBundleMonthlyPrice;
  final double globalBundleLifetimePrice;
  final String currencyCode;
  final List<PublicUpgradeCapability> capabilities;

  const PublicUpgradeCatalog({
    this.customizableMode = true,
    this.appBaseMonthlyPrice = 49.90,
    this.appBaseLifetimePrice = 499.00,
    this.globalBundleMonthlyPrice = 99.90,
    this.globalBundleLifetimePrice = 999.00,
    this.currencyCode = 'BRL',
    this.capabilities = const [],
  });

  factory PublicUpgradeCatalog.fromJson(Map<String, dynamic> json) {
    final rawCaps = json['capabilities'];
    final caps = rawCaps is List
        ? rawCaps
            .whereType<Map>()
            .map((e) => PublicUpgradeCapability.fromJson(
                  Map<String, dynamic>.from(e),
                ))
            .where((c) => c.enabledByOwner)
            .toList()
        : const <PublicUpgradeCapability>[];
    return PublicUpgradeCatalog(
      customizableMode: json['upgrade_mode'] != 'default_global',
      appBaseMonthlyPrice:
          (json['app_base_monthly_price'] as num?)?.toDouble() ?? 49.90,
      appBaseLifetimePrice:
          (json['app_base_lifetime_price'] as num?)?.toDouble() ?? 499.00,
      globalBundleMonthlyPrice:
          (json['global_bundle_monthly_price'] as num?)?.toDouble() ?? 99.90,
      globalBundleLifetimePrice:
          (json['global_bundle_lifetime_price'] as num?)?.toDouble() ?? 999.00,
      currencyCode: (json['currency_code'] ?? 'BRL').toString(),
      capabilities: caps,
    );
  }

  /// Pré-visualização de valor para o usuário (nunca substitui a validação server-side no checkout).
  double previewTotal({
    required bool isLifetime,
    required Set<String> selectedCapabilityIds,
  }) {
    if (!customizableMode) {
      return isLifetime ? globalBundleLifetimePrice : globalBundleMonthlyPrice;
    }
    var total = isLifetime ? appBaseLifetimePrice : appBaseMonthlyPrice;
    for (final cap in capabilities) {
      if (selectedCapabilityIds.contains(cap.id)) {
        total += isLifetime ? cap.lifetimePrice : cap.monthlyPrice;
      }
    }
    return double.parse(total.toStringAsFixed(2));
  }
}

class UpgradeCheckoutOrder {
  final String orderId;
  final String status;
  final double serverTotalAmount;
  final String currencyCode;
  final String billingCycle;
  final String pixQrCode;
  final String pixCopyPaste;
  final String checkoutUrl;
  final List<String> capabilities;

  const UpgradeCheckoutOrder({
    required this.orderId,
    required this.status,
    required this.serverTotalAmount,
    required this.currencyCode,
    required this.billingCycle,
    this.pixQrCode = '',
    this.pixCopyPaste = '',
    this.checkoutUrl = '',
    this.capabilities = const [],
  });

  factory UpgradeCheckoutOrder.fromJson(Map<String, dynamic> json) {
    final rawCaps = json['selected_capabilities'];
    return UpgradeCheckoutOrder(
      orderId: (json['order_id'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      serverTotalAmount:
          (json['server_total_amount'] as num?)?.toDouble() ?? 0.0,
      currencyCode: (json['currency_code'] ?? 'BRL').toString(),
      billingCycle: (json['billing_cycle'] ?? 'monthly').toString(),
      pixQrCode: (json['pix_qr_code'] ?? '').toString(),
      pixCopyPaste: (json['pix_copy_paste'] ?? '').toString(),
      checkoutUrl: (json['checkout_url'] ?? '').toString(),
      capabilities: rawCaps is List
          ? rawCaps.map((e) => e.toString()).toList()
          : const [],
    );
  }
}

class RegionalConsentRecord {
  final String countryCode;
  final String legalFramework;
  final bool acceptedTerms;
  final bool acceptedPrivacy;
  final bool acceptedLiveAiCameraMic;
  final bool acceptedCreditLookup;
  final int acceptedAtMs;

  const RegionalConsentRecord({
    required this.countryCode,
    required this.legalFramework,
    required this.acceptedTerms,
    required this.acceptedPrivacy,
    required this.acceptedLiveAiCameraMic,
    required this.acceptedCreditLookup,
    required this.acceptedAtMs,
  });

  Map<String, dynamic> toJson() => {
        'country_code': countryCode,
        'legal_framework': legalFramework,
        'accepted_terms': acceptedTerms,
        'accepted_privacy': acceptedPrivacy,
        'accepted_live_ai_camera_mic': acceptedLiveAiCameraMic,
        'accepted_credit_lookup': acceptedCreditLookup,
        'accepted_at_ms': acceptedAtMs,
      };
}

/// Serviço 13 — Compliance Regional (LGPD/GDPR/CCPA/Aceites) + Fluxo Interativo de Upgrade Seguro.
class CompilanceService extends ChangeNotifier {
  static const String _consentStorageKey = 'omni_regional_consents_v1';

  final BackendsService _backends;
  final SegmentContextService _segmentContext;
  final EntitlementsAndBillingService _entitlements;
  final SegurancaAcessoService _security;

  PublicUpgradeCatalog _catalog = _defaultFallbackPublicCatalog();
  UpgradeCheckoutOrder? _lastOrder;
  final Map<String, RegionalConsentRecord> _consents = {};
  bool _loadingCatalog = false;

  CompilanceService({
    required BackendsService backends,
    required SegmentContextService segmentContext,
    required EntitlementsAndBillingService entitlements,
    required SegurancaAcessoService security,
  })  : _backends = backends,
        _segmentContext = segmentContext,
        _entitlements = entitlements,
        _security = security;

  PublicUpgradeCatalog get catalog => _catalog;
  UpgradeCheckoutOrder? get lastOrder => _lastOrder;
  bool get loadingCatalog => _loadingCatalog;

  RegionalConsentRecord? consentForCountry(String countryCode) {
    return _consents[countryCode.trim().toUpperCase()];
  }

  static String legalFrameworkForCountry(String countryCode) {
    switch (countryCode.trim().toUpperCase()) {
      case 'BR':
        return 'LGPD (Lei 13.709/2018) + Marco Civil da Internet';
      case 'US':
        return 'CCPA / CPRA + FTC Consumer Safeguards';
      case 'GB':
        return 'UK GDPR + Data Protection Act 2018';
      case 'PT':
      case 'ES':
      case 'DE':
      case 'FR':
      case 'IT':
        return 'GDPR (EU 2016/679)';
      case 'AR':
        return 'Ley 25.326 (Protección de Datos Personales)';
      case 'AE':
        return 'UAE Federal Decree-Law No. 45/2021';
      case 'JP':
        return 'APPI (Act on Protection of Personal Information)';
      default:
        return 'Framework Internacional de Privacidade & Consentimento Explícito';
    }
  }

  Future<void> initialize({required String userId}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('${_consentStorageKey}_$userId');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((key, val) {
            if (val is Map) {
              final m = Map<String, dynamic>.from(val);
              _consents[key.toString()] = RegionalConsentRecord(
                countryCode: key.toString(),
                legalFramework: (m['legal_framework'] ?? '').toString(),
                acceptedTerms: m['accepted_terms'] == true,
                acceptedPrivacy: m['accepted_privacy'] == true,
                acceptedLiveAiCameraMic:
                    m['accepted_live_ai_camera_mic'] == true,
                acceptedCreditLookup: m['accepted_credit_lookup'] == true,
                acceptedAtMs: (m['accepted_at_ms'] as num?)?.toInt() ?? 0,
              );
            }
          });
        }
      }
    } catch (_) {}
    await loadPublicUpgradeCatalog(userId: userId);
  }

  Future<void> recordConsent({
    required String userId,
    required String countryCode,
    required bool acceptedTerms,
    required bool acceptedPrivacy,
    bool acceptedLiveAiCameraMic = false,
    bool acceptedCreditLookup = false,
  }) async {
    final cc = countryCode.trim().toUpperCase();
    final record = RegionalConsentRecord(
      countryCode: cc,
      legalFramework: legalFrameworkForCountry(cc),
      acceptedTerms: acceptedTerms,
      acceptedPrivacy: acceptedPrivacy,
      acceptedLiveAiCameraMic: acceptedLiveAiCameraMic,
      acceptedCreditLookup: acceptedCreditLookup,
      acceptedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    _consents[cc] = record;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '${_consentStorageKey}_$userId',
        jsonEncode(_consents.map((k, v) => MapEntry(k, v.toJson()))),
      );
    } catch (_) {}

    await _backends.syncRtdb(
      PonteSincronizacaoService.pathComplianceConsent(userId, cc),
      record.toJson(),
    );
    await _security.logSecurityEvent(
      action: 'compliance_consent_recorded',
      resourceType: 'compliance',
      resourceId: '${userId}_$cc',
      metadata: record.toJson(),
    );
    notifyListeners();
  }

  /// Carrega apenas o catálogo público (sem expor custos brutos das APIs, chaves nem margens do dono).
  Future<PublicUpgradeCatalog> loadPublicUpgradeCatalog({
    String userId = '',
  }) async {
    _loadingCatalog = true;
    notifyListeners();
    try {
      final resp = await _backends.getPublicUpgradeCatalog(
        userId: userId,
        segmentId: _segmentContext.profile.segmentId,
      );
      if (resp['success'] == true && resp['data'] is Map) {
        _catalog = PublicUpgradeCatalog.fromJson(
          Map<String, dynamic>.from(resp['data'] as Map),
        );
      }
    } catch (_) {}
    _loadingCatalog = false;
    notifyListeners();
    return _catalog;
  }

  /// Cria pedido de Upgrade com cálculo e validação 100% no servidor PHP + integração Mercado Pago.
  Future<UpgradeCheckoutOrder?> startInteractiveUpgradeCheckout({
    required String userId,
    required String userEmail,
    required bool isLifetime,
    required Set<String> selectedCapabilityIds,
    String paymentMethod = 'pix',
  }) async {
    final authorized = await _security.authorizeCriticalOperation(
      operationKey: 'start_upgrade_checkout',
      reason: 'Autorizar contratação de upgrade na plataforma',
      metadata: {
        'billing_cycle': isLifetime ? 'lifetime' : 'monthly',
        'capabilities_count': selectedCapabilityIds.length,
      },
    );
    if (!authorized) return null;

    final billingCycle = isLifetime ? 'lifetime' : 'monthly';
    final resp = await _backends.quoteAndCreateUpgradeCheckout(
      userId: userId,
      userEmail: userEmail,
      billingCycle: billingCycle,
      selectedCapabilities: selectedCapabilityIds.toList(),
      paymentMethod: paymentMethod,
      ownerSessionToken: _security.ownerSessionToken,
    );
    if (resp['success'] == true && resp['data'] is Map) {
      _lastOrder = UpgradeCheckoutOrder.fromJson(
        Map<String, dynamic>.from(resp['data'] as Map),
      );
      if (_lastOrder!.status == 'approved' ||
          _lastOrder!.status == 'owner_bypass_approved') {
        await _entitlements.applyServerUnlockedUpgrade(
          tier: isLifetime
              ? SubscriptionPlanTier.lifetime
              : SubscriptionPlanTier.monthly,
          capabilities: selectedCapabilityIds,
          expiresAt: isLifetime
              ? null
              : DateTime.now().add(const Duration(days: 30)),
        );
      }
      notifyListeners();
      return _lastOrder;
    }
    return null;
  }

  Future<bool> checkAndConfirmOrderPayment({
    required String orderId,
    required String userId,
  }) async {
    final resp = await _backends.confirmUpgradePayment(
      orderId: orderId,
      userId: userId,
    );
    if (resp['success'] == true && resp['data'] is Map) {
      final order = UpgradeCheckoutOrder.fromJson(
        Map<String, dynamic>.from(resp['data'] as Map),
      );
      _lastOrder = order;
      if (order.status == 'approved' || order.status == 'paid') {
        final isLife = order.billingCycle == 'lifetime';
        await _entitlements.applyServerUnlockedUpgrade(
          tier: isLife
              ? SubscriptionPlanTier.lifetime
              : SubscriptionPlanTier.monthly,
          capabilities: order.capabilities.toSet(),
          expiresAt: isLife
              ? null
              : DateTime.now().add(const Duration(days: 30)),
        );
        notifyListeners();
        return true;
      }
    }
    return false;
  }

  static PublicUpgradeCatalog _defaultFallbackPublicCatalog() {
    return const PublicUpgradeCatalog(
      customizableMode: true,
      appBaseMonthlyPrice: 49.90,
      appBaseLifetimePrice: 499.00,
      globalBundleMonthlyPrice: 129.90,
      globalBundleLifetimePrice: 1190.00,
      currencyCode: 'BRL',
      capabilities: [
        PublicUpgradeCapability(
          id: 'cap_live_ai',
          category: 'IA ao Vivo & Suporte',
          title: 'Ajuda Live (Câmera + Voz ao Vivo)',
          description:
              'Assistente Live interativo dentro da Ajuda com leitura de câmera interna e modo campo.',
          monthlyPrice: 29.90,
          lifetimePrice: 299.00,
          includedInGlobalDefault: true,
          enabledByOwner: true,
        ),
        PublicUpgradeCapability(
          id: 'cap_voice_tts',
          category: 'Voz Neural',
          title: 'Voz Ultra-Realista (TTS Neural)',
          description:
              'Síntese de voz neural realista aplicada em avisos, suporte e leitura passo a passo.',
          monthlyPrice: 19.90,
          lifetimePrice: 199.00,
          includedInGlobalDefault: true,
          enabledByOwner: true,
        ),
        PublicUpgradeCapability(
          id: 'cap_ai_general',
          category: 'Inteligência Artificial',
          title: 'IA Geral & Copywriting Multicanal',
          description:
              'Geração de textos comerciais, resumos, diagnósticos e automações inteligentes.',
          monthlyPrice: 24.90,
          lifetimePrice: 249.00,
          includedInGlobalDefault: true,
          enabledByOwner: true,
        ),
        PublicUpgradeCapability(
          id: 'cap_credit_bureaus',
          category: 'Crédito & Risco',
          title: 'Análise de Crédito & Bureaus (CPF/CNPJ)',
          description:
              'Predição inteligente e consultas sob demanda em bureaus de crédito oficiais.',
          monthlyPrice: 34.90,
          lifetimePrice: 349.00,
          includedInGlobalDefault: true,
          enabledByOwner: true,
        ),
        PublicUpgradeCapability(
          id: 'cap_fiscal_cnpj',
          category: 'Fiscal & CNPJ',
          title: 'Emissão Fiscal, SEFAZ & CNPJ Enriquecido',
          description:
              'Automação de notas, validação fiscal e dados cadastrais empresariais completos.',
          monthlyPrice: 29.90,
          lifetimePrice: 299.00,
          includedInGlobalDefault: true,
          enabledByOwner: true,
        ),
        PublicUpgradeCapability(
          id: 'cap_maps_pro',
          category: 'Mapas & Rotas',
          title: 'Mapas Premium & Geocodificação Avançada',
          description:
              'Camadas comerciais, matriz de distância avançada e autocompletar premium.',
          monthlyPrice: 19.90,
          lifetimePrice: 199.00,
          includedInGlobalDefault: true,
          enabledByOwner: true,
        ),
        PublicUpgradeCapability(
          id: 'cap_messaging_pro',
          category: 'Mensageria',
          title: 'WhatsApp Oficial & SMS Transacional',
          description:
              'Disparo automatizado de confirmações, alertas e funis de relacionamento.',
          monthlyPrice: 29.90,
          lifetimePrice: 299.00,
          includedInGlobalDefault: true,
          enabledByOwner: true,
        ),
        PublicUpgradeCapability(
          id: 'cap_ocr_vision',
          category: 'Visão & OCR',
          title: 'OCR Cloud & Leitura Documental Pro',
          description:
              'Extração avançada de PDFs, laudos, faturas e documentos complexos.',
          monthlyPrice: 19.90,
          lifetimePrice: 199.00,
          includedInGlobalDefault: true,
          enabledByOwner: true,
        ),
        PublicUpgradeCapability(
          id: 'cap_marketing_pro',
          category: 'Marketing Híbrido',
          title: 'Publicador Multicanal & RPA Integrado',
          description:
              'Publicação em portais, redes sociais e automação inteligente de anúncios.',
          monthlyPrice: 39.90,
          lifetimePrice: 399.00,
          includedInGlobalDefault: true,
          enabledByOwner: true,
        ),
      ],
    );
  }
}
