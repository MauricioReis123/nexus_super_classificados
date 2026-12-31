import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'ai_engine_service.dart';
import 'backends_service.dart';
import 'entitlements_and_billing_service.dart';
import 'ponte_sincronizacao_service.dart';
import 'segment_context_service.dart';
import 'seguranca_acesso_service.dart';

enum MarketingSourceOwner {
  user,
  appOwner,
}

enum MarketingDispatchMode {
  officialApi,
  pythonBrowserRpa,
  directInApp,
  osShareSheet,
}

enum MarketingJobStatus {
  queued,
  publishedOfficialApi,
  rpaCompleted,
  throttledWait,
  requiresAction,
  failed,
}

enum WhatsAppBroadcastMode {
  disabled,
  manualContacts,
  allContacts,
  automatedFunnel,
}

String dispatchModeToWire(MarketingDispatchMode mode) {
  switch (mode) {
    case MarketingDispatchMode.officialApi:
      return 'official_api';
    case MarketingDispatchMode.pythonBrowserRpa:
      return 'python_browser_rpa';
    case MarketingDispatchMode.directInApp:
      return 'direct_in_app';
    case MarketingDispatchMode.osShareSheet:
      return 'os_share_sheet';
  }
}

MarketingDispatchMode dispatchModeFromWire(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'python_browser_rpa':
      return MarketingDispatchMode.pythonBrowserRpa;
    case 'direct_in_app':
      return MarketingDispatchMode.directInApp;
    case 'os_share_sheet':
      return MarketingDispatchMode.osShareSheet;
    case 'official_api':
    default:
      return MarketingDispatchMode.officialApi;
  }
}

class MarketingChannelOption {
  final String id;
  final String label;
  final String groupLabel;
  final MarketingDispatchMode defaultMode;
  final bool supportsOfficialApi;
  final bool supportsRpa;
  final bool isPaidTraffic;
  final bool enabled;
  final bool oauthReady;
  final double configurableFee;
  final double rpaFee;
  final List<String> credentialFields;
  final List<MarketingEntityKind> recommendedKinds;

  const MarketingChannelOption({
    required this.id,
    required this.label,
    required this.groupLabel,
    required this.defaultMode,
    this.supportsOfficialApi = true,
    this.supportsRpa = true,
    this.isPaidTraffic = false,
    this.enabled = true,
    this.oauthReady = false,
    this.configurableFee = 0.0,
    double? rpaFee,
    this.credentialFields = const [],
    required this.recommendedKinds,
  }) : rpaFee = rpaFee ?? configurableFee;

  double feeForMode(MarketingDispatchMode mode) {
    if (mode == MarketingDispatchMode.directInApp) return 0.0;
    if (mode == MarketingDispatchMode.pythonBrowserRpa && supportsRpa) {
      return rpaFee;
    }
    return configurableFee;
  }

  MarketingChannelOption copyWith({
    MarketingDispatchMode? defaultMode,
    bool? supportsOfficialApi,
    bool? supportsRpa,
    bool? enabled,
    bool? oauthReady,
    double? configurableFee,
    double? rpaFee,
    List<String>? credentialFields,
    List<MarketingEntityKind>? recommendedKinds,
  }) {
    return MarketingChannelOption(
      id: id,
      label: label,
      groupLabel: groupLabel,
      defaultMode: defaultMode ?? this.defaultMode,
      supportsOfficialApi: supportsOfficialApi ?? this.supportsOfficialApi,
      supportsRpa: supportsRpa ?? this.supportsRpa,
      isPaidTraffic: isPaidTraffic,
      enabled: enabled ?? this.enabled,
      oauthReady: oauthReady ?? this.oauthReady,
      configurableFee: configurableFee ?? this.configurableFee,
      rpaFee: rpaFee ?? this.rpaFee,
      credentialFields: credentialFields ?? this.credentialFields,
      recommendedKinds: recommendedKinds ?? this.recommendedKinds,
    );
  }
}

class MarketingCampaignRecord {
  final String jobId;
  final String title;
  final String copyText;
  final MarketingEntityKind entityKind;
  final MarketingSourceOwner sourceOwner;
  final List<String> selectedChannels;
  final double totalPublicationFees;
  final double paidMediaBudget;
  final MarketingJobStatus status;
  final Map<String, String> perChannelStatus;
  final Map<String, String> perChannelDetails;
  final Map<String, String> perChannelExternalUrls;
  final DateTime createdAt;

  const MarketingCampaignRecord({
    required this.jobId,
    required this.title,
    required this.copyText,
    required this.entityKind,
    required this.sourceOwner,
    required this.selectedChannels,
    required this.totalPublicationFees,
    required this.paidMediaBudget,
    required this.status,
    this.perChannelStatus = const {},
    this.perChannelDetails = const {},
    this.perChannelExternalUrls = const {},
    required this.createdAt,
  });
}

/// Serviço 20 — Nexus Super Classificados: Inteligência de Marketing & Publicador Híbrido Multicanal (31 Plataformas Reais 2026).
class InteligenceMarketingService extends ChangeNotifier {
  static const MethodChannel _hwChannel =
      MethodChannel('nexus.classificados/hardware');

  static const List<MarketingChannelOption> defaultChannelCatalog = [
    MarketingChannelOption(
      id: 'app_direct_marketplace',
      label: 'Vitrine / Marketplace Direto do App',
      groupLabel: 'Direto no Aplicativo',
      defaultMode: MarketingDispatchMode.directInApp,
      supportsOfficialApi: false,
      supportsRpa: false,
      configurableFee: 0.0,
      rpaFee: 0.0,
      recommendedKinds: MarketingEntityKind.values,
    ),
    MarketingChannelOption(
      id: 'olx',
      label: 'OLX Brasil (Classificados)',
      groupLabel: 'Classificados Gerais',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 7.90,
      rpaFee: 9.90,
      recommendedKinds: [
        MarketingEntityKind.vehicle,
        MarketingEntityKind.realEstate,
        MarketingEntityKind.product,
        MarketingEntityKind.professionalService,
      ],
    ),
    MarketingChannelOption(
      id: 'facebook_marketplace',
      label: 'Facebook Marketplace & Commerce',
      groupLabel: 'Classificados & Social',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 6.90,
      rpaFee: 7.90,
      recommendedKinds: [
        MarketingEntityKind.vehicle,
        MarketingEntityKind.realEstate,
        MarketingEntityKind.product,
        MarketingEntityKind.localFoodRetail,
      ],
    ),
    MarketingChannelOption(
      id: 'instagram_graph',
      label: 'Instagram (Feed / Reels / Stories)',
      groupLabel: 'Redes Sociais & SEO',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 6.90,
      rpaFee: 8.90,
      recommendedKinds: [
        MarketingEntityKind.vehicle,
        MarketingEntityKind.realEstate,
        MarketingEntityKind.localFoodRetail,
        MarketingEntityKind.professionalService,
        MarketingEntityKind.course,
        MarketingEntityKind.product,
        MarketingEntityKind.institutional,
      ],
    ),
    MarketingChannelOption(
      id: 'linkedin',
      label: 'LinkedIn (Posts REST API / Company Page)',
      groupLabel: 'Redes Sociais & B2B',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 6.90,
      rpaFee: 8.90,
      recommendedKinds: [
        MarketingEntityKind.serviceB2B,
        MarketingEntityKind.professionalService,
        MarketingEntityKind.course,
        MarketingEntityKind.institutional,
        MarketingEntityKind.realEstate,
      ],
    ),
    MarketingChannelOption(
      id: 'google_business_profile',
      label: 'Google Perfil da Empresa (Maps/Local)',
      groupLabel: 'Local & SEO',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 5.90,
      rpaFee: 7.90,
      recommendedKinds: [
        MarketingEntityKind.localFoodRetail,
        MarketingEntityKind.professionalService,
        MarketingEntityKind.serviceB2B,
        MarketingEntityKind.vehicle,
        MarketingEntityKind.realEstate,
        MarketingEntityKind.institutional,
      ],
    ),
    MarketingChannelOption(
      id: 'mercado_livre',
      label: 'Mercado Livre',
      groupLabel: 'Marketplaces',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 12.90,
      rpaFee: 14.90,
      recommendedKinds: [
        MarketingEntityKind.product,
        MarketingEntityKind.vehicle,
      ],
    ),
    MarketingChannelOption(
      id: 'tiktok_publish',
      label: 'TikTok / TikTok Shop (API v2)',
      groupLabel: 'Vídeos Curtos',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 7.90,
      rpaFee: 9.90,
      recommendedKinds: [
        MarketingEntityKind.localFoodRetail,
        MarketingEntityKind.product,
        MarketingEntityKind.vehicle,
        MarketingEntityKind.course,
        MarketingEntityKind.institutional,
      ],
    ),
    MarketingChannelOption(
      id: 'hotmart',
      label: 'Hotmart (Produtos, Ofertas & Club API)',
      groupLabel: 'Infoprodutos & Cursos',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 4.90,
      rpaFee: 7.90,
      recommendedKinds: [
        MarketingEntityKind.course,
        MarketingEntityKind.professionalService,
        MarketingEntityKind.institutional,
      ],
    ),
    MarketingChannelOption(
      id: 'kiwify',
      label: 'Kiwify (Infoprodutos & API v1)',
      groupLabel: 'Infoprodutos & Cursos',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 4.90,
      rpaFee: 7.90,
      recommendedKinds: [
        MarketingEntityKind.course,
        MarketingEntityKind.professionalService,
      ],
    ),
    MarketingChannelOption(
      id: 'eduzz',
      label: 'Eduzz (MyEduzz API v1)',
      groupLabel: 'Infoprodutos & Cursos',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 4.90,
      rpaFee: 7.90,
      recommendedKinds: [
        MarketingEntityKind.course,
        MarketingEntityKind.professionalService,
      ],
    ),
    MarketingChannelOption(
      id: 'webmotors',
      label: 'Webmotors',
      groupLabel: 'Portais Automotivos',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 16.90,
      rpaFee: 19.90,
      recommendedKinds: [MarketingEntityKind.vehicle],
    ),
    MarketingChannelOption(
      id: 'icarros',
      label: 'iCarros',
      groupLabel: 'Portais Automotivos',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 14.90,
      rpaFee: 16.90,
      recommendedKinds: [MarketingEntityKind.vehicle],
    ),
    MarketingChannelOption(
      id: 'mobiauto',
      label: 'Mobiauto',
      groupLabel: 'Portais Automotivos',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 12.90,
      rpaFee: 14.90,
      recommendedKinds: [MarketingEntityKind.vehicle],
    ),
    MarketingChannelOption(
      id: 'zap_imoveis',
      label: 'ZAP Imóveis (CanalPro)',
      groupLabel: 'Portais Imobiliários',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 21.90,
      rpaFee: 24.90,
      recommendedKinds: [MarketingEntityKind.realEstate],
    ),
    MarketingChannelOption(
      id: 'vivareal',
      label: 'VivaReal (CanalPro)',
      groupLabel: 'Portais Imobiliários',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 19.90,
      rpaFee: 22.90,
      recommendedKinds: [MarketingEntityKind.realEstate],
    ),
    MarketingChannelOption(
      id: 'quintoandar',
      label: 'QuintoAndar',
      groupLabel: 'Portais Imobiliários',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 21.90,
      rpaFee: 24.90,
      recommendedKinds: [MarketingEntityKind.realEstate],
    ),
    MarketingChannelOption(
      id: 'imovelweb',
      label: 'Imovelweb (Navent API)',
      groupLabel: 'Portais Imobiliários',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 17.90,
      rpaFee: 19.90,
      recommendedKinds: [MarketingEntityKind.realEstate],
    ),
    MarketingChannelOption(
      id: 'chaves_na_mao',
      label: 'Chaves na Mão',
      groupLabel: 'Portais Imobiliários',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 12.90,
      rpaFee: 14.90,
      recommendedKinds: [MarketingEntityKind.realEstate],
    ),
    MarketingChannelOption(
      id: 'vagas_com',
      label: 'Vagas.com (Corporativo/Vagas)',
      groupLabel: 'Empregos & B2B',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 12.90,
      rpaFee: 14.90,
      recommendedKinds: [
        MarketingEntityKind.serviceB2B,
        MarketingEntityKind.professionalService,
      ],
    ),
    MarketingChannelOption(
      id: 'infojobs',
      label: 'InfoJobs (Empresas & Oportunidades)',
      groupLabel: 'Empregos & B2B',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 12.90,
      rpaFee: 14.90,
      recommendedKinds: [
        MarketingEntityKind.serviceB2B,
        MarketingEntityKind.professionalService,
      ],
    ),
    MarketingChannelOption(
      id: 'meta_ads',
      label: 'Meta Ads (Tráfego Pago — Opt-in)',
      groupLabel: 'Tráfego Pago (Opcional)',
      defaultMode: MarketingDispatchMode.officialApi,
      supportsRpa: false,
      isPaidTraffic: true,
      configurableFee: 14.90,
      rpaFee: 14.90,
      recommendedKinds: MarketingEntityKind.values,
    ),
    MarketingChannelOption(
      id: 'google_ads',
      label: 'Google Ads (Tráfego Pago — Opt-in)',
      groupLabel: 'Tráfego Pago (Opcional)',
      defaultMode: MarketingDispatchMode.officialApi,
      supportsRpa: false,
      isPaidTraffic: true,
      configurableFee: 14.90,
      rpaFee: 14.90,
      recommendedKinds: MarketingEntityKind.values,
    ),
    MarketingChannelOption(
      id: 'whatsapp_broadcast',
      label: 'WhatsApp (Manual / Contatos / Funil)',
      groupLabel: 'Mensageria Opcional',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 4.90,
      rpaFee: 5.90,
      recommendedKinds: MarketingEntityKind.values,
    ),
    MarketingChannelOption(
      id: 'youtube',
      label: 'YouTube (Data API v3 / Shorts)',
      groupLabel: 'Vídeos & Conteúdo',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 7.90,
      rpaFee: 9.90,
      recommendedKinds: [
        MarketingEntityKind.course,
        MarketingEntityKind.vehicle,
        MarketingEntityKind.realEstate,
        MarketingEntityKind.product,
        MarketingEntityKind.institutional,
      ],
    ),
    MarketingChannelOption(
      id: 'x_twitter',
      label: 'X / Twitter (API v2)',
      groupLabel: 'Redes Sociais & B2B',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 5.90,
      rpaFee: 7.90,
      recommendedKinds: [
        MarketingEntityKind.course,
        MarketingEntityKind.serviceB2B,
        MarketingEntityKind.product,
        MarketingEntityKind.institutional,
      ],
    ),
    MarketingChannelOption(
      id: 'pinterest',
      label: 'Pinterest (API v5 / Catálogos)',
      groupLabel: 'Redes Sociais & SEO',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 5.90,
      rpaFee: 7.90,
      recommendedKinds: [
        MarketingEntityKind.product,
        MarketingEntityKind.realEstate,
        MarketingEntityKind.localFoodRetail,
        MarketingEntityKind.course,
      ],
    ),
    MarketingChannelOption(
      id: 'kwai',
      label: 'Kwai (Open Platform / Vídeos)',
      groupLabel: 'Vídeos Curtos',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 6.90,
      rpaFee: 8.90,
      recommendedKinds: [
        MarketingEntityKind.localFoodRetail,
        MarketingEntityKind.product,
        MarketingEntityKind.vehicle,
        MarketingEntityKind.course,
      ],
    ),
    MarketingChannelOption(
      id: 'shopee',
      label: 'Shopee (Open Platform v2)',
      groupLabel: 'Marketplaces',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 9.90,
      rpaFee: 12.90,
      recommendedKinds: [
        MarketingEntityKind.product,
        MarketingEntityKind.localFoodRetail,
      ],
    ),
    MarketingChannelOption(
      id: 'amazon',
      label: 'Amazon (Selling Partner SP-API)',
      groupLabel: 'Marketplaces',
      defaultMode: MarketingDispatchMode.officialApi,
      configurableFee: 14.90,
      rpaFee: 17.90,
      recommendedKinds: [
        MarketingEntityKind.product,
        MarketingEntityKind.course,
      ],
    ),
    MarketingChannelOption(
      id: 'enjoei',
      label: 'Enjoei (Moda & Bazar)',
      groupLabel: 'Marketplaces',
      defaultMode: MarketingDispatchMode.pythonBrowserRpa,
      configurableFee: 8.90,
      rpaFee: 9.90,
      recommendedKinds: [MarketingEntityKind.product],
    ),
  ];

  final BackendsService _backends;
  final AiEngineService _aiEngine;
  final SegmentContextService _segmentContext;
  final EntitlementsAndBillingService _entitlements;
  final SegurancaAcessoService _security;

  List<MarketingChannelOption> _channels = List<MarketingChannelOption>.from(
    defaultChannelCatalog,
  );
  final List<MarketingCampaignRecord> _campaigns = [];
  bool _busy = false;
  String _activeCopyAiProvider = 'gemini';
  String _pythonWorkerUrl = 'http://127.0.0.1:8090';
  Map<String, Map<String, String>> _ownerCredentials = {};
  Map<String, Map<String, dynamic>> _ratePolicies = {};
  Map<String, Map<String, dynamic>> _userConnections = {};
  List<Map<String, dynamic>> _hotmartProducts = [];

  InteligenceMarketingService({
    required BackendsService backends,
    required AiEngineService aiEngine,
    required SegmentContextService segmentContext,
    required EntitlementsAndBillingService entitlements,
    required SegurancaAcessoService security,
  })  : _backends = backends,
        _aiEngine = aiEngine,
        _segmentContext = segmentContext,
        _entitlements = entitlements,
        _security = security;

  List<MarketingChannelOption> get channels => List.unmodifiable(_channels);
  List<MarketingCampaignRecord> get campaigns => List.unmodifiable(_campaigns);
  bool get busy => _busy;
  String get activeCopyAiProvider => _activeCopyAiProvider;
  String get pythonWorkerUrl => _pythonWorkerUrl;
  Map<String, Map<String, String>> get ownerCredentials => _ownerCredentials;
  Map<String, Map<String, dynamic>> get ratePolicies => _ratePolicies;
  Map<String, Map<String, dynamic>> get userConnections => _userConnections;
  List<Map<String, dynamic>> get hotmartProducts =>
      List.unmodifiable(_hotmartProducts);

  bool isChannelConnectedForUser(String channelId) {
    final c = _userConnections[channelId];
    return c != null && c['connected'] == true;
  }

  bool isChannelGloballyEnabled(String channelId) {
    for (final c in _channels) {
      if (c.id == channelId) return c.enabled;
    }
    return false;
  }

  Future<void> initialize({
    bool asOwner = false,
    String ownerSessionToken = '',
    String ownerEmail = '',
  }) async {
    try {
      final useOwner = asOwner && _security.isOwnerVerified;
      final resp = await _backends.getMarketingConfigAndRates(
        userId: _security.currentUserId,
        ownerSessionToken: useOwner
            ? (ownerSessionToken.isNotEmpty
                ? ownerSessionToken
                : _security.ownerSessionToken)
            : '',
        ownerEmail: useOwner
            ? (ownerEmail.isNotEmpty ? ownerEmail : _security.currentUserEmail)
            : '',
      );
      if (resp['success'] == true && resp['data'] is Map) {
        final data = Map<String, dynamic>.from(resp['data'] as Map);
        final rawProvider = (data['active_copy_ai_provider'] ?? '').toString();
        if (rawProvider.isNotEmpty) _activeCopyAiProvider = rawProvider;

        final wUrl = (data['python_worker_url'] ?? '').toString();
        if (wUrl.isNotEmpty) _pythonWorkerUrl = wUrl;

        final publicCat = data['channel_catalog_public'];
        if (publicCat is List && publicCat.isNotEmpty) {
          final parsed = <MarketingChannelOption>[];
          for (final item in publicCat) {
            if (item is! Map) continue;
            final m = Map<String, dynamic>.from(item);
            final cid = (m['id'] ?? '').toString();
            if (cid.isEmpty) continue;
            final rawKinds = m['recommended_kinds'];
            final kinds = rawKinds is List
                ? rawKinds
                    .map((e) => MarketingEntityKindX.fromWire(e.toString()))
                    .toList()
                : MarketingEntityKind.values;
            final rawCredFields = m['credential_fields'];
            final credFields = rawCredFields is List
                ? rawCredFields.map((e) => e.toString()).toList()
                : const <String>[];

            parsed.add(
              MarketingChannelOption(
                id: cid,
                label: (m['label'] ?? cid).toString(),
                groupLabel: (m['group_label'] ?? '').toString(),
                defaultMode: dispatchModeFromWire(
                  (m['default_mode'] ?? 'official_api').toString(),
                ),
                supportsOfficialApi: m['supports_official_api'] != false,
                supportsRpa: m['supports_rpa'] != false,
                isPaidTraffic: m['is_paid_traffic'] == true,
                enabled: m['enabled'] != false,
                oauthReady: m['oauth_ready'] == true,
                configurableFee:
                    (m['official_api_fee'] as num?)?.toDouble() ?? 0.0,
                rpaFee: (m['rpa_fee'] as num?)?.toDouble(),
                credentialFields: credFields,
                recommendedKinds: kinds,
              ),
            );
          }
          if (parsed.isNotEmpty) _channels = parsed;
        } else {
          final fees = data['channel_fees'];
          final rpaFees = data['channel_rpa_fees'];
          final enabledMap = data['enabled_channels'];
          final modesMap = data['channel_modes'];
          _channels = _channels.map((c) {
            final serverFee = fees is Map ? (fees[c.id] as num?)?.toDouble() : null;
            final serverRpaFee =
                rpaFees is Map ? (rpaFees[c.id] as num?)?.toDouble() : null;
            final isOn = enabledMap is Map && enabledMap.containsKey(c.id)
                ? enabledMap[c.id] == true
                : c.enabled;
            final dm = modesMap is Map && modesMap[c.id] != null
                ? dispatchModeFromWire(modesMap[c.id].toString())
                : c.defaultMode;
            return c.copyWith(
              configurableFee: serverFee,
              rpaFee: serverRpaFee,
              enabled: isOn,
              defaultMode: dm,
            );
          }).toList();
        }

        final uc = data['user_connections'];
        if (uc is Map) {
          _userConnections = uc.map(
            (k, v) => MapEntry(
              k.toString(),
              v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{},
            ),
          );
        }

        if (useOwner && data['official_credentials'] is Map) {
          final rawOc = data['official_credentials'] as Map;
          _ownerCredentials = rawOc.map((k, v) {
            final inner = v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
            return MapEntry(
              k.toString(),
              inner.map((ik, iv) => MapEntry(ik.toString(), (iv ?? '').toString())),
            );
          });
        }
        if (useOwner && data['rate_policies'] is Map) {
          final rawRp = data['rate_policies'] as Map;
          _ratePolicies = rawRp.map(
            (k, v) => MapEntry(
              k.toString(),
              v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{},
            ),
          );
        }
      }
    } catch (_) {}
    notifyListeners();
  }

  /// Retorna canais recomendados para o tipo selecionado (filtrando desabilitados para usuário final).
  List<MarketingChannelOption> channelsForEntityKind(
    MarketingEntityKind kind, {
    bool includeDisabled = false,
  }) {
    return _channels
        .where(
          (c) =>
              (includeDisabled || c.enabled) &&
              c.recommendedKinds.contains(kind),
        )
        .toList(growable: false);
  }

  /// Soma estratégica reativa (+) e (-), respeitando taxa da API Oficial vs RPA por canal.
  double calculateTotalFees(
    Set<String> selectedChannelIds, {
    Map<String, MarketingDispatchMode>? modeOverrides,
  }) {
    double total = 0.0;
    for (final ch in _channels) {
      if (!ch.enabled) continue;
      if (selectedChannelIds.contains(ch.id)) {
        final mode = modeOverrides?[ch.id] ?? ch.defaultMode;
        total += ch.feeForMode(mode);
      }
    }
    return double.parse(total.toStringAsFixed(2));
  }

  Future<bool> saveOwnerFullMarketingConfig({
    required String ownerSessionToken,
    required String ownerEmail,
    required String activeCopyAiProvider,
    required String pythonWorkerUrl,
    required Map<String, bool> enabledChannels,
    required Map<String, double> channelFees,
    required Map<String, double> channelRpaFees,
    required Map<String, String> channelModes,
    required Map<String, Map<String, String>> officialCredentials,
    required Map<String, Map<String, dynamic>> ratePolicies,
  }) async {
    final res = await _backends.saveOwnerMarketingConfig({
      if (ownerSessionToken.isNotEmpty) 'session_token': ownerSessionToken,
      if (ownerSessionToken.isNotEmpty) 'owner_session_token': ownerSessionToken,
      if (ownerEmail.isNotEmpty) 'email': ownerEmail,
      if (ownerEmail.isNotEmpty) 'owner_email': ownerEmail,
      'active_copy_ai_provider': activeCopyAiProvider,
      'python_worker_url': pythonWorkerUrl,
      'enabled_channels': enabledChannels,
      'channel_fees': channelFees,
      'channel_rpa_fees': channelRpaFees,
      'channel_modes': channelModes,
      'official_credentials': officialCredentials,
      'rate_policies': ratePolicies,
    });
    if (res['success'] == true) {
      await initialize(
        asOwner: true,
        ownerSessionToken: ownerSessionToken,
        ownerEmail: ownerEmail,
      );
      return true;
    }
    return false;
  }

  Future<String?> requestUserOAuthUrl(String channelId) async {
    final res = await _backends.getMarketingUserOAuthUrl(
      userId: _security.currentUserId,
      channelId: channelId,
    );
    if (res['success'] == true && res['data'] is Map) {
      final url = (res['data']['authorize_url'] ?? '').toString();
      return url.isNotEmpty ? url : null;
    }
    return null;
  }

  Future<bool> connectUserChannel({
    required String channelId,
    required Map<String, dynamic> credentials,
    String accountLabel = '',
  }) async {
    final res = await _backends.connectMarketingUserChannel(
      userId: _security.currentUserId,
      channelId: channelId,
      action: 'connect',
      credentials: credentials,
      accountLabel: accountLabel,
    );
    if (res['success'] == true) {
      _userConnections[channelId] = {
        'channel_id': channelId,
        'account_label': accountLabel.isNotEmpty ? accountLabel : channelId,
        'connected': true,
      };
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<bool> disconnectUserChannel(String channelId) async {
    final res = await _backends.connectMarketingUserChannel(
      userId: _security.currentUserId,
      channelId: channelId,
      action: 'disconnect',
    );
    if (res['success'] == true) {
      _userConnections.remove(channelId);
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<List<Map<String, dynamic>>> syncHotmartProducts({
    bool asOwner = false,
  }) async {
    final useOwner = asOwner && _security.isOwnerVerified;
    final res = await _backends.syncHotmartProducts(
      userId: _security.currentUserId,
      asOwner: useOwner,
      ownerSessionToken: useOwner ? _security.ownerSessionToken : '',
      ownerEmail: useOwner ? _security.currentUserEmail : '',
    );
    if (res['success'] == true && res['data'] is Map) {
      final raw = (res['data'] as Map)['products'];
      if (raw is List) {
        _hotmartProducts = raw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        notifyListeners();
      }
    }
    return _hotmartProducts;
  }

  /// Gera texto/copywriting otimizado por segmento utilizando a IA ativa no backend/orquestrador.
  Future<String> generateSmartAdCopy({
    required String title,
    required String priceLabel,
    required String keyHighlights,
    required MarketingEntityKind entityKind,
    String targetCity = '',
  }) async {
    final prompt =
        'Crie um anúncio persuasivo, claro e real em português do Brasil para:\n'
        'Segmento: ${_segmentContext.profile.displayName} (${entityKind.displayLabel})\n'
        'Título: $title\n'
        'Preço/Condição: $priceLabel\n'
        'Destaques: $keyHighlights\n'
        '${targetCity.isNotEmpty ? "Cidade/Região: $targetCity\n" : ""}'
        'Inclua chamada para ação limpa e 3 hashtags relevantes, sem promessas enganosas.';

    final res = await _aiEngine.executeSegmentPrompt(prompt: prompt);
    if (res != null && res.text.trim().isNotEmpty) {
      return res.text.trim();
    }
    return '$title — $priceLabel\n\n$keyHighlights\n\nAtendimento oficial via ${_segmentContext.profile.displayName}. Entre em contato agora!';
  }

  /// Publica campanha híbrida (APIs oficiais 2026 + Python RPA Anti-Ban + Vitrine do App) respeitando isolamento user vs app_owner.
  Future<MarketingCampaignRecord?> publishHybridCampaign({
    required String title,
    required String copyText,
    required MarketingEntityKind entityKind,
    required Set<String> selectedChannelIds,
    MarketingSourceOwner sourceOwner = MarketingSourceOwner.user,
    WhatsAppBroadcastMode whatsappMode = WhatsAppBroadcastMode.disabled,
    List<String> whatsappRecipients = const [],
    Map<String, MarketingDispatchMode>? channelDispatchModes,
    double paidMediaBudgetBrl = 0.0,
    List<String> mediaPaths = const [],
    String priceLabel = '',
    String city = '',
    String targetUrl = '',
    String hotmartProductId = '',
    bool fallbackToRpa = false,
    String listingId = '',
    String category = '',
    String condition = '',
    Map<String, dynamic> dynamicSpecs = const {},
  }) async {
    if (sourceOwner == MarketingSourceOwner.appOwner &&
        !_security.isOwnerVerified) {
      return null;
    }

    final decision = _entitlements.checkCapability(
      capabilityKey: 'cap_marketing_pro',
      quotaMetricKey: 'marketing_posts_monthly',
    );
    if (!decision.allowed) return null;

    _busy = true;
    notifyListeners();
    try {
      final jobId = 'mkt_${DateTime.now().millisecondsSinceEpoch}';
      final clientComputedFee = calculateTotalFees(
        selectedChannelIds,
        modeOverrides: channelDispatchModes,
      );
      final wireModes = <String, String>{};
      channelDispatchModes?.forEach(
        (k, v) => wireModes[k] = dispatchModeToWire(v),
      );

      final resp = await _backends.publishHybridMarketingAd({
        'job_id': jobId,
        'title': title,
        'copy_text': copyText,
        'entity_kind': entityKind.wireValue,
        'segment_id': _segmentContext.profile.segmentId,
        'source_owner':
            sourceOwner == MarketingSourceOwner.appOwner ? 'app_owner' : 'user',
        'user_id': _security.currentUserId,
        if (sourceOwner == MarketingSourceOwner.appOwner)
          'owner_session_token': _security.ownerSessionToken,
        'selected_channels': selectedChannelIds.toList(),
        if (wireModes.isNotEmpty) 'channel_dispatch_modes': wireModes,
        'whatsapp_mode': whatsappMode.name,
        if (whatsappRecipients.isNotEmpty)
          'whatsapp_recipients': whatsappRecipients,
        'paid_media_budget': paidMediaBudgetBrl,
        'price_label': priceLabel,
        'city': city,
        if (targetUrl.isNotEmpty) 'target_url': targetUrl,
        if (hotmartProductId.isNotEmpty)
          'hotmart_product_id': hotmartProductId,
        'fallback_to_rpa': fallbackToRpa,
        if (listingId.isNotEmpty) 'listing_id': listingId,
        if (category.isNotEmpty) 'category': category,
        if (condition.isNotEmpty) 'condition': condition,
        if (dynamicSpecs.isNotEmpty) 'dynamic_specs': dynamicSpecs,
        'media_paths': mediaPaths,
      });

      final data = resp['data'] is Map
          ? Map<String, dynamic>.from(resp['data'] as Map)
          : const <String, dynamic>{};

      final serverFee =
          (data['server_total_publication_fees'] as num?)?.toDouble() ??
              clientComputedFee;

      final rawStatuses = data['per_channel_status'];
      final perChannel = <String, String>{};
      if (rawStatuses is Map) {
        rawStatuses.forEach((k, v) => perChannel[k.toString()] = v.toString());
      } else {
        for (final chId in selectedChannelIds) {
          perChannel[chId] = 'queued';
        }
      }

      final perDetails = <String, String>{};
      if (data['per_channel_details'] is Map) {
        (data['per_channel_details'] as Map)
            .forEach((k, v) => perDetails[k.toString()] = v.toString());
      }
      final perUrls = <String, String>{};
      if (data['per_channel_external_urls'] is Map) {
        (data['per_channel_external_urls'] as Map)
            .forEach((k, v) => perUrls[k.toString()] = v.toString());
      }

      final record = MarketingCampaignRecord(
        jobId: jobId,
        title: title,
        copyText: copyText,
        entityKind: entityKind,
        sourceOwner: sourceOwner,
        selectedChannels: selectedChannelIds.toList(),
        totalPublicationFees: serverFee,
        paidMediaBudget: paidMediaBudgetBrl,
        status: resp['success'] == true
            ? MarketingJobStatus.queued
            : MarketingJobStatus.throttledWait,
        perChannelStatus: perChannel,
        perChannelDetails: perDetails,
        perChannelExternalUrls: perUrls,
        createdAt: DateTime.now(),
      );

      _campaigns.insert(0, record);
      await _entitlements.consumeQuota('marketing_posts_monthly');

      await _backends.syncRtdb(
        PonteSincronizacaoService.pathMarketingJobStatus(jobId),
        {
          'job_id': jobId,
          'title': title,
          'source_owner':
              sourceOwner == MarketingSourceOwner.appOwner ? 'app_owner' : 'user',
          'channels': selectedChannelIds.toList(),
          'total_publication_fees': serverFee,
          'status': record.status.name,
          'created_at_ms': DateTime.now().millisecondsSinceEpoch,
        },
      );
      return record;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Abre diretamente a folha nativa "Compartilhar com..." do Sistema Operacional (Android / iOS / Windows).
  Future<bool> shareWithOperatingSystem({
    required String title,
    required String copyText,
    String? attachmentFilePath,
  }) async {
    try {
      if (!kIsWeb &&
          Platform.isAndroid &&
          attachmentFilePath != null &&
          attachmentFilePath.isNotEmpty) {
        final ok = await _hwChannel.invokeMethod<bool>('shareFile', {
          'file_path': attachmentFilePath,
          'mime_type': 'image/*',
          'subject': title,
          'text': copyText,
        });
        return ok == true;
      }
      if (!kIsWeb && Platform.isWindows) {
        await Clipboard.setData(ClipboardData(text: '$title\n\n$copyText'));
      }
      final ok = await _hwChannel.invokeMethod<bool>('shareText', {
        'subject': title,
        'text': '$title\n\n$copyText',
      });
      return ok == true;
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: '$title\n\n$copyText'));
      return true;
    }
  }
}
