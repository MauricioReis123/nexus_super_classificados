import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/matriz_plugavel_config.dart';

/// Modelo de negócio macro do aplicativo derivado da matriz neutra.
enum BusinessModelType {
  marketplaceLiberal,
  saasNichoPlanos,
}

extension BusinessModelTypeX on BusinessModelType {
  String get wireValue => this == BusinessModelType.marketplaceLiberal
      ? 'marketplace_liberal'
      : 'saas_nicho_planos';

  String get displayLabel => this == BusinessModelType.marketplaceLiberal
      ? 'Marketplace / App Liberal (Sem trava de recursos padrão)'
      : 'SaaS / Nicho por Planos (Trial, Mensal, Vitalício & Add-ons)';

  static BusinessModelType fromWire(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    if (clean == 'marketplace_liberal' || clean == 'marketplace') {
      return BusinessModelType.marketplaceLiberal;
    }
    return BusinessModelType.saasNichoPlanos;
  }
}

/// Natureza operacional para roteamento inteligente do publicador híbrido de anúncios e formulários.
enum MarketingEntityKind {
  vehicle,
  realEstate,
  localFoodRetail,
  professionalService,
  serviceB2B,
  course,
  product,
  institutional,
}

extension MarketingEntityKindX on MarketingEntityKind {
  String get wireValue {
    switch (this) {
      case MarketingEntityKind.vehicle:
        return 'vehicle';
      case MarketingEntityKind.realEstate:
        return 'real_estate';
      case MarketingEntityKind.localFoodRetail:
        return 'local_food_retail';
      case MarketingEntityKind.professionalService:
        return 'professional_service';
      case MarketingEntityKind.serviceB2B:
        return 'service_b2b';
      case MarketingEntityKind.course:
        return 'course';
      case MarketingEntityKind.product:
        return 'product';
      case MarketingEntityKind.institutional:
        return 'institutional';
    }
  }

  String get displayLabel {
    switch (this) {
      case MarketingEntityKind.vehicle:
        return 'Veículos / Concessionária';
      case MarketingEntityKind.realEstate:
        return 'Imóveis / Imobiliária';
      case MarketingEntityKind.localFoodRetail:
        return 'Alimentação Local / Varejo';
      case MarketingEntityKind.professionalService:
        return 'Serviços Profissionais / Consultoria';
      case MarketingEntityKind.serviceB2B:
        return 'Serviços B2B / Corporativo & Vagas';
      case MarketingEntityKind.course:
        return 'Cursos / Infoprodutos & Mentorias';
      case MarketingEntityKind.product:
        return 'Produtos / Catálogo Geral';
      case MarketingEntityKind.institutional:
        return 'Institucional / Divulgação do App';
    }
  }

  static MarketingEntityKind fromWire(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    switch (clean) {
      case 'infoproduct':
      case 'infoproduto':
      case 'curso':
      case 'cursos':
      case 'course':
        return MarketingEntityKind.course;
      case 'b2b':
      case 'servico_b2b':
      case 'service_b2b':
      case 'vagas':
        return MarketingEntityKind.serviceB2B;
    }
    for (final item in MarketingEntityKind.values) {
      if (item.wireValue == clean) return item;
    }
    return MarketingEntityKind.product;
  }
}

class AppSegmentProfile {
  final String segmentId;
  final String displayName;
  final String description;
  final BusinessModelType businessModelType;
  final MarketingEntityKind defaultMarketingKind;
  final String countryCode;
  final String currencyCode;
  final String localeCode;
  final bool multiTenantEnabled;
  final Map<String, String> terminology;
  final Set<String> activeFeatureKeys;

  const AppSegmentProfile({
    this.segmentId = 'nexus_classificados',
    this.displayName = 'Nexus Super Classificados',
    this.description =
        'Super App de Classificados: produtos, serviços, veículos, imóveis, vagas, vitrines PRO, negociação em tempo real, chamadas WebRTC e inteligência climática.',
    this.businessModelType = BusinessModelType.marketplaceLiberal,
    this.defaultMarketingKind = MarketingEntityKind.product,
    this.countryCode = 'BR',
    this.currencyCode = 'BRL',
    this.localeCode = 'pt_BR',
    this.multiTenantEnabled = true,
    this.terminology = const {
      'item': 'Anúncio / Oferta',
      'customer': 'Comprador',
      'operator': 'Anunciante / Lojista',
      'order': 'Negociação / Proposta',
      'partner': 'Vistoriador / Parceiro',
    },
    this.activeFeatureKeys = const {
      'payments',
      'pdf_docs',
      'hardwares',
      'help_live',
      'ai_engine',
      'marketing_publisher',
      'i18n',
    },
  });

  AppSegmentProfile copyWith({
    String? segmentId,
    String? displayName,
    String? description,
    BusinessModelType? businessModelType,
    MarketingEntityKind? defaultMarketingKind,
    String? countryCode,
    String? currencyCode,
    String? localeCode,
    bool? multiTenantEnabled,
    Map<String, String>? terminology,
    Set<String>? activeFeatureKeys,
  }) {
    return AppSegmentProfile(
      segmentId: segmentId ?? this.segmentId,
      displayName: displayName ?? this.displayName,
      description: description ?? this.description,
      businessModelType: businessModelType ?? this.businessModelType,
      defaultMarketingKind: defaultMarketingKind ?? this.defaultMarketingKind,
      countryCode: countryCode ?? this.countryCode,
      currencyCode: currencyCode ?? this.currencyCode,
      localeCode: localeCode ?? this.localeCode,
      multiTenantEnabled: multiTenantEnabled ?? this.multiTenantEnabled,
      terminology: terminology ?? this.terminology,
      activeFeatureKeys: activeFeatureKeys ?? this.activeFeatureKeys,
    );
  }

  Map<String, dynamic> toJson() => {
        'segment_id': segmentId,
        'display_name': displayName,
        'description': description,
        'business_model_type': businessModelType.wireValue,
        'default_marketing_kind': defaultMarketingKind.wireValue,
        'country_code': countryCode,
        'currency_code': currencyCode,
        'locale_code': localeCode,
        'multi_tenant_enabled': multiTenantEnabled,
        'terminology': terminology,
        'active_feature_keys': activeFeatureKeys.toList(),
      };

  factory AppSegmentProfile.fromJson(Map<String, dynamic> json) {
    final rawTerms = json['terminology'];
    final terms = <String, String>{};
    if (rawTerms is Map) {
      rawTerms.forEach((k, v) => terms[k.toString()] = v.toString());
    }
    final rawKeys = json['active_feature_keys'];
    final featureKeys = rawKeys is List
        ? rawKeys.map((e) => e.toString()).toSet()
        : const <String>{
            'payments',
            'pdf_docs',
            'hardwares',
            'help_live',
            'ai_engine',
            'marketing_publisher',
            'i18n',
          };

    return AppSegmentProfile(
      segmentId: (json['segment_id'] ?? 'nexus_classificados').toString(),
      displayName:
          (json['display_name'] ?? 'Nexus Super Classificados').toString(),
      description: (json['description'] ?? '').toString(),
      businessModelType:
          BusinessModelTypeX.fromWire(json['business_model_type']?.toString()),
      defaultMarketingKind: MarketingEntityKindX.fromWire(
        json['default_marketing_kind']?.toString(),
      ),
      countryCode: (json['country_code'] ?? 'BR').toString().toUpperCase(),
      currencyCode: (json['currency_code'] ?? 'BRL').toString().toUpperCase(),
      localeCode: (json['locale_code'] ?? 'pt_BR').toString(),
      multiTenantEnabled: json['multi_tenant_enabled'] == true,
      terminology: terms.isEmpty
          ? const AppSegmentProfile().terminology
          : terms,
      activeFeatureKeys: featureKeys,
    );
  }
}

/// Serviço 0 — Contexto dinâmico do segmento de negócio para especialização sem reescrita.
class SegmentContextService extends ChangeNotifier {
  static const String _storageKey = 'omni_segment_context_profile_v1';

  static final Map<String, AppSegmentProfile> builtInPresets = {
    'nexus_classificados': const AppSegmentProfile(),
    'white_label_blank': const AppSegmentProfile(),
    'pizzaria': const AppSegmentProfile(
      segmentId: 'pizzaria',
      displayName: 'Pizzaria & Delivery Gourmet',
      description:
          'Pedidos por tamanho/sabores, cozinha KDS, balança, cupom térmico ESC/POS e entrega geolocalizada.',
      businessModelType: BusinessModelType.saasNichoPlanos,
      defaultMarketingKind: MarketingEntityKind.localFoodRetail,
      terminology: {
        'item': 'Pizza / Sabor',
        'customer': 'Cliente',
        'operator': 'Atendente / Pizzaiolo',
        'order': 'Comanda / Pedido',
        'partner': 'Entregador',
      },
      activeFeatureKeys: {
        'payments',
        'pdf_docs',
        'hardwares',
        'help_live',
        'ai_engine',
        'marketing_publisher',
        'i18n',
        'kds_kitchen',
      },
    ),
    'sorveteria': const AppSegmentProfile(
      segmentId: 'sorveteria',
      displayName: 'Sorveteria & Açaiteria PDV',
      description:
          'Venda por peso em balança serial/Bluetooth, complementos, fidelidade e cupom fiscal rápido.',
      businessModelType: BusinessModelType.saasNichoPlanos,
      defaultMarketingKind: MarketingEntityKind.localFoodRetail,
      terminology: {
        'item': 'Sabor / Adicional',
        'customer': 'Cliente',
        'operator': 'Caixa / Balconista',
        'order': 'Ticket de Pesagem',
        'partner': 'Entregador',
      },
    ),
    'advocacia': const AppSegmentProfile(
      segmentId: 'advocacia',
      displayName: 'Escritório de Advocacia & Contencioso',
      description:
          'Gestão de processos, prazos, honorários, OCR de petições/PDFs, assinatura digital e compliance.',
      businessModelType: BusinessModelType.saasNichoPlanos,
      defaultMarketingKind: MarketingEntityKind.professionalService,
      terminology: {
        'item': 'Ato / Honorário',
        'customer': 'Constituinte / Cliente',
        'operator': 'Advogado(a)',
        'order': 'Processo / Caso',
        'partner': 'Correspondente',
      },
    ),
    'gestao_tributaria': const AppSegmentProfile(
      segmentId: 'gestao_tributaria',
      displayName: 'Gestão Tributária & Contabilidade',
      description:
          'Apuração fiscal, NCM/CFOP, consulta CNPJ/crédito, OCR de notas PDF e relatórios DRE.',
      businessModelType: BusinessModelType.saasNichoPlanos,
      defaultMarketingKind: MarketingEntityKind.professionalService,
      terminology: {
        'item': 'Obrigação / Tributo',
        'customer': 'Contribuinte / Empresa',
        'operator': 'Contador / Analista',
        'order': 'Apuração / Guia',
        'partner': 'Consultor',
      },
    ),
    'marketplace': const AppSegmentProfile(
      segmentId: 'marketplace',
      displayName: 'Marketplace Multivendedor Liberal',
      description:
          'Anúncios livres de produtos/serviços, split multi-recebedor, chat e publicação híbrida multicanal.',
      businessModelType: BusinessModelType.marketplaceLiberal,
      defaultMarketingKind: MarketingEntityKind.product,
      multiTenantEnabled: true,
      terminology: {
        'item': 'Anúncio / Oferta',
        'customer': 'Comprador',
        'operator': 'Moderador',
        'order': 'Pedido Marketplace',
        'partner': 'Vendedor / Lojista',
      },
    ),
    'clinica': const AppSegmentProfile(
      segmentId: 'clinica',
      displayName: 'Clínica & Saúde Integrada',
      description:
          'Agenda médica/odontológica, prontuário PDF, termos LGPD/consentimento e cobrança.',
      businessModelType: BusinessModelType.saasNichoPlanos,
      defaultMarketingKind: MarketingEntityKind.professionalService,
      terminology: {
        'item': 'Procedimento / Exame',
        'customer': 'Paciente',
        'operator': 'Profissional de Saúde',
        'order': 'Atendimento / Consulta',
        'partner': 'Laboratório',
      },
    ),
    'oficina': const AppSegmentProfile(
      segmentId: 'oficina',
      displayName: 'Oficina Mecânica & Auto Center',
      description:
          'Checklist com câmera Live/vídeo, orçamento PDF, leitura de placa/chassi, peças e OS.',
      businessModelType: BusinessModelType.saasNichoPlanos,
      defaultMarketingKind: MarketingEntityKind.professionalService,
      terminology: {
        'item': 'Peça / Serviço',
        'customer': 'Proprietário',
        'operator': 'Mecânico / Consultor',
        'order': 'Ordem de Serviço',
        'partner': 'Autopeças',
      },
    ),
    'imobiliaria': const AppSegmentProfile(
      segmentId: 'imobiliaria',
      displayName: 'Imobiliária & Corretor Pro',
      description:
          'Captação de imóveis, modo Live de vistoria em campo, contratos PDF e publicação em portais ZAP/VivaReal.',
      businessModelType: BusinessModelType.marketplaceLiberal,
      defaultMarketingKind: MarketingEntityKind.realEstate,
      terminology: {
        'item': 'Imóvel',
        'customer': 'Interessado / Locatário',
        'operator': 'Corretor(a)',
        'order': 'Proposta / Locação',
        'partner': 'Proprietário',
      },
    ),
    'concessionaria': const AppSegmentProfile(
      segmentId: 'concessionaria',
      displayName: 'Concessionária & Revenda Automotiva',
      description:
          'Estoque de veículos, consulta de crédito/risco na aprovação, laudo PDF e publicação em Webmotors/OLX.',
      businessModelType: BusinessModelType.marketplaceLiberal,
      defaultMarketingKind: MarketingEntityKind.vehicle,
      terminology: {
        'item': 'Veículo',
        'customer': 'Comprador',
        'operator': 'Vendedor / Avaliador',
        'order': 'Negociação / Financiamento',
        'partner': 'Despachante / Financeira',
      },
    ),
  };

  AppSegmentProfile _profile = const AppSegmentProfile();
  bool _initialized = false;

  AppSegmentProfile get profile => _profile;
  bool get initialized => _initialized;
  BusinessModelType get businessModelType => _profile.businessModelType;
  bool get isMarketplaceLiberal =>
      _profile.businessModelType == BusinessModelType.marketplaceLiberal;
  bool get isSaasNichoPlanos =>
      _profile.businessModelType == BusinessModelType.saasNichoPlanos;

  Future<void> initialize({MatrizPlugavelConfig? plugavelConfig}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _profile = AppSegmentProfile.fromJson(decoded);
        }
      }
    } catch (_) {}

    if (plugavelConfig != null) {
      syncFromPlugavelConfig(plugavelConfig, persist: false);
    }
    _initialized = true;
    notifyListeners();
  }

  void syncFromPlugavelConfig(
    MatrizPlugavelConfig config, {
    bool persist = true,
  }) {
    final segId = config.segmentProfile.segmentId.trim();
    final basePreset = segId.isNotEmpty && builtInPresets.containsKey(segId)
        ? builtInPresets[segId]!
        : _profile;

    final nextDisplay = config.segmentProfile.segmentName.trim().isNotEmpty
        ? config.segmentProfile.segmentName.trim()
        : (segId.isNotEmpty ? basePreset.displayName : config.matrixName);

    _profile = basePreset.copyWith(
      segmentId: segId.isNotEmpty ? segId : 'white_label_blank',
      displayName: nextDisplay,
      description: config.segmentProfile.segmentDescription.trim().isNotEmpty
          ? config.segmentProfile.segmentDescription.trim()
          : basePreset.description,
      localeCode: config.segmentProfile.defaultLocale,
      multiTenantEnabled: config.segmentProfile.multiTenantEnabled,
    );
    if (persist) {
      _saveLocal();
    }
    notifyListeners();
  }

  Future<void> applyPreset(
    String presetId, {
    BusinessModelType? overrideBusinessModel,
  }) async {
    final found = builtInPresets[presetId] ?? const AppSegmentProfile();
    _profile = overrideBusinessModel != null
        ? found.copyWith(businessModelType: overrideBusinessModel)
        : found;
    await _saveLocal();
    notifyListeners();
  }

  Future<void> updateProfile(AppSegmentProfile next) async {
    _profile = next;
    await _saveLocal();
    notifyListeners();
  }

  Future<void> setBusinessModelType(BusinessModelType model) async {
    if (_profile.businessModelType == model) return;
    _profile = _profile.copyWith(businessModelType: model);
    await _saveLocal();
    notifyListeners();
  }

  String term(String key, {String? fallback}) {
    return _profile.terminology[key] ?? fallback ?? key;
  }

  bool isFeatureEnabled(String featureKey) {
    return _profile.activeFeatureKeys.contains(featureKey);
  }

  Future<void> _saveLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(_profile.toJson()));
    } catch (_) {}
  }
}
