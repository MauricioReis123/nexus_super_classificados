import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/matriz_plugavel_config.dart';
import '../config/omni_theme.dart';
import '../core/modules/i18n_global_localization_module/i18n_global_localization_contract.dart';
import '../core/modules/i18n_global_localization_module/i18n_global_localization_service.dart';
import '../models/omni_models.dart';
import '../services/sound_service.dart';

/// ============================================================================
/// MOTOR CENTRAL DE INTERNACIONALIZAÇÃO (i18n) — PROJETO GENÉRICO MATRIZ
/// ============================================================================
/// Concentra de forma modular e desacoplada para futura refatoração em nichos:
/// 1) Catálogo Real de Países (bandeira, idioma, moeda, formatações regionais,
///    leis reais de privacidade/consumo/trabalho/trânsito, aceites e documentos);
/// 2) Orquestrador de APIs de Tradução em segundo plano (gratuitas e pagas),
///    com **Spinozza** já pré-definida e ativável diretamente pelo Painel Admin
///    sem depender de nenhum arquivo PHP anexado;
/// 3) Modo Híbrido de Ativação (Formulário com Endereço + Combobox de País
///    com Bandeira OU Geolocalização gratuita via OmniLocationService);
/// 4) Regra Estrita do Brasil (quando confirmado BR por GPS ou formulário salvo,
///    nenhuma transformação i18n é processada em produção — preservando 100% do
///    estado brasileiro original, exceto no simulador isolado do Painel Admin);
/// 5) Componentes reutilizáveis de UI (Combobox de Países com Bandeira, Formulário
///    Internacional de Endereço e Painel Admin Spinozza + Simulador Isolado).

enum I18nActivationSource {
  brazilOriginExempt('BRAZIL_ORIGIN_EXEMPT'),
  geolocationAuto('GEOLOCATION_AUTO'),
  formAddressSelection('FORM_ADDRESS_SELECTION'),
  adminTestSandbox('ADMIN_TEST_SANDBOX');

  final String code;
  const I18nActivationSource(this.code);
}

enum TranslationProviderType {
  spinozza('spinozza', 'Spinozza Translation API (Pré-configurada)', true),
  libreTranslate('libretranslate', 'LibreTranslate (Open Source / Gratuita)', true),
  myMemory('mymemory', 'MyMemory REST (Gratuita sem chave)', true),
  deepL('deepl', 'DeepL API (Free / Pro)', false),
  googleTranslate('google_translate', 'Google Cloud Translation v2', false),
  openAiCompatible('openai_compatible', 'OpenAI / LLM Translation Endpoint', false),
  customHttp('custom_http', 'Endpoint HTTP JSON Customizado', true);

  final String id;
  final String displayName;
  final bool hasFreeTier;
  const TranslationProviderType(this.id, this.displayName, this.hasFreeTier);

  static TranslationProviderType fromId(String raw) {
    final clean = raw.trim().toLowerCase();
    for (final v in values) {
      if (v.id == clean) return v;
    }
    return TranslationProviderType.spinozza;
  }
}

class TranslationProviderConfig {
  final String providerId;
  final String endpointUrl;
  final String apiKey;
  final String authHeaderName;
  final String authPrefix;
  final String modelOrProfile;
  final String domainContext;
  final String extraParamsJson;
  final bool enabled;
  final bool autoTranslateDynamicTexts;
  final bool allowOfflineGlossaryFallback;

  const TranslationProviderConfig({
    this.providerId = 'spinozza',
    this.endpointUrl = 'https://api.spinozza.ai/v1/translate',
    this.apiKey = '',
    this.authHeaderName = 'Authorization',
    this.authPrefix = 'Bearer',
    this.modelOrProfile = 'spinozza-neural-v2',
    this.domainContext = 'enterprise_app_compliance_and_operations',
    this.extraParamsJson = '{"preserve_placeholders":true,"formality":"formal"}',
    this.enabled = true,
    this.autoTranslateDynamicTexts = true,
    this.allowOfflineGlossaryFallback = true,
  });

  factory TranslationProviderConfig.spinozzaDefault() =>
      const TranslationProviderConfig();

  static TranslationProviderConfig presetFor(TranslationProviderType type) {
    switch (type) {
      case TranslationProviderType.spinozza:
        return TranslationProviderConfig.spinozzaDefault();
      case TranslationProviderType.libreTranslate:
        return const TranslationProviderConfig(
          providerId: 'libretranslate',
          endpointUrl: 'https://libretranslate.com/translate',
          authHeaderName: 'X-API-Key',
          authPrefix: '',
          modelOrProfile: 'libre-nmt',
          domainContext: 'general',
          extraParamsJson: '{"format":"text"}',
        );
      case TranslationProviderType.myMemory:
        return const TranslationProviderConfig(
          providerId: 'mymemory',
          endpointUrl: 'https://api.mymemory.translated.net/get',
          authHeaderName: '',
          authPrefix: '',
          modelOrProfile: 'mymemory-free',
          domainContext: 'general',
          extraParamsJson: '{}',
        );
      case TranslationProviderType.deepL:
        return const TranslationProviderConfig(
          providerId: 'deepl',
          endpointUrl: 'https://api-free.deepl.com/v2/translate',
          authHeaderName: 'Authorization',
          authPrefix: 'DeepL-Auth-Key',
          modelOrProfile: 'deepl-v2',
          domainContext: 'formal_legal',
          extraParamsJson: '{"formality":"default"}',
        );
      case TranslationProviderType.googleTranslate:
        return const TranslationProviderConfig(
          providerId: 'google_translate',
          endpointUrl: 'https://translation.googleapis.com/language/translate/v2',
          authHeaderName: 'X-Goog-Api-Key',
          authPrefix: '',
          modelOrProfile: 'nmt',
          domainContext: 'general',
          extraParamsJson: '{"format":"text"}',
        );
      case TranslationProviderType.openAiCompatible:
        return const TranslationProviderConfig(
          providerId: 'openai_compatible',
          endpointUrl: 'https://api.openai.com/v1/chat/completions',
          authHeaderName: 'Authorization',
          authPrefix: 'Bearer',
          modelOrProfile: 'gpt-4o-mini',
          domainContext: 'legal_and_ui_localization',
          extraParamsJson: '{"temperature":0.1}',
        );
      case TranslationProviderType.customHttp:
        return const TranslationProviderConfig(
          providerId: 'custom_http',
          endpointUrl: '',
          authHeaderName: 'Authorization',
          authPrefix: 'Bearer',
          modelOrProfile: 'custom',
          domainContext: 'general',
          extraParamsJson: '{}',
        );
    }
  }

  TranslationProviderType get type => TranslationProviderType.fromId(providerId);

  TranslationProviderConfig copyWith({
    String? providerId,
    String? endpointUrl,
    String? apiKey,
    String? authHeaderName,
    String? authPrefix,
    String? modelOrProfile,
    String? domainContext,
    String? extraParamsJson,
    bool? enabled,
    bool? autoTranslateDynamicTexts,
    bool? allowOfflineGlossaryFallback,
  }) {
    return TranslationProviderConfig(
      providerId: providerId ?? this.providerId,
      endpointUrl: endpointUrl ?? this.endpointUrl,
      apiKey: apiKey ?? this.apiKey,
      authHeaderName: authHeaderName ?? this.authHeaderName,
      authPrefix: authPrefix ?? this.authPrefix,
      modelOrProfile: modelOrProfile ?? this.modelOrProfile,
      domainContext: domainContext ?? this.domainContext,
      extraParamsJson: extraParamsJson ?? this.extraParamsJson,
      enabled: enabled ?? this.enabled,
      autoTranslateDynamicTexts:
          autoTranslateDynamicTexts ?? this.autoTranslateDynamicTexts,
      allowOfflineGlossaryFallback:
          allowOfflineGlossaryFallback ?? this.allowOfflineGlossaryFallback,
    );
  }

  Map<String, dynamic> toJson() => {
        'providerId': providerId,
        'endpointUrl': endpointUrl,
        'apiKey': apiKey,
        'authHeaderName': authHeaderName,
        'authPrefix': authPrefix,
        'modelOrProfile': modelOrProfile,
        'domainContext': domainContext,
        'extraParamsJson': extraParamsJson,
        'enabled': enabled,
        'autoTranslateDynamicTexts': autoTranslateDynamicTexts,
        'allowOfflineGlossaryFallback': allowOfflineGlossaryFallback,
      };

  factory TranslationProviderConfig.fromJson(Map<String, dynamic> json) {
    final pid = (json['providerId'] ?? 'spinozza').toString().trim();
    final def = presetFor(TranslationProviderType.fromId(pid));
    return TranslationProviderConfig(
      providerId: pid.isEmpty ? 'spinozza' : pid,
      endpointUrl: (json['endpointUrl'] ?? def.endpointUrl).toString(),
      apiKey: (json['apiKey'] ?? '').toString(),
      authHeaderName: (json['authHeaderName'] ?? def.authHeaderName).toString(),
      authPrefix: (json['authPrefix'] ?? def.authPrefix).toString(),
      modelOrProfile: (json['modelOrProfile'] ?? def.modelOrProfile).toString(),
      domainContext: (json['domainContext'] ?? def.domainContext).toString(),
      extraParamsJson:
          (json['extraParamsJson'] ?? def.extraParamsJson).toString(),
      enabled: json['enabled'] != false,
      autoTranslateDynamicTexts: json['autoTranslateDynamicTexts'] != false,
      allowOfflineGlossaryFallback:
          json['allowOfflineGlossaryFallback'] != false,
    );
  }
}

class I18nTranslationResult {
  final String originalText;
  final String translatedText;
  final String sourceLanguage;
  final String targetLanguage;
  final String providerUsed;
  final bool usedRemoteApi;
  final int? statusCode;
  final String diagnosticMessage;

  const I18nTranslationResult({
    required this.originalText,
    required this.translatedText,
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.providerUsed,
    required this.usedRemoteApi,
    this.statusCode,
    required this.diagnosticMessage,
  });
}

class I18nLegalAcceptanceItem {
  final String id;
  final String title;
  final String summary;
  final String legalBasis;
  final String regulatoryAuthority;
  final bool mandatory;

  const I18nLegalAcceptanceItem({
    required this.id,
    required this.title,
    required this.summary,
    required this.legalBasis,
    required this.regulatoryAuthority,
    this.mandatory = true,
  });
}

class I18nCountryRulePack {
  final String countryCode;
  final String flagEmoji;
  final String countryNamePt;
  final String countryNameLocal;
  final String defaultLocale;
  final String languageCode;
  final String currencyCode;
  final String currencySymbol;
  final int currencyDecimals;
  final String dialingCodeDdi;
  final TextFlowDirection textDirection;
  final MeasurementUnitSystem unitSystem;
  final String datePattern;
  final String timePattern;
  final String decimalSeparator;
  final String thousandsSeparator;
  final String defaultTimezoneLabel;
  final int utcOffsetHours;

  // Documentos & Identificação Fiscal / Pessoal / Endereço
  final String postalCodeLabel;
  final String postalCodeHint;
  final RegExp postalRegex;
  final String stateProvinceLabel;
  final String districtNeighborhoodLabel;
  final String personalTaxIdLabel;
  final String personalTaxIdHint;
  final String businessTaxIdLabel;
  final String businessTaxIdHint;
  final String driverLicenseLabel;
  final String vehicleRegistrationLabel;
  final String documentValidationRule;
  final int minimumOperatorAge;

  // Regulação, Privacidade, Leis Reais & Natureza Institucional/Profissional
  final String privacyLawCode;
  final String privacyLawFullReference;
  final String dataProtectionAuthority;
  final String institutionalNatureLabel;
  final String professionalRelationshipDescription;
  final List<String> applicablePrimaryLaws;
  final String insuranceRequirement;
  final String fiscalAndTaxComplianceNote;
  final double standardVatOrTaxPct;
  final String complianceTermsVersion;
  final String localizedLegalDisclaimer;
  final List<I18nLegalAcceptanceItem> acceptances;

  const I18nCountryRulePack({
    required this.countryCode,
    required this.flagEmoji,
    required this.countryNamePt,
    required this.countryNameLocal,
    required this.defaultLocale,
    required this.languageCode,
    required this.currencyCode,
    required this.currencySymbol,
    required this.currencyDecimals,
    required this.dialingCodeDdi,
    required this.textDirection,
    required this.unitSystem,
    required this.datePattern,
    required this.timePattern,
    required this.decimalSeparator,
    required this.thousandsSeparator,
    required this.defaultTimezoneLabel,
    required this.utcOffsetHours,
    required this.postalCodeLabel,
    required this.postalCodeHint,
    required this.postalRegex,
    required this.stateProvinceLabel,
    required this.districtNeighborhoodLabel,
    required this.personalTaxIdLabel,
    required this.personalTaxIdHint,
    required this.businessTaxIdLabel,
    required this.businessTaxIdHint,
    required this.driverLicenseLabel,
    required this.vehicleRegistrationLabel,
    required this.documentValidationRule,
    required this.minimumOperatorAge,
    required this.privacyLawCode,
    required this.privacyLawFullReference,
    required this.dataProtectionAuthority,
    required this.institutionalNatureLabel,
    required this.professionalRelationshipDescription,
    required this.applicablePrimaryLaws,
    required this.insuranceRequirement,
    required this.fiscalAndTaxComplianceNote,
    required this.standardVatOrTaxPct,
    required this.complianceTermsVersion,
    required this.localizedLegalDisclaimer,
    required this.acceptances,
  });

  String get displayWithFlag => '$flagEmoji $countryNamePt ($countryCode)';

  String get displayOptionLabel =>
      '$flagEmoji $countryNamePt • $currencyCode ($defaultLocale)';

  bool get isBrazil => countryCode.toUpperCase() == 'BR';

  Locale get flutterLocale {
    final parts = defaultLocale.split('_');
    if (parts.length >= 2) {
      return Locale(parts[0], parts[1]);
    }
    return Locale(languageCode);
  }
}

/// Catálogo rigoroso e real de jurisdições suportadas para operação séria.
class I18nCountryCatalog {
  static final List<I18nCountryRulePack> countries = [
    I18nCountryRulePack(
      countryCode: 'BR',
      flagEmoji: '🇧🇷',
      countryNamePt: 'Brasil',
      countryNameLocal: 'Brasil',
      defaultLocale: 'pt_BR',
      languageCode: 'pt',
      currencyCode: 'BRL',
      currencySymbol: 'R\$',
      currencyDecimals: 2,
      dialingCodeDdi: '+55',
      textDirection: TextFlowDirection.ltr,
      unitSystem: MeasurementUnitSystem.metric,
      datePattern: 'dd/MM/yyyy',
      timePattern: 'HH:mm',
      decimalSeparator: ',',
      thousandsSeparator: '.',
      defaultTimezoneLabel: 'America/Sao_Paulo (BRT)',
      utcOffsetHours: -3,
      postalCodeLabel: 'CEP',
      postalCodeHint: '00000-000',
      postalRegex: RegExp(r'^\d{5}-?\d{3}$'),
      stateProvinceLabel: 'UF',
      districtNeighborhoodLabel: 'Bairro',
      personalTaxIdLabel: 'CPF',
      personalTaxIdHint: '000.000.000-00',
      businessTaxIdLabel: 'CNPJ',
      businessTaxIdHint: '00.000.000/0001-00',
      driverLicenseLabel: 'CNH + EAR',
      vehicleRegistrationLabel: 'CRLV-e / RENAVAM',
      documentValidationRule:
          'CPF Módulo 11, CNPJ Módulo 11 e CNH algoritmo SENATRAN (11 dígitos).',
      minimumOperatorAge: 21,
      privacyLawCode: 'LGPD',
      privacyLawFullReference: 'Lei nº 13.709/2018 (LGPD) e Marco Civil Lei nº 12.965/2014',
      dataProtectionAuthority: 'ANPD — Autoridade Nacional de Proteção de Dados',
      institutionalNatureLabel: 'Prestador Autônomo / MEI (Sem Vínculo CLT)',
      professionalRelationshipDescription:
          'Relação contratual civil/comercial autônoma regulada pelo Código Civil (Art. 593) e Lei 13.640/2018, sem subordinação trabalhista.',
      applicablePrimaryLaws: const [
        'Lei nº 13.709/2018 — LGPD (Privacidade e Consentimento)',
        'Lei nº 13.640/2018 — Regulamentação de Transporte Remunerado Privado',
        'Lei nº 8.078/1990 — Código de Defesa do Consumidor (CDC)',
        'Lei nº 9.503/1997 — Código de Trânsito Brasileiro (CTB)',
      ],
      insuranceRequirement:
          'Seguro APP (Acidentes Pessoais a Passageiros) ativo conforme Lei 13.640/2018 e DPVAT/SPVAT vigente.',
      fiscalAndTaxComplianceNote:
          'Emissão NF-e / NFC-e / NFS-e (SEFAZ/Prefeitura), recolhimento ISS/ICMS/Simples Nacional ou DAS-MEI.',
      standardVatOrTaxPct: 12.0,
      complianceTermsVersion: 'OMNI-BR-2025.2',
      localizedLegalDisclaimer:
          'A verificação documental e cadastral da OMNI realiza triagem inicial e conferência antes da aprovação, com gestão contínua de risco comportamental. Esta conferência não garante 100% de segurança nem elimina a possibilidade de eventos futuros; inconsistências documentais, falta de autenticidade ou desvios de conduta podem resultar em reprovação ou suspensão preventiva.',
      acceptances: const [
        I18nLegalAcceptanceItem(
          id: 'terms',
          title: 'Termos de Uso & Contrato de Parceria (Lei 13.640/2018)',
          summary:
              'Declaro atuar como prestador autônomo / MEI sem vínculo empregatício, aceitando as regras operacionais e comissionamento da plataforma.',
          legalBasis: 'Lei nº 13.640/2018 e Código Civil Art. 593',
          regulatoryAuthority: 'Órgãos Municipais de Mobilidade / Receita Federal',
        ),
        I18nLegalAcceptanceItem(
          id: 'privacy',
          title: 'Política de Privacidade & Proteção de Dados (LGPD)',
          summary:
              'Autorizo o tratamento de dados cadastrais, biométricos e de geolocalização operacional nos termos dos arts. 7º e 11 da LGPD.',
          legalBasis: 'Lei nº 13.709/2018 (LGPD)',
          regulatoryAuthority: 'ANPD',
        ),
        I18nLegalAcceptanceItem(
          id: 'conduct',
          title: 'Código de Conduta & Tolerância Zero',
          summary:
              'Comprometo-me com atendimento ético, prevenção à fraude e tolerância zero a álcool, discriminação ou adulteração documental.',
          legalBasis: 'Lei nº 9.503/1997 (CTB) e Código Penal Art. 299',
          regulatoryAuthority: 'SENATRAN / Autoridades Locais',
        ),
        I18nLegalAcceptanceItem(
          id: 'safety',
          title: 'Rito de Segurança Operacional & Veracidade Documental',
          summary:
              'Confirmo a conclusão do briefing de segurança, uso de PIN/OTP e disponibilidade para revalidação facial contínua.',
          legalBasis: 'Política Antifraude e Segurança OMNI Brasil',
          regulatoryAuthority: 'Auditoria Interna OMNI',
        ),
      ],
    ),
    I18nCountryRulePack(
      countryCode: 'US',
      flagEmoji: '🇺🇸',
      countryNamePt: 'Estados Unidos',
      countryNameLocal: 'United States',
      defaultLocale: 'en_US',
      languageCode: 'en',
      currencyCode: 'USD',
      currencySymbol: '\$',
      currencyDecimals: 2,
      dialingCodeDdi: '+1',
      textDirection: TextFlowDirection.ltr,
      unitSystem: MeasurementUnitSystem.imperial,
      datePattern: 'MM/dd/yyyy',
      timePattern: 'hh:mm a',
      decimalSeparator: '.',
      thousandsSeparator: ',',
      defaultTimezoneLabel: 'America/New_York (EST/EDT)',
      utcOffsetHours: -5,
      postalCodeLabel: 'ZIP Code',
      postalCodeHint: '10001 or 10001-1234',
      postalRegex: RegExp(r'^\d{5}(-\d{4})?$'),
      stateProvinceLabel: 'State',
      districtNeighborhoodLabel: 'Borough / District',
      personalTaxIdLabel: 'SSN / ITIN',
      personalTaxIdHint: 'XXX-XX-XXXX',
      businessTaxIdLabel: 'EIN (IRS)',
      businessTaxIdHint: 'XX-XXXXXXX',
      driverLicenseLabel: "State Driver's License + Background Check",
      vehicleRegistrationLabel: 'DMV Vehicle Registration & Inspection',
      documentValidationRule:
          'SSN (9 digits), EIN (XX-XXXXXXX), Form W-9 verification and State DMV Motor Vehicle Record (MVR).',
      minimumOperatorAge: 21,
      privacyLawCode: 'CCPA / CPRA',
      privacyLawFullReference:
          'California Consumer Privacy Act (Cal. Civ. Code § 1798.100) & FTC Act § 5',
      dataProtectionAuthority:
          'California Privacy Protection Agency (CPPA) & Federal Trade Commission (FTC)',
      institutionalNatureLabel: 'Independent Contractor (1099-NEC / Gig Partner)',
      professionalRelationshipDescription:
          'Independent business-to-platform relationship governed by Form W-9 / IRS 1099-NEC reporting, DOL 29 CFR Part 795 economic reality criteria and applicable state Prop 22 / marketplace laws.',
      applicablePrimaryLaws: const [
        'Cal. Civ. Code § 1798.100 (CCPA/CPRA) — Consumer & Biometric Privacy Rights',
        'IRS 26 U.S.C. § 6041A / Form 1099-NEC & 1099-K Tax Reporting',
        'FTC Act Section 5 (15 U.S.C. § 45) — Fair Commercial & Consumer Practices',
        'State TNC / Commercial Motor Vehicle Financial Responsibility Statutes',
      ],
      insuranceRequirement:
          'Primary Commercial Liability / Contingent TNC Insurance matching state statutory minimums (e.g. US\$ 1,000,000 in active commercial period).',
      fiscalAndTaxComplianceNote:
          'Sales Tax nexus compliance by state/county, IRS W-9 onboarding and annual Form 1099-NEC / 1099-K issuance.',
      standardVatOrTaxPct: 7.5,
      complianceTermsVersion: 'OMNI-US-2026.1',
      localizedLegalDisclaimer:
          'OMNI onboarding screening performs initial identity, DMV driving history, and criminal background checks prior to activation alongside continuous behavioral risk monitoring. Screening does not constitute a statutory warranty of future conduct; material misrepresentation or safety violations may result in immediate account deactivation.',
      acceptances: const [
        I18nLegalAcceptanceItem(
          id: 'terms',
          title: 'Independent Contractor & Marketplace Services Agreement (1099-NEC)',
          summary:
              'I acknowledge acting as an independent business contractor (non-employee) responsible for my own W-9 tax filings, federal/state taxes, and commercial compliance.',
          legalBasis: 'IRS 26 U.S.C. § 6041A & State Marketplace Contractor Statutes',
          regulatoryAuthority: 'IRS / State Department of Labor & DMV',
        ),
        I18nLegalAcceptanceItem(
          id: 'privacy',
          title: 'Privacy Notice, CCPA/CPRA Rights & Biometric Consent',
          summary:
              'I consent to collection and processing of identity, geolocation, and biometric verification data with Right-to-Know and Right-to-Delete disclosures under CCPA/CPRA.',
          legalBasis: 'Cal. Civ. Code § 1798.100 & FTC Act § 5',
          regulatoryAuthority: 'CPPA / FTC',
        ),
        I18nLegalAcceptanceItem(
          id: 'conduct',
          title: 'Zero-Tolerance Safety, Anti-Discrimination & DOT Conduct Policy',
          summary:
              'I agree to strict compliance with federal/state non-discrimination (ADA), zero-intoxication mandates, and truthful operational reporting.',
          legalBasis: 'ADA 42 U.S.C. § 12181 & State Vehicle Codes',
          regulatoryAuthority: 'U.S. DOT / State Public Utilities Commissions',
        ),
        I18nLegalAcceptanceItem(
          id: 'safety',
          title: 'Operational Verification, OTP PIN & Continuous Audit Rite',
          summary:
              'I agree to mandatory identity re-verification triggers, commercial insurance maintenance, and multi-factor security protocols.',
          legalBasis: 'OMNI US Trust & Safety Compliance Standard',
          regulatoryAuthority: 'OMNI US Compliance Desk',
        ),
      ],
    ),
    I18nCountryRulePack(
      countryCode: 'PT',
      flagEmoji: '🇵🇹',
      countryNamePt: 'Portugal',
      countryNameLocal: 'Portugal',
      defaultLocale: 'pt_PT',
      languageCode: 'pt',
      currencyCode: 'EUR',
      currencySymbol: '€',
      currencyDecimals: 2,
      dialingCodeDdi: '+351',
      textDirection: TextFlowDirection.ltr,
      unitSystem: MeasurementUnitSystem.metric,
      datePattern: 'dd/MM/yyyy',
      timePattern: 'HH:mm',
      decimalSeparator: ',',
      thousandsSeparator: ' ',
      defaultTimezoneLabel: 'Europe/Lisbon (WET/WEST)',
      utcOffsetHours: 0,
      postalCodeLabel: 'Código Postal',
      postalCodeHint: '1000-001',
      postalRegex: RegExp(r'^\d{4}-\d{3}$'),
      stateProvinceLabel: 'Distrito',
      districtNeighborhoodLabel: 'Freguesia',
      personalTaxIdLabel: 'NIF',
      personalTaxIdHint: '9 dígitos',
      businessTaxIdLabel: 'NIPC / IVA',
      businessTaxIdHint: 'PT500000000',
      driverLicenseLabel: 'Carta de Condução + Certificado TVDE (IMT)',
      vehicleRegistrationLabel: 'DUA / Seguro Responsabilidade Civil + Inspeção IPO',
      documentValidationRule:
          'NIF/NIPC português (9 dígitos com módulo 11), Cartão de Cidadão e licença IMT aplicável.',
      minimumOperatorAge: 21,
      privacyLawCode: 'RGPD / GDPR',
      privacyLawFullReference:
          'Regulamento (UE) 2016/679 (RGPD) e Lei n.º 58/2019 (Execução Nacional)',
      dataProtectionAuthority: 'CNPD — Comissão Nacional de Proteção de Dados',
      institutionalNatureLabel: 'Prestador Independente / Operador Licenciado (Recibos Verdes / ENI / Lda)',
      professionalRelationshipDescription:
          'Relação comercial de prestação de serviços (Código Civil Art. 1154.º) com faturação via Autoridade Tributária (AT), compatível com enquadramento TVDE (Lei n.º 45/2018) ou operador comercial independente.',
      applicablePrimaryLaws: const [
        'Regulamento (UE) 2016/679 (RGPD) e Lei n.º 58/2019 — Proteção de Dados',
        'Lei n.º 45/2018 — Regime Jurídico da Atividade TVDE e Plataformas',
        'Decreto-Lei n.º 28/2019 — Faturação Eletrónica, ATCUD e SAF-T (PT)',
        'Lei n.º 24/96 — Lei de Defesa do Consumidor & Livro de Reclamações Eletrónico',
      ],
      insuranceRequirement:
          'Seguro Automóvel de Responsabilidade Civil e Acidentes Pessoais conforme Decreto-Lei n.º 291/2007 e Lei n.º 45/2018.',
      fiscalAndTaxComplianceNote:
          'IVA padrão de 23% (ou isenção Art. 53.º CIVA), emissão de Fatura-Recibo no Portal das Finanças (AT) com código ATCUD e exportação SAF-T.',
      standardVatOrTaxPct: 23.0,
      complianceTermsVersion: 'OMNI-PT-2026.1',
      localizedLegalDisclaimer:
          'A verificação documental da plataforma realiza conferência inicial de idoneidade, carta de condução/licenças e registo criminal antes da ativação, com monitorização contínua de risco. Esta verificação não substitui a responsabilidade civil do operador nem garante ausência de incidentes futuros; inconformidades implicam suspensão imediata.',
      acceptances: const [
        I18nLegalAcceptanceItem(
          id: 'terms',
          title: 'Contrato de Intermediação & Prestação de Serviços (Lei n.º 45/2018)',
          summary:
              'Aceito operar como prestador independente ou operador licenciado, cumprindo as obrigações fiscais perante a Autoridade Tributária (AT) e IMT.',
          legalBasis: 'Código Civil Art. 1154.º e Lei n.º 45/2018',
          regulatoryAuthority: 'IMT, I.P. / Autoridade Tributária (AT)',
        ),
        I18nLegalAcceptanceItem(
          id: 'privacy',
          title: 'Consentimento RGPD & Tratamento de Dados Biométricos',
          summary:
              'Confirmo o tratamento lícito de dados pessoais e biométricos (Art. 6.º e 9.º do RGPD), com direito de acesso, retificação e portabilidade junto à CNPD.',
          legalBasis: 'RGPD (UE) 2016/679 e Lei n.º 58/2019',
          regulatoryAuthority: 'CNPD',
        ),
        I18nLegalAcceptanceItem(
          id: 'conduct',
          title: 'Código de Conduta, Segurança Rodoviária & Tolerância Zero',
          summary:
              'Comprometo-me a respeitar o Código da Estrada português, direitos dos passageiros/consumidores e normas de segurança operacional.',
          legalBasis: 'Código da Estrada e Lei n.º 24/96',
          regulatoryAuthority: 'ANSR / ASAE',
        ),
        I18nLegalAcceptanceItem(
          id: 'safety',
          title: 'Rito de Segurança, Registo Criminal & Revalidação Periódica',
          summary:
              'Confirmo a veracidade do Certificado de Registo Criminal (Lei 113/2009 / IMT) e aceito validações biométricas periódicas.',
          legalBasis: 'Norma Europeia de Conformidade e Segurança OMNI',
          regulatoryAuthority: 'Auditoria OMNI Europa',
        ),
      ],
    ),
    I18nCountryRulePack(
      countryCode: 'ES',
      flagEmoji: '🇪🇸',
      countryNamePt: 'Espanha',
      countryNameLocal: 'España',
      defaultLocale: 'es_ES',
      languageCode: 'es',
      currencyCode: 'EUR',
      currencySymbol: '€',
      currencyDecimals: 2,
      dialingCodeDdi: '+34',
      textDirection: TextFlowDirection.ltr,
      unitSystem: MeasurementUnitSystem.metric,
      datePattern: 'dd/MM/yyyy',
      timePattern: 'HH:mm',
      decimalSeparator: ',',
      thousandsSeparator: '.',
      defaultTimezoneLabel: 'Europe/Madrid (CET/CEST)',
      utcOffsetHours: 1,
      postalCodeLabel: 'Código Postal',
      postalCodeHint: '28001',
      postalRegex: RegExp(r'^\d{5}$'),
      stateProvinceLabel: 'Provincia',
      districtNeighborhoodLabel: 'Barrio / Distrito',
      personalTaxIdLabel: 'DNI / NIE',
      personalTaxIdHint: '12345678Z',
      businessTaxIdLabel: 'NIF / CIF Empresa',
      businessTaxIdHint: 'B12345678',
      driverLicenseLabel: 'Permiso de Conducir (DGT) + Autorización VTC/Profesional',
      vehicleRegistrationLabel: 'Permiso de Circulación, Ficha Técnica ITV & Seguro',
      documentValidationRule:
          'DNI/NIE español (8 dígitos + letra de control) o CIF, permiso DGT vigente y certificado de antecedentes.',
      minimumOperatorAge: 21,
      privacyLawCode: 'RGPD / LOPDGDD',
      privacyLawFullReference:
          'Reglamento (UE) 2016/679 (RGPD) y Ley Orgánica 3/2018 (LOPDGDD)',
      dataProtectionAuthority: 'AEPD — Agencia Española de Protección de Datos',
      institutionalNatureLabel: 'Trabajador Autónomo (RETA) / Empresa Colaboradora',
      professionalRelationshipDescription:
          'Prestación mercantil o de trabajo autónomo bajo la Ley 20/2007 (Estatuto del Trabajo Autónomo) y Ley 16/1987 (LOTT), con alta en Seguridad Social (RETA) y AEAT.',
      applicablePrimaryLaws: const [
        'RGPD (UE) 2016/679 y LOPDGDD (Ley Orgánica 3/2018)',
        'Ley 20/2007 — Estatuto del Trabajo Autónomo (RETA)',
        'Ley 16/1987 (LOTT) & Real Decreto-ley 13/2018 — Transporte y Plataformas',
        'RD 1007/2023 (Veri*factu) & RDL 1/2007 Defensa de Consumidores y Usuarios',
      ],
      insuranceRequirement:
          'Seguro Obligatorio de Responsabilidad Civil y cobertura de ocupantes conforme al Real Decreto Legislativo 8/2004.',
      fiscalAndTaxComplianceNote:
          'IVA general 21%, facturación electrónica conforme al sistema Veri*factu / SII de la Agencia Tributaria (AEAT).',
      standardVatOrTaxPct: 21.0,
      complianceTermsVersion: 'OMNI-ES-2026.1',
      localizedLegalDisclaimer:
          'La verificación documental previa comprueba la identidad, habilitación DGT y antecedentes según la normativa española vigente, junto con gestión continua de riesgo. Esta revisión no constituye garantía absoluta frente a incidencias futuras; cualquier falsedad o incumplimiento conlleva la baja inmediata.',
      acceptances: const [
        I18nLegalAcceptanceItem(
          id: 'terms',
          title: 'Contrato de Colaboración Mercantil & Autónomo (Ley 20/2007)',
          summary:
              'Acepto prestar servicios de forma autónoma o societaria cumpliendo mis obligaciones ante la AEAT y Seguridad Social (RETA).',
          legalBasis: 'Ley 20/2007 y Código de Comercio',
          regulatoryAuthority: 'AEAT / Ministerio de Transportes',
        ),
        I18nLegalAcceptanceItem(
          id: 'privacy',
          title: 'Protección de Datos RGPD y LOPDGDD (Derechos ARSULIPO)',
          summary:
              'Consiento el tratamiento de datos identificativos, ubicación y biometría con garantías de acceso, rectificación y supresión ante la AEPD.',
          legalBasis: 'RGPD y Ley Orgánica 3/2018',
          regulatoryAuthority: 'AEPD',
        ),
        I18nLegalAcceptanceItem(
          id: 'conduct',
          title: 'Código Ético, Seguridad Vial DGT & Tolerancia Cero',
          summary:
              'Me comprometo al cumplimiento estricto de la normativa DGT, tasa cero de alcohol y respeto a los usuarios.',
          legalBasis: 'RDL 6/2015 Ley de Tráfico y RDL 1/2007',
          regulatoryAuthority: 'DGT / Consumo',
        ),
        I18nLegalAcceptanceItem(
          id: 'safety',
          title: 'Protocolo de Seguridad PIN/OTP y Revalidación Biométrica',
          summary:
              'Confirmo la autenticidad de la documentación aportada y acepto controles antifraude continuos.',
          legalBasis: 'Estándar de Seguridad Operacional OMNI España',
          regulatoryAuthority: 'Cumplimiento OMNI',
        ),
      ],
    ),
    I18nCountryRulePack(
      countryCode: 'AR',
      flagEmoji: '🇦🇷',
      countryNamePt: 'Argentina',
      countryNameLocal: 'Argentina',
      defaultLocale: 'es_AR',
      languageCode: 'es',
      currencyCode: 'ARS',
      currencySymbol: 'ARS\$',
      currencyDecimals: 2,
      dialingCodeDdi: '+54',
      textDirection: TextFlowDirection.ltr,
      unitSystem: MeasurementUnitSystem.metric,
      datePattern: 'dd/MM/yyyy',
      timePattern: 'HH:mm',
      decimalSeparator: ',',
      thousandsSeparator: '.',
      defaultTimezoneLabel: 'America/Argentina/Buenos_Aires (ART)',
      utcOffsetHours: -3,
      postalCodeLabel: 'Código Postal (CPA)',
      postalCodeHint: 'C1000AAA / 1000',
      postalRegex: RegExp(r'^([A-Z]?\d{4}[A-Z]{0,3})$', caseSensitive: false),
      stateProvinceLabel: 'Provincia / CABA',
      districtNeighborhoodLabel: 'Barrio / Partido',
      personalTaxIdLabel: 'DNI / CUIL',
      personalTaxIdHint: '20-12345678-9',
      businessTaxIdLabel: 'CUIT',
      businessTaxIdHint: '30-12345678-9',
      driverLicenseLabel: 'Licencia Nacional de Conducir Profesional + ReNR',
      vehicleRegistrationLabel: 'Cédula del Automotor + VTV/RTO + Póliza Comercial',
      documentValidationRule:
          'DNI (7-8 dígitos) o CUIL/CUIT de 11 dígitos con dígito verificador Módulo 11 (ARCA/AFIP).',
      minimumOperatorAge: 21,
      privacyLawCode: 'Ley 25.326 (PDPA)',
      privacyLawFullReference:
          'Ley Nacional N° 25.326 de Protección de los Datos Personales y Disposición AAIP',
      dataProtectionAuthority:
          'AAIP — Agencia de Acceso a la Información Pública',
      institutionalNatureLabel: 'Prestador Independiente / Monotributista (ARCA/AFIP)',
      professionalRelationshipDescription:
          'Locación de servicios autónoma bajo el Código Civil y Comercial (Arts. 1251-1279), inscripto en Monotributo o Régimen General ante ARCA (ex AFIP).',
      applicablePrimaryLaws: const [
        'Ley N° 25.326 — Protección de Datos Personales (Habeas Data)',
        'Código Civil y Comercial (Arts. 1251-1279) — Contratos de Servicios',
        'Ley N° 24.240 — Ley de Defensa del Consumidor',
        'Ley N° 24.449 — Ley Nacional de Tránsito y Seguridad Vial',
      ],
      insuranceRequirement:
          'Seguro Obligatorio de Responsabilidad Civil hacia terceros transportados y no transportados (SSN Art. 68 Ley 24.449).',
      fiscalAndTaxComplianceNote:
          'IVA general 21%, facturación electrónica obligatoria mediante Comprobantes en Línea / WebServices ARCA (ex AFIP) e Ingresos Brutos jurisdiccional.',
      standardVatOrTaxPct: 21.0,
      complianceTermsVersion: 'OMNI-AR-2026.1',
      localizedLegalDisclaimer:
          'La validación documental realiza controles iniciales de identidad, licencia y antecedentes previos a la habilitación junto con monitoreo conductual continuo. No constituye garantía absoluta sobre hechos futuros; inconsistencias o infracciones derivan en suspensión preventiva.',
      acceptances: const [
        I18nLegalAcceptanceItem(
          id: 'terms',
          title: 'Acuerdo de Prestación Independiente / Monotributo (CCyC Art. 1251)',
          summary:
              'Declaro actuar en forma autónoma sin relación de dependencia laboral, asumiendo mis obligaciones tributarias ante ARCA.',
          legalBasis: 'Código Civil y Comercial Arts. 1251-1279',
          regulatoryAuthority: 'ARCA (ex AFIP)',
        ),
        I18nLegalAcceptanceItem(
          id: 'privacy',
          title: 'Consentimiento Ley 25.326 de Protección de Datos Personales',
          summary:
              'Autorizo el tratamiento de mis datos personales, biométricos y GPS conforme a la Ley 25.326, con facultad de acceso y rectificación ante la AAIP.',
          legalBasis: 'Ley N° 25.326 Art. 5 y 6',
          regulatoryAuthority: 'AAIP',
        ),
        I18nLegalAcceptanceItem(
          id: 'conduct',
          title: 'Normas de Convivencia, Tránsito y Tolerancia Cero',
          summary:
              'Acepto cumplir la Ley de Tránsito 24.449 (alcohol cero), respeto al consumidor y veracidad en cada operación.',
          legalBasis: 'Ley N° 24.449 y Ley N° 24.240',
          regulatoryAuthority: 'ANSV / Defensa del Consumidor',
        ),
        I18nLegalAcceptanceItem(
          id: 'safety',
          title: 'Protocolo de Seguridad Operativa y Revalidación Facial',
          summary:
              'Confirmo la autenticidad de mi documentación y habilitación vigente.',
          legalBasis: 'Política de Seguridad OMNI Argentina',
          regulatoryAuthority: 'Cumplimiento OMNI',
        ),
      ],
    ),
    I18nCountryRulePack(
      countryCode: 'GB',
      flagEmoji: '🇬🇧',
      countryNamePt: 'Reino Unido',
      countryNameLocal: 'United Kingdom',
      defaultLocale: 'en_GB',
      languageCode: 'en',
      currencyCode: 'GBP',
      currencySymbol: '£',
      currencyDecimals: 2,
      dialingCodeDdi: '+44',
      textDirection: TextFlowDirection.ltr,
      unitSystem: MeasurementUnitSystem.imperial,
      datePattern: 'dd/MM/yyyy',
      timePattern: 'HH:mm',
      decimalSeparator: '.',
      thousandsSeparator: ',',
      defaultTimezoneLabel: 'Europe/London (GMT/BST)',
      utcOffsetHours: 0,
      postalCodeLabel: 'Postcode',
      postalCodeHint: 'SW1A 1AA',
      postalRegex: RegExp(r'^[A-Z]{1,2}\d[A-Z\d]?\s?\d[A-Z]{2}$', caseSensitive: false),
      stateProvinceLabel: 'County / Nation',
      districtNeighborhoodLabel: 'Borough / Ward',
      personalTaxIdLabel: 'NINO (NI Number)',
      personalTaxIdHint: 'QQ 12 34 56 C',
      businessTaxIdLabel: 'UTR / VAT Number',
      businessTaxIdHint: 'GB123456789',
      driverLicenseLabel: 'DVLA Licence + Enhanced DBS & PHV Licence',
      vehicleRegistrationLabel: 'V5C Logbook + MOT + Hire & Reward Insurance',
      documentValidationRule:
          'UK National Insurance Number (NINO), DVLA share code, Enhanced DBS certificate and local Council/TfL PHV licensing.',
      minimumOperatorAge: 21,
      privacyLawCode: 'UK GDPR + DPA 2018',
      privacyLawFullReference:
          'UK General Data Protection Regulation & Data Protection Act 2018',
      dataProtectionAuthority: "ICO — Information Commissioner's Office",
      institutionalNatureLabel: 'Self-Employed Partner / Limb (b) Worker (HMRC Self Assessment)',
      professionalRelationshipDescription:
          'Regulated commercial partnership compatible with UK Self Assessment (HMRC UTR) or Limb (b) worker statutory protections (Employment Rights Act 1996 s.230(3)(b)) and local authority licensing.',
      applicablePrimaryLaws: const [
        'UK GDPR & Data Protection Act 2018 (ICO Enforcement)',
        'Local Government (Miscellaneous Provisions) Act 1976 / Private Hire (London) Act 1998',
        'Consumer Rights Act 2015 & Equality Act 2010',
        'HMRC Making Tax Digital (MTD) & Finance Act VAT 20% Rules',
      ],
      insuranceRequirement:
          'Valid UK Hire & Reward / Commercial Liability Insurance (Road Traffic Act 1988 Part VI).',
      fiscalAndTaxComplianceNote:
          'Standard UK VAT 20%, HMRC Making Tax Digital (MTD) digital records and annual Self Assessment (SA100) reporting.',
      standardVatOrTaxPct: 20.0,
      complianceTermsVersion: 'OMNI-UK-2026.1',
      localizedLegalDisclaimer:
          'Platform verification validates identity, Right-to-Work, DVLA status and Enhanced DBS records prior to onboarding alongside ongoing behavioural risk auditing. It does not guarantee future events; inaccurate records or safety breaches result in immediate suspension.',
      acceptances: const [
        I18nLegalAcceptanceItem(
          id: 'terms',
          title: 'UK Partner Services & Regulatory Compliance Agreement',
          summary:
              'I confirm holding valid Right-to-Work, HMRC tax registration (UTR) and required local licensing for services performed in the United Kingdom.',
          legalBasis: 'Consumer Rights Act 2015 & Local Licensing Acts',
          regulatoryAuthority: 'HMRC / Local Licensing Authority (TfL / Councils)',
        ),
        I18nLegalAcceptanceItem(
          id: 'privacy',
          title: 'UK GDPR & Data Protection Act 2018 Privacy Notice',
          summary:
              'I consent to lawful processing of identity, biometric and location data under UK GDPR Art. 6 & Art. 9 with ICO oversight.',
          legalBasis: 'UK GDPR & Data Protection Act 2018',
          regulatoryAuthority: 'ICO',
        ),
        I18nLegalAcceptanceItem(
          id: 'conduct',
          title: 'Equality Act, Road Safety & Zero-Tolerance Policy',
          summary:
              'I uphold Equality Act 2010 accessibility duties, zero-impairment road rules, and anti-fraud standards.',
          legalBasis: 'Road Traffic Act 1988 & Equality Act 2010',
          regulatoryAuthority: 'DVSA / Police',
        ),
        I18nLegalAcceptanceItem(
          id: 'safety',
          title: 'Safety Verification, Enhanced DBS & Biometric Re-Check',
          summary:
              'I acknowledge ongoing facial re-authentication, OTP PIN rides/orders, and incident audit procedures.',
          legalBasis: 'OMNI UK Trust & Compliance Charter',
          regulatoryAuthority: 'OMNI UK Compliance',
        ),
      ],
    ),
    I18nCountryRulePack(
      countryCode: 'DE',
      flagEmoji: '🇩🇪',
      countryNamePt: 'Alemanha',
      countryNameLocal: 'Deutschland',
      defaultLocale: 'de_DE',
      languageCode: 'de',
      currencyCode: 'EUR',
      currencySymbol: '€',
      currencyDecimals: 2,
      dialingCodeDdi: '+49',
      textDirection: TextFlowDirection.ltr,
      unitSystem: MeasurementUnitSystem.metric,
      datePattern: 'dd.MM.yyyy',
      timePattern: 'HH:mm',
      decimalSeparator: ',',
      thousandsSeparator: '.',
      defaultTimezoneLabel: 'Europe/Berlin (CET/CEST)',
      utcOffsetHours: 1,
      postalCodeLabel: 'Postleitzahl (PLZ)',
      postalCodeHint: '10115',
      postalRegex: RegExp(r'^\d{5}$'),
      stateProvinceLabel: 'Bundesland',
      districtNeighborhoodLabel: 'Stadtteil / Bezirk',
      personalTaxIdLabel: 'Steuer-ID',
      personalTaxIdHint: '11 Ziffern',
      businessTaxIdLabel: 'USt-IdNr.',
      businessTaxIdHint: 'DE123456789',
      driverLicenseLabel: 'Führerschein + Personenbeförderungsschein (P-Schein)',
      vehicleRegistrationLabel: 'Zulassungsbescheinigung Teil I + TÜV HU/AU',
      documentValidationRule:
          'Steuer-ID (11 Stellen) / USt-IdNr., Personalausweis, Führungszeugnis und gewerbliche Erlaubnis nach PBefG.',
      minimumOperatorAge: 21,
      privacyLawCode: 'DSGVO + BDSG',
      privacyLawFullReference:
          'Datenschutz-Grundverordnung (EU 2016/679) & Bundesdatenschutzgesetz (BDSG)',
      dataProtectionAuthority:
          'BfDI & Landesdatenschutzbeauftragte',
      institutionalNatureLabel: 'Selbstständiger Gewerbetreibender / Partnerunternehmen (HGB § 84)',
      professionalRelationshipDescription:
          'Selbstständige gewerbliche Tätigkeit mit Gewerbeanmeldung (§ 14 GewO) und steuerlicher Registrierung beim Finanzamt.',
      applicablePrimaryLaws: const [
        'DSGVO (EU 2016/679) & BDSG — Datenschutz & Biometrie-Einwilligung',
        'PBefG §§ 46-50 — Personenbeförderungsgesetz & Mietwagen-/Vermittlungspflicht',
        'GoBD & KassenSichV (TSE) — Ordnungsmäßige elektronische Buchführung',
        'BGB & StVO — Bürgerliches Gesetzbuch und Straßenverkehrs-Ordnung',
      ],
      insuranceRequirement:
          'Kfz-Haftpflichtversicherung mit gewerblicher Deckung gemäß Pflichtversicherungsgesetz (PflVG).',
      fiscalAndTaxComplianceNote:
          'Regelsteuersatz 19% USt (7% ermäßigt), GoBD-konforme e-Rechnung (XRechnung/ZUGFeRD) und TSE-Belegpflicht.',
      standardVatOrTaxPct: 19.0,
      complianceTermsVersion: 'OMNI-DE-2026.1',
      localizedLegalDisclaimer:
          'Die Dokumentenprüfung umfasst eine initiale Kontrolle der Identität, Fahrerlaubnis und behördlichen Nachweise sowie eine laufende Risikobewertung. Sie stellt keine Garantie für zukünftige Ereignisse dar; Verstöße führen zur sofortigen Sperrung.',
      acceptances: const [
        I18nLegalAcceptanceItem(
          id: 'terms',
          title: 'Partner- und Dienstleistungsvertrag (HGB § 84 / BGB § 611)',
          summary:
              'Ich bestätige meine selbstständige gewerbliche Tätigkeit inklusive Gewerbeanmeldung und steuerlicher Pflichterfüllung.',
          legalBasis: 'BGB / HGB / GewO § 14',
          regulatoryAuthority: 'Gewerbeamt / Finanzamt',
        ),
        I18nLegalAcceptanceItem(
          id: 'privacy',
          title: 'Datenschutzerklärung gemäß DSGVO & BDSG',
          summary:
              'Ich willige in die Verarbeitung meiner Identitäts-, Standort- und Biometriedaten gemäß Art. 6 und Art. 9 DSGVO ein.',
          legalBasis: 'DSGVO (EU) 2016/679 & BDSG',
          regulatoryAuthority: 'BfDI / Datenschutzaufsicht',
        ),
        I18nLegalAcceptanceItem(
          id: 'conduct',
          title: 'Verhaltenskodex, StVO-Sicherheit & Null-Toleranz-Richtlinie',
          summary:
              'Ich verpflichte mich zur strikten Einhaltung der StVO, des PBefG und der Null-Toleranz-Regeln.',
          legalBasis: 'StVO & PBefG',
          regulatoryAuthority: 'Verkehrsbehörden',
        ),
        I18nLegalAcceptanceItem(
          id: 'safety',
          title: 'Sicherheitsunterweisung & laufende Verifizierung',
          summary:
              'Ich bestätige die Echtheit aller Nachweise sowie die Akzeptanz laufender Sicherheitskontrollen.',
          legalBasis: 'OMNI Compliance Standard Deutschland',
          regulatoryAuthority: 'OMNI Revision',
        ),
      ],
    ),
    I18nCountryRulePack(
      countryCode: 'FR',
      flagEmoji: '🇫🇷',
      countryNamePt: 'França',
      countryNameLocal: 'France',
      defaultLocale: 'fr_FR',
      languageCode: 'fr',
      currencyCode: 'EUR',
      currencySymbol: '€',
      currencyDecimals: 2,
      dialingCodeDdi: '+33',
      textDirection: TextFlowDirection.ltr,
      unitSystem: MeasurementUnitSystem.metric,
      datePattern: 'dd/MM/yyyy',
      timePattern: 'HH:mm',
      decimalSeparator: ',',
      thousandsSeparator: ' ',
      defaultTimezoneLabel: 'Europe/Paris (CET/CEST)',
      utcOffsetHours: 1,
      postalCodeLabel: 'Code Postal',
      postalCodeHint: '75001',
      postalRegex: RegExp(r'^\d{5}$'),
      stateProvinceLabel: 'Région / Département',
      districtNeighborhoodLabel: 'Arrondissement / Quartier',
      personalTaxIdLabel: 'Numéro Fiscal (SPI)',
      personalTaxIdHint: '13 chiffres',
      businessTaxIdLabel: 'SIRET / TVA Intracom.',
      businessTaxIdHint: '14 chiffres (SIRET)',
      driverLicenseLabel: 'Permis de Conduire + Carte Professionnelle VTC/Capacitaire',
      vehicleRegistrationLabel: 'Certificat d’Immatriculation + Contrôle Technique + RC Pro',
      documentValidationRule:
          'Numéro SIRET (14 chiffres / algorithme Luhn), pièce d’identité CNI/Passeport et extrait Kbis ou INSEE.',
      minimumOperatorAge: 21,
      privacyLawCode: 'RGPD + Loi 78-17',
      privacyLawFullReference:
          'RGPD (UE) 2016/679 et Loi Informatique et Libertés n° 78-17',
      dataProtectionAuthority: 'CNIL — Commission Nationale de l’Informatique et des Libertés',
      institutionalNatureLabel: 'Travailleur Indépendant / Micro-entrepreneur (URSSAF)',
      professionalRelationshipDescription:
          'Relation commerciale indépendante encadrée par le Code des Transports (L3120-1), la Loi d’Orientation des Mobilités (LOM n° 2019-1428) et l’affiliation URSSAF.',
      applicablePrimaryLaws: const [
        'RGPD & Loi Informatique et Libertés n° 78-17 (CNIL)',
        'Code des Transports L3120-1 & Loi LOM n° 2019-1428 (Dialogue Social Plateformes)',
        'Code de la Consommation & Obligation Factur-X (EN 16931)',
        'Code de la Route — Sécurité et aptitude professionnelle',
      ],
      insuranceRequirement:
          'Assurance Responsabilité Civile Professionnelle (RC Pro) et transport à titre onéreux (Code des Assurances Art. L211-1).',
      fiscalAndTaxComplianceNote:
          'TVA standard 20% (ou franchise en base Art. 293 B du CGI), facturation électronique Factur-X et déclaration URSSAF/DGFiP.',
      standardVatOrTaxPct: 20.0,
      complianceTermsVersion: 'OMNI-FR-2026.1',
      localizedLegalDisclaimer:
          'La vérification documentaire assure un contrôle préalable d’identité, de casier (B2/B3 selon activité) et de titres professionnels, complété par une analyse comportementale continue. Elle ne garantit pas l’absence de tout incident ultérieur.',
      acceptances: const [
        I18nLegalAcceptanceItem(
          id: 'terms',
          title: 'Contrat de Partenariat Indépendant & Charte LOM (Code des Transports)',
          summary:
              'J’atteste exercer en qualité de travailleur indépendant immatriculé (SIRET/URSSAF) dans le respect de la Loi LOM.',
          legalBasis: 'Code des Transports L3120-1 & Loi n° 2019-1428',
          regulatoryAuthority: 'ARPE / URSSAF / Ministère des Transports',
        ),
        I18nLegalAcceptanceItem(
          id: 'privacy',
          title: 'Consentement RGPD & Protection des Données Biométriques (CNIL)',
          summary:
              'J’accepte le traitement sécurisé de mes données d’identité, géolocalisation et biométrie conformément aux directives CNIL.',
          legalBasis: 'RGPD & Loi n° 78-17',
          regulatoryAuthority: 'CNIL',
        ),
        I18nLegalAcceptanceItem(
          id: 'conduct',
          title: 'Charte Éthique, Code de la Route & Tolérance Zéro',
          summary:
              'Je m’engage à respecter le Code de la Route, la non-discrimination et l’intégrité des documents fournis.',
          legalBasis: 'Code de la Route & Code de la Consommation',
          regulatoryAuthority: 'DGCCRF / Sécurité Routière',
        ),
        I18nLegalAcceptanceItem(
          id: 'safety',
          title: 'Protocole de Sécurité OTP & Revalidation Continue',
          summary:
              'Je valide les procédures de sécurité, PIN client et contrôles biométriques aléatoires.',
          legalBasis: 'Charte Sécurité OMNI France',
          regulatoryAuthority: 'Conformité OMNI',
        ),
      ],
    ),
    I18nCountryRulePack(
      countryCode: 'IT',
      flagEmoji: '🇮🇹',
      countryNamePt: 'Itália',
      countryNameLocal: 'Italia',
      defaultLocale: 'it_IT',
      languageCode: 'it',
      currencyCode: 'EUR',
      currencySymbol: '€',
      currencyDecimals: 2,
      dialingCodeDdi: '+39',
      textDirection: TextFlowDirection.ltr,
      unitSystem: MeasurementUnitSystem.metric,
      datePattern: 'dd/MM/yyyy',
      timePattern: 'HH:mm',
      decimalSeparator: ',',
      thousandsSeparator: '.',
      defaultTimezoneLabel: 'Europe/Rome (CET/CEST)',
      utcOffsetHours: 1,
      postalCodeLabel: 'CAP (Codice Postale)',
      postalCodeHint: '00184',
      postalRegex: RegExp(r'^\d{5}$'),
      stateProvinceLabel: 'Provincia (Sigla)',
      districtNeighborhoodLabel: 'Quartiere / Frazione',
      personalTaxIdLabel: 'Codice Fiscale',
      personalTaxIdHint: 'RSSMRA85M01H501Z',
      businessTaxIdLabel: 'Partita IVA',
      businessTaxIdHint: 'IT12345678901',
      driverLicenseLabel: 'Patente di Guida + CQC / Iscrizione Ruolo Conducenti',
      vehicleRegistrationLabel: 'Carta di Circolazione + Revisione + RCA Commerciale',
      documentValidationRule:
          'Codice Fiscale italiano (16 caratteri alfanumerici) e Partita IVA (11 cifre).',
      minimumOperatorAge: 21,
      privacyLawCode: 'GDPR + Codice Privacy',
      privacyLawFullReference:
          'Regolamento (UE) 2016/679 e D.Lgs. 196/2003 (modificato da D.Lgs. 101/2018)',
      dataProtectionAuthority:
          'Garante per la Protezione dei Dati Personali',
      institutionalNatureLabel: 'Lavoratore Autonomo / Titolare di Partita IVA (Art. 2222 c.c.)',
      professionalRelationshipDescription:
          'Contratto d’opera autonomo ai sensi dell’art. 2222 Codice Civile con fatturazione elettronica tramite Sistema di Interscambio (SDI).',
      applicablePrimaryLaws: const [
        'GDPR (UE) 2016/679 & D.Lgs. 196/2003 (Codice Privacy)',
        'Codice Civile Art. 2222 — Contratto d’opera e lavoro autonomo',
        'Legge n. 21/1992 & Codice della Strada (D.Lgs. 285/1992)',
        'D.Lgs. 127/2015 — Fatturazione Elettronica FatturaPA (SDI)',
      ],
      insuranceRequirement:
          'Assicurazione RCA obbligatoria per uso professionale / terzi trasportati (Codice delle Assicurazioni Private).',
      fiscalAndTaxComplianceNote:
          'IVA ordinaria 22% (o Regime Forfettario L. 190/2014), emissione obbligatoria di Fattura Elettronica XML al Sistema di Interscambio (SDI).',
      standardVatOrTaxPct: 22.0,
      complianceTermsVersion: 'OMNI-IT-2026.1',
      localizedLegalDisclaimer:
          'La verifica documentale effettua controlli preliminari di identità e abilitazione con monitoraggio continuo del rischio. Non garantisce l’assenza assoluta di eventi futuri; false dichiarazioni comportano sospensione immediata.',
      acceptances: const [
        I18nLegalAcceptanceItem(
          id: 'terms',
          title: 'Contratto di Collaborazione Autonoma (Art. 2222 c.c.)',
          summary:
              'Dichiaro di operare autonomamente con regolare posizione fiscale (Codice Fiscale / Partita IVA) e licenze richieste.',
          legalBasis: 'Codice Civile Art. 2222 e Legge n. 21/1992',
          regulatoryAuthority: 'Agenzia delle Entrate / CCIAA',
        ),
        I18nLegalAcceptanceItem(
          id: 'privacy',
          title: 'Informativa Privacy GDPR & Consenso Biometrico',
          summary:
              'Acconsento al trattamento dei dati anagrafici, di localizzazione e biometrici secondo GDPR e D.Lgs. 196/2003.',
          legalBasis: 'GDPR & D.Lgs. 196/2003',
          regulatoryAuthority: 'Garante Privacy',
        ),
        I18nLegalAcceptanceItem(
          id: 'conduct',
          title: 'Codice Etico, Codice della Strada & Tolleranza Zero',
          summary:
              'Mi impegno a rispettare il Codice della Strada e la sicurezza degli utenti senza alcuna tolleranza verso condotte illecite.',
          legalBasis: 'D.Lgs. 285/1992 & Codice del Consumo',
          regulatoryAuthority: 'MIT / Autorità Locali',
        ),
        I18nLegalAcceptanceItem(
          id: 'safety',
          title: 'Protocollo Operativo di Sicurezza e Controllo Continuo',
          summary:
              'Confermo l’autenticità dei documenti e accetto verifiche biometriche periodiche.',
          legalBasis: 'Standard Sicurezza OMNI Italia',
          regulatoryAuthority: 'Compliance OMNI',
        ),
      ],
    ),
    I18nCountryRulePack(
      countryCode: 'MX',
      flagEmoji: '🇲🇽',
      countryNamePt: 'México',
      countryNameLocal: 'México',
      defaultLocale: 'es_MX',
      languageCode: 'es',
      currencyCode: 'MXN',
      currencySymbol: 'MX\$',
      currencyDecimals: 2,
      dialingCodeDdi: '+52',
      textDirection: TextFlowDirection.ltr,
      unitSystem: MeasurementUnitSystem.metric,
      datePattern: 'dd/MM/yyyy',
      timePattern: 'HH:mm',
      decimalSeparator: '.',
      thousandsSeparator: ',',
      defaultTimezoneLabel: 'America/Mexico_City (CST)',
      utcOffsetHours: -6,
      postalCodeLabel: 'Código Postal',
      postalCodeHint: '06600',
      postalRegex: RegExp(r'^\d{5}$'),
      stateProvinceLabel: 'Estado (CDMX/Entidad)',
      districtNeighborhoodLabel: 'Colonia / Alcaldía',
      personalTaxIdLabel: 'CURP / RFC Persona',
      personalTaxIdHint: '18 chars CURP / 13 RFC',
      businessTaxIdLabel: 'RFC Empresa',
      businessTaxIdHint: 'ABC123456XYZ',
      driverLicenseLabel: 'Licencia de Conducir Vigente + Constancia Vehicular',
      vehicleRegistrationLabel: 'Tarjeta de Circulación, Verificación & Póliza Amplia',
      documentValidationRule:
          'CURP (18 caracteres), RFC válido ante el SAT (12 o 13 caracteres) e identificación INE/Pasaporte.',
      minimumOperatorAge: 21,
      privacyLawCode: 'LFPDPPP',
      privacyLawFullReference:
          'Ley Federal de Protección de Datos Personales en Posesión de los Particulares',
      dataProtectionAuthority: 'Autoridad Garante Federal de Protección de Datos (ex INAI / SABG)',
      institutionalNatureLabel: 'Prestador Independiente — Régimen Plataformas Tecnológicas (SAT)',
      professionalRelationshipDescription:
          'Prestación de servicios independiente con retenciones fiscales conforme al Art. 113-A de la LISR y emisión de CFDI 4.0 ante el SAT.',
      applicablePrimaryLaws: const [
        'LFPDPPP — Aviso de Privacidad y Derechos ARCO',
        'LISR Art. 113-A & LIVA Art. 18-J — Régimen Fiscal de Plataformas Tecnológicas',
        'Ley Federal de Protección al Consumidor (PROFECO)',
        'Reglamentos Estatales de Movilidad y Seguridad Vial',
      ],
      insuranceRequirement:
          'Póliza de Seguro de Responsabilidad Civil Amplia y cobertura para ocupantes/terceros.',
      fiscalAndTaxComplianceNote:
          'IVA 16% + retenciones ISR/IVA de plataforma (Art. 113-A LISR) con timbrado CFDI 4.0 ante el SAT.',
      standardVatOrTaxPct: 16.0,
      complianceTermsVersion: 'OMNI-MX-2026.1',
      localizedLegalDisclaimer:
          'La validación documental realiza filtros previos de identidad, licencia y antecedentes con monitoreo conductual continuo, sin garantizar inmunidad frente a eventos futuros.',
      acceptances: const [
        I18nLegalAcceptanceItem(
          id: 'terms',
          title: 'Contrato de Prestación Independiente (LISR Art. 113-A)',
          summary:
              'Reconozco actuar de forma independiente sujeto al régimen fiscal de plataformas tecnológicas del SAT y sin relación laboral subordinada.',
          legalBasis: 'Código Civil Federal Art. 2606 & LISR Art. 113-A',
          regulatoryAuthority: 'SAT / Secretaría de Movilidad',
        ),
        I18nLegalAcceptanceItem(
          id: 'privacy',
          title: 'Aviso de Privacidad Integral LFPDPPP (Derechos ARCO)',
          summary:
              'Autorizo el tratamiento de datos personales, biométricos y GPS conforme a la LFPDPPP.',
          legalBasis: 'LFPDPPP Arts. 8, 15 y 16',
          regulatoryAuthority: 'Autoridad de Protección de Datos MX',
        ),
        I18nLegalAcceptanceItem(
          id: 'conduct',
          title: 'Código de Ética, Seguridad Vial y Cero Tolerancia',
          summary:
              'Acepto cumplir las leyes viales, trato digno PROFECO y políticas antifraude.',
          legalBasis: 'LFPC PROFECO & Ley General de Movilidad',
          regulatoryAuthority: 'PROFECO / SEMOVI',
        ),
        I18nLegalAcceptanceItem(
          id: 'safety',
          title: 'Rito de Seguridad OTP y Revalidación Biométrica',
          summary:
              'Confirmo la autenticidad documental y monitoreo continuo de seguridad.',
          legalBasis: 'Estándar OMNI México',
          regulatoryAuthority: 'Auditoría OMNI',
        ),
      ],
    ),
    I18nCountryRulePack(
      countryCode: 'CA',
      flagEmoji: '🇨🇦',
      countryNamePt: 'Canadá',
      countryNameLocal: 'Canada',
      defaultLocale: 'en_CA',
      languageCode: 'en',
      currencyCode: 'CAD',
      currencySymbol: 'CA\$',
      currencyDecimals: 2,
      dialingCodeDdi: '+1',
      textDirection: TextFlowDirection.ltr,
      unitSystem: MeasurementUnitSystem.metric,
      datePattern: 'yyyy-MM-dd',
      timePattern: 'HH:mm',
      decimalSeparator: '.',
      thousandsSeparator: ',',
      defaultTimezoneLabel: 'America/Toronto (EST/EDT)',
      utcOffsetHours: -5,
      postalCodeLabel: 'Postal Code',
      postalCodeHint: 'M5V 3L9',
      postalRegex: RegExp(r'^[ABCEGHJ-NPRSTVXY]\d[ABCEGHJ-NPRSTV-Z]\s?\d[ABCEGHJ-NPRSTV-Z]\d$', caseSensitive: false),
      stateProvinceLabel: 'Province / Territory',
      districtNeighborhoodLabel: 'District / Borough',
      personalTaxIdLabel: 'SIN (Social Insurance)',
      personalTaxIdHint: '000-000-000',
      businessTaxIdLabel: 'CRA BN / GST-HST',
      businessTaxIdHint: '123456789RT0001',
      driverLicenseLabel: "Provincial Driver's Licence + Police Information Check",
      vehicleRegistrationLabel: 'Provincial Registration, Safety Certificate & Commercial Policy',
      documentValidationRule:
          'Canadian SIN / CRA Business Number (9 digits + program ID), provincial licence and clean vulnerable-sector/police check.',
      minimumOperatorAge: 21,
      privacyLawCode: 'PIPEDA / Law 25',
      privacyLawFullReference:
          'Personal Information Protection and Electronic Documents Act (S.C. 2000, c. 5) & Quebec Law 25',
      dataProtectionAuthority:
          'OPC — Office of the Privacy Commissioner of Canada',
      institutionalNatureLabel: 'Independent Contractor (CRA T4A / Self-Employed Business)',
      professionalRelationshipDescription:
          'Independent commercial contractor registered with Canada Revenue Agency (CRA) for GST/HST and T4A self-employed income reporting.',
      applicablePrimaryLaws: const [
        'PIPEDA (S.C. 2000, c. 5) & Provincial Privacy Acts (Quebec Law 25 / PIPA)',
        'Income Tax Act & Excise Tax Act (CRA GST/HST & T4A Reporting)',
        'Provincial Highway Traffic Acts & Municipal Bylaw Licensing',
        'Competition Act & Provincial Consumer Protection Statutes',
      ],
      insuranceRequirement:
          'Provincial Commercial Auto / Rideshare Endorsement Insurance meeting statutory third-party liability limits.',
      fiscalAndTaxComplianceNote:
          'Federal GST (5%) plus applicable Provincial PST/HST (5%–15%), CRA Business Number (BN) invoicing.',
      standardVatOrTaxPct: 13.0,
      complianceTermsVersion: 'OMNI-CA-2026.1',
      localizedLegalDisclaimer:
          'Onboarding checks review identity, driving abstracts and background screening prior to activation alongside ongoing risk telemetry. Screening does not guarantee future performance; breaches result in suspension.',
      acceptances: const [
        I18nLegalAcceptanceItem(
          id: 'terms',
          title: 'Canadian Independent Contractor & Commercial Compliance Agreement',
          summary:
              'I confirm operating as an independent contractor responsible for CRA T4A income and GST/HST obligations.',
          legalBasis: 'Canadian Common Law / Civil Code of Quebec & CRA Guidelines',
          regulatoryAuthority: 'CRA / Provincial Transport Authorities',
        ),
        I18nLegalAcceptanceItem(
          id: 'privacy',
          title: 'PIPEDA & Provincial Privacy Consent (Express Biometric Notice)',
          summary:
              'I consent to identity, location, and biometric verification processing under PIPEDA Fair Information Principles.',
          legalBasis: 'PIPEDA S.C. 2000, c. 5',
          regulatoryAuthority: 'OPC',
        ),
        I18nLegalAcceptanceItem(
          id: 'conduct',
          title: 'Safety, Human Rights & Zero-Tolerance Conduct Code',
          summary:
              'I comply with Canadian Human Rights standards, zero-impairment driving laws, and truthful reporting.',
          legalBasis: 'Criminal Code & Provincial Traffic Acts',
          regulatoryAuthority: 'Provincial Regulators',
        ),
        I18nLegalAcceptanceItem(
          id: 'safety',
          title: 'Security Verification, OTP & Continuous Re-Authentication',
          summary:
              'I accept ongoing document verification and real-time facial re-check protocols.',
          legalBasis: 'OMNI Canada Safety Framework',
          regulatoryAuthority: 'OMNI Canada Compliance',
        ),
      ],
    ),
    I18nCountryRulePack(
      countryCode: 'JP',
      flagEmoji: '🇯🇵',
      countryNamePt: 'Japão',
      countryNameLocal: '日本',
      defaultLocale: 'ja_JP',
      languageCode: 'ja',
      currencyCode: 'JPY',
      currencySymbol: '¥',
      currencyDecimals: 0,
      dialingCodeDdi: '+81',
      textDirection: TextFlowDirection.ltr,
      unitSystem: MeasurementUnitSystem.metric,
      datePattern: 'yyyy/MM/dd',
      timePattern: 'HH:mm',
      decimalSeparator: '.',
      thousandsSeparator: ',',
      defaultTimezoneLabel: 'Asia/Tokyo (JST)',
      utcOffsetHours: 9,
      postalCodeLabel: '郵便番号 (Postal Code)',
      postalCodeHint: '100-0001',
      postalRegex: RegExp(r'^\d{3}-?\d{4}$'),
      stateProvinceLabel: '都道府県 (Prefecture)',
      districtNeighborhoodLabel: '市区町村 (Ward/City)',
      personalTaxIdLabel: 'マイナンバー (My Number)',
      personalTaxIdHint: '12桁',
      businessTaxIdLabel: '適格請求書登録番号 (Invoice T-Number)',
      businessTaxIdHint: 'T1234567890123',
      driverLicenseLabel: '運転免許証 (第一種 / 第二種免許)',
      vehicleRegistrationLabel: '自動車検査証 (車検証) & 自賠責/任意保険',
      documentValidationRule:
          '個人番号(12桁) / 法人番号(13桁)、適格請求書発行事業者登録番号(T+13桁)及び運転免許証確認。',
      minimumOperatorAge: 21,
      privacyLawCode: 'APPI (個人情報保護法)',
      privacyLawFullReference:
          '個人情報の保護に関する法律 (Act No. 57 of 2003 — APPI)',
      dataProtectionAuthority: 'PPC — 個人情報保護委員会 (Personal Information Protection Commission)',
      institutionalNatureLabel: '個人事業主 / 業務委託パートナー (民法第632条・656条)',
      professionalRelationshipDescription:
          '雇用関係のない独立した業務委託・準委任契約（民法）および国税庁インボイス制度（適格請求書等保存方式）に準拠した取引関係。',
      applicablePrimaryLaws: const [
        '個人情報の保護に関する法律 (APPI) — 利用目的の明示と本人同意',
        '民法 第632条・第656条 — 業務委託・請負契約',
        '道路運送法・道路交通法 — 交通・運送コンプライアンス',
        '消費税法 — 適格請求書等保存方式 (インボイス制度 / 10%)',
      ],
      insuranceRequirement:
          '自賠責保険（強制保険）および対人・対物無制限の商業任意保険への加入。',
      fiscalAndTaxComplianceNote:
          '消費税10%（軽減8%）、適格請求書（T番号）発行及び電子帳簿保存法準拠。',
      standardVatOrTaxPct: 10.0,
      complianceTermsVersion: 'OMNI-JP-2026.1',
      localizedLegalDisclaimer:
          '本人確認および各種許認可の審査は利用開始前の初期スクリーニングと継続的なリスク管理を目的としており、将来の安全性を完全に保証するものではありません。虚偽申告や規約違反が判明した場合は直ちに利用停止となります。',
      acceptances: const [
        I18nLegalAcceptanceItem(
          id: 'terms',
          title: '業務委託基本契約およびインボイス制度確認 (民法・消費税法)',
          summary:
              '独立した事業者・個人事業主として関係法令および税務申告義務を遵守することに同意します。',
          legalBasis: '民法第656条・道路運送法',
          regulatoryAuthority: '国土交通省 / 国税庁',
        ),
        I18nLegalAcceptanceItem(
          id: 'privacy',
          title: '個人情報保護法 (APPI) に基づくプライバシーおよび生体認証同意',
          summary:
              '本人確認・位置情報・生体データの取得および利用目的に同意します。',
          legalBasis: '個人情報保護法 (APPI)',
          regulatoryAuthority: '個人情報保護委員会 (PPC)',
        ),
        I18nLegalAcceptanceItem(
          id: 'conduct',
          title: '安全運転・コンプライアンスおよびゼロトレランス方針',
          summary:
              '道路交通法および公正取引ルールを遵守し、不正行為や法令違反を行いません。',
          legalBasis: '道路交通法・消費者契約法',
          regulatoryAuthority: '警察庁 / 消費者庁',
        ),
        I18nLegalAcceptanceItem(
          id: 'safety',
          title: '安全確認プロトコルおよび継続的本人認証',
          summary:
              '提出書類の真正性を保証し、定期的な顔認証再確認に応じます。',
          legalBasis: 'OMNI Japan セキュリティ基準',
          regulatoryAuthority: 'OMNI監査部門',
        ),
      ],
    ),
    I18nCountryRulePack(
      countryCode: 'AE',
      flagEmoji: '🇦🇪',
      countryNamePt: 'Emirados Árabes Unidos',
      countryNameLocal: 'الإمارات العربية المتحدة',
      defaultLocale: 'ar_AE',
      languageCode: 'ar',
      currencyCode: 'AED',
      currencySymbol: 'AED',
      currencyDecimals: 2,
      dialingCodeDdi: '+971',
      textDirection: TextFlowDirection.rtl,
      unitSystem: MeasurementUnitSystem.metric,
      datePattern: 'dd/MM/yyyy',
      timePattern: 'HH:mm',
      decimalSeparator: '.',
      thousandsSeparator: ',',
      defaultTimezoneLabel: 'Asia/Dubai (GST)',
      utcOffsetHours: 4,
      postalCodeLabel: 'الرمز البريدي / Makani',
      postalCodeHint: '00000',
      postalRegex: RegExp(r'^[0-9A-Z\-]{3,10}$'),
      stateProvinceLabel: 'الإمارة (Emirate)',
      districtNeighborhoodLabel: 'المنطقة (District)',
      personalTaxIdLabel: 'Emirates ID (الهوية الإماراتية)',
      personalTaxIdHint: '784-YYYY-NNNNNNN-C',
      businessTaxIdLabel: 'TRN VAT (الرقم الضريبي)',
      businessTaxIdHint: '15 digits TRN',
      driverLicenseLabel: 'UAE Driving Licence + RTA / ITC Commercial Permit',
      vehicleRegistrationLabel: 'Mulkiya (ملكية المركبة) + Commercial Insurance',
      documentValidationRule:
          'Emirates ID (15 digits starting with 784), UAE Commercial Trade Licence & RTA/ITC permit.',
      minimumOperatorAge: 21,
      privacyLawCode: 'UAE PDPL (Law 45/2021)',
      privacyLawFullReference:
          'UAE Federal Decree-Law No. 45 of 2021 on Personal Data Protection',
      dataProtectionAuthority: 'UAE Data Office',
      institutionalNatureLabel: 'Licensed Commercial Partner / Fleet Operator (RTA / DED)',
      professionalRelationshipDescription:
          'Commercial services governed by UAE Civil Transactions Law, Trade Licence / Freelance Permit regulations and Federal Tax Authority (FTA) VAT compliance.',
      applicablePrimaryLaws: const [
        'Federal Decree-Law No. 45/2021 — Personal Data Protection Law (PDPL)',
        'Federal Decree-Law No. 8/2017 — Value Added Tax (5% VAT / FTA)',
        'RTA / ITC Commercial Transport & Delivery Licensing Regulations',
        'Federal Law No. 15/2020 — Consumer Protection Law',
      ],
      insuranceRequirement:
          'Mandatory UAE Commercial Comprehensive / Third-Party Liability Insurance registered on Mulkiya.',
      fiscalAndTaxComplianceNote:
          'UAE Standard 5% VAT registered under FTA Tax Registration Number (TRN) e-Invoicing.',
      standardVatOrTaxPct: 5.0,
      complianceTermsVersion: 'OMNI-AE-2026.1',
      localizedLegalDisclaimer:
          'يقوم التحقق الأولي من المستندات بفحص الهوية الإماراتية والرخصة والسجل قبل التفعيل مع مراقبة مستمرة للمخاطر. لا يضمن هذا الفحص عدم وقوع أي مخالفات مستقبلاً، وتؤدي أي معلومات غير صحيحة إلى الإيقاف الفوري.',
      acceptances: const [
        I18nLegalAcceptanceItem(
          id: 'terms',
          title: 'اتفاقية الشريك التجاري والترخيص (التجارة والضرائب)',
          summary:
              'أقر بالعمل كشريك تجاري مرخص مع الالتزام بلوائح هيئة الطرق والمواصلات (RTA) والهيئة الاتحادية للضرائب (FTA).',
          legalBasis: 'القانون الاتحادي للمعاملات المدنية ولوائح RTA/DED',
          regulatoryAuthority: 'RTA / DED / FTA',
        ),
        I18nLegalAcceptanceItem(
          id: 'privacy',
          title: 'موافقة حماية البيانات الشخصية (المرسوم بقانون 45/2021)',
          summary:
              'أوافق على معالجة الهوية الإماراتية والموقع الجغرافي والبيانات البيومترية وفقاً لقانون حماية البيانات الإماراتي.',
          legalBasis: 'المرسوم بقانون اتحادي رقم 45 لسنة 2021',
          regulatoryAuthority: 'مكتب الإمارات للبيانات (UAE Data Office)',
        ),
        I18nLegalAcceptanceItem(
          id: 'conduct',
          title: 'مدونة السلوك والالتزام المروري وعدم التسامح مطلقاً',
          summary:
              'ألتزم بقوانين السير والمرور وحماية المستهلك ومعايير السلامة المهنية.',
          legalBasis: 'القانون الاتحادي رقم 15 لسنة 2020 وقانون المرور',
          regulatoryAuthority: 'شرطة المرور / وزارة الاقتصاد',
        ),
        I18nLegalAcceptanceItem(
          id: 'safety',
          title: 'إجراءات السلامة والتحقق المستمر ورمز التحقق (OTP)',
          summary:
              'أؤكد صحة كافة الوثائق الرسمية وأوافق على إعادة التحقق البيومتري الدوري.',
          legalBasis: 'معيار السلامة والأمان OMNI الإمارات',
          regulatoryAuthority: 'إدارة الامتثال OMNI',
        ),
      ],
    ),
  ];

  static final Map<String, I18nCountryRulePack> _byCode = {
    for (final c in countries) c.countryCode.toUpperCase(): c,
  };

  static I18nCountryRulePack byCode(String? code) {
    final clean = (code ?? '').trim().toUpperCase();
    return _byCode[clean] ?? _byCode['BR']!;
  }

  static bool isSupported(String? code) {
    final clean = (code ?? '').trim().toUpperCase();
    return _byCode.containsKey(clean);
  }
}

/// Orquestrador Real de APIs de Tradução (Spinozza pré-configurada + gratuitas/pagas)
/// Funciona diretamente do Flutter/Painel Admin sem exigir nenhum arquivo PHP anexado.
class I18nTranslationOrchestrator {
  static final Map<String, String> _memoryCache = {};

  /// Dicionário base determinístico para fallback offline / resposta instantânea
  static const Map<String, Map<String, String>> _glossary = {
    'en': {
      'Bem-vindo ao sistema': 'Welcome to the system',
      'Sistema pronto para operação': 'System ready for operation',
      'Dados pessoais e endereço salvos com sucesso!':
          'Personal data and address saved successfully!',
      'Aceito os termos e a política de privacidade local.':
          'I accept the local terms and privacy policy.',
      'Operação internacional validada com conformidade local.':
          'International operation validated with local compliance.',
    },
    'es': {
      'Bem-vindo ao sistema': 'Bienvenido al sistema',
      'Sistema pronto para operação': 'Sistema listo para operar',
      'Dados pessoais e endereço salvos com sucesso!':
          '¡Datos personales y dirección guardados con éxito!',
      'Aceito os termos e a política de privacidade local.':
          'Acepto los términos y la política de privacidad local.',
      'Operação internacional validada com conformidade local.':
          'Operación internacional validada con cumplimiento local.',
    },
    'fr': {
      'Bem-vindo ao sistema': 'Bienvenue dans le système',
      'Sistema pronto para operação': 'Système prêt à fonctionner',
      'Dados pessoais e endereço salvos com sucesso!':
          'Données personnelles et adresse enregistrées avec succès !',
      'Aceito os termos e a política de privacidade local.':
          'J’accepte les conditions locales et la politique de confidentialité.',
      'Operação internacional validada com conformidade local.':
          'Opération internationale validée avec conformité locale.',
    },
    'de': {
      'Bem-vindo ao sistema': 'Willkommen im System',
      'Sistema pronto para operação': 'System einsatzbereit',
      'Dados pessoais e endereço salvos com sucesso!':
          'Persönliche Daten und Adresse erfolgreich gespeichert!',
      'Aceito os termos e a política de privacidade local.':
          'Ich akzeptiere die lokalen Bedingungen und Datenschutzrichtlinien.',
      'Operação internacional validada com conformidade local.':
          'Internationaler Betrieb mit lokaler Konformität bestätigt.',
    },
    'it': {
      'Bem-vindo ao sistema': 'Benvenuto nel sistema',
      'Sistema pronto para operação': 'Sistema pronto per l’operatività',
      'Dados pessoais e endereço salvos com sucesso!':
          'Dati personali e indirizzo salvati con successo!',
      'Aceito os termos e a política de privacidade local.':
          'Accetto i termini locali e l’informativa sulla privacy.',
      'Operação internacional validada com conformidade local.':
          'Operazione internazionale validata con conformità locale.',
    },
    'ja': {
      'Bem-vindo ao sistema': 'システムへようこそ',
      'Sistema pronto para operação': 'システムは稼働準備完了です',
      'Dados pessoais e endereço salvos com sucesso!':
          '個人情報と住所が正常に保存されました。',
      'Aceito os termos e a política de privacidade local.':
          '現地の利用規約およびプライバシーポリシーに同意します。',
      'Operação internacional validada com conformidade local.':
          '現地の法令遵守に基づき国際運用が検証されました。',
    },
    'ar': {
      'Bem-vindo ao sistema': 'مرحباً بكم في النظام',
      'Sistema pronto para operação': 'النظام جاهز للتشغيل',
      'Dados pessoais e endereço salvos com sucesso!':
          'تم حفظ البيانات الشخصية والعنوان بنجاح!',
      'Aceito os termos e a política de privacidade local.':
          'أوافق على الشروط وسياسة الخصوصية المحلية.',
      'Operação internacional validada com conformidade local.':
          'تم التحقق من التشغيل الدولي وفق الامتثال المحلي.',
    },
    'pt': {
      'Bem-vindo ao sistema': 'Bem-vindo ao sistema',
      'Sistema pronto para operação': 'Sistema pronto para operação',
    },
  };

  static String _normalizeLang(String localeOrLang) {
    final clean = localeOrLang.trim();
    if (clean.isEmpty) return 'en';
    return clean.split(RegExp(r'[_\-]')).first.toLowerCase();
  }

  static Future<I18nTranslationResult> translate({
    required String text,
    required String targetLocale,
    required TranslationProviderConfig config,
    String sourceLocale = 'pt_BR',
    bool forceBypassCache = false,
  }) async {
    final trimmed = text.trim();
    final srcLang = _normalizeLang(sourceLocale);
    final tgtLang = _normalizeLang(targetLocale);

    if (trimmed.isEmpty) {
      return I18nTranslationResult(
        originalText: text,
        translatedText: text,
        sourceLanguage: srcLang,
        targetLanguage: tgtLang,
        providerUsed: config.providerId,
        usedRemoteApi: false,
        diagnosticMessage: 'Texto vazio ignorado.',
      );
    }

    if (srcLang == tgtLang && targetLocale == sourceLocale) {
      return I18nTranslationResult(
        originalText: text,
        translatedText: text,
        sourceLanguage: srcLang,
        targetLanguage: tgtLang,
        providerUsed: config.providerId,
        usedRemoteApi: false,
        diagnosticMessage: 'Idioma de origem e destino idênticos.',
      );
    }

    final cacheKey = '${config.providerId}|$srcLang->$tgtLang|$trimmed';
    if (!forceBypassCache && _memoryCache.containsKey(cacheKey)) {
      return I18nTranslationResult(
        originalText: text,
        translatedText: _memoryCache[cacheKey]!,
        sourceLanguage: srcLang,
        targetLanguage: tgtLang,
        providerUsed: '${config.providerId} (cache)',
        usedRemoteApi: false,
        diagnosticMessage: 'Traduzido via cache em memória.',
      );
    }

    if (!config.enabled) {
      return I18nTranslationResult(
        originalText: text,
        translatedText: text,
        sourceLanguage: srcLang,
        targetLanguage: tgtLang,
        providerUsed: config.providerId,
        usedRemoteApi: false,
        diagnosticMessage: 'Provedor de tradução desativado no painel.',
      );
    }

    final endpoint = config.endpointUrl.trim();
    if (endpoint.isNotEmpty) {
      try {
        final remote = await _callRemoteProvider(
          text: trimmed,
          srcLang: srcLang,
          tgtLang: tgtLang,
          targetLocale: targetLocale,
          config: config,
        );
        if (remote != null && remote.translatedText.trim().isNotEmpty) {
          _memoryCache[cacheKey] = remote.translatedText.trim();
          return remote;
        }
      } catch (e) {
        if (!config.allowOfflineGlossaryFallback) {
          return I18nTranslationResult(
            originalText: text,
            translatedText: text,
            sourceLanguage: srcLang,
            targetLanguage: tgtLang,
            providerUsed: config.providerId,
            usedRemoteApi: true,
            diagnosticMessage: 'Falha HTTP no provedor ${config.providerId}: $e',
          );
        }
      }
    }

    // Fallback gratuito automático via MyMemory caso o endpoint principal esteja offline ou sem chave
    if (config.providerId != 'mymemory' && srcLang != tgtLang) {
      try {
        final mmCfg = TranslationProviderConfig.presetFor(
          TranslationProviderType.myMemory,
        );
        final freeRes = await _callMyMemory(
          text: trimmed,
          srcLang: srcLang,
          tgtLang: tgtLang,
          config: mmCfg,
        );
        if (freeRes != null && freeRes.translatedText.trim().isNotEmpty) {
          _memoryCache[cacheKey] = freeRes.translatedText.trim();
          return I18nTranslationResult(
            originalText: text,
            translatedText: freeRes.translatedText,
            sourceLanguage: srcLang,
            targetLanguage: tgtLang,
            providerUsed: '${config.providerId} -> fallback MyMemory',
            usedRemoteApi: true,
            statusCode: freeRes.statusCode,
            diagnosticMessage:
                'Endpoint ${config.providerId} indisponível ou sem chave ativa; traduzido via fallback gratuito MyMemory.',
          );
        }
      } catch (_) {}
    }

    // Último fallback determinístico offline
    final glossaryHit = _glossary[tgtLang]?[trimmed];
    if (glossaryHit != null) {
      _memoryCache[cacheKey] = glossaryHit;
      return I18nTranslationResult(
        originalText: text,
        translatedText: glossaryHit,
        sourceLanguage: srcLang,
        targetLanguage: tgtLang,
        providerUsed: '${config.providerId} (glossário offline)',
        usedRemoteApi: false,
        diagnosticMessage:
            'Sem conexão HTTP ao provedor; aplicado glossário local determinístico ($tgtLang).',
      );
    }

    return I18nTranslationResult(
      originalText: text,
      translatedText: text,
      sourceLanguage: srcLang,
      targetLanguage: tgtLang,
      providerUsed: config.providerId,
      usedRemoteApi: false,
      diagnosticMessage:
          'Sem resposta remota (${config.providerId}); mantendo texto original.',
    );
  }

  static Map<String, String> _buildHeaders(TranslationProviderConfig config) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final hName = config.authHeaderName.trim();
    final key = config.apiKey.trim();
    if (hName.isNotEmpty && key.isNotEmpty) {
      final prefix = config.authPrefix.trim();
      headers[hName] = prefix.isNotEmpty ? '$prefix $key' : key;
    }
    return headers;
  }

  static Map<String, dynamic> _parseExtraParams(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return const {};
  }

  static String? _extractTranslatedString(dynamic decoded) {
    if (decoded is Map) {
      for (final k in const [
        'translatedText',
        'translated_text',
        'translation',
        'result',
        'text',
        'output',
      ]) {
        final v = decoded[k];
        if (v is String && v.trim().isNotEmpty) return v.trim();
      }
      final data = decoded['data'];
      if (data is Map) {
        final nested = _extractTranslatedString(data);
        if (nested != null) return nested;
        final tList = data['translations'];
        if (tList is List && tList.isNotEmpty) {
          final first = tList.first;
          if (first is Map && first['translatedText'] is String) {
            return first['translatedText'].toString().trim();
          }
        }
      }
      final translations = decoded['translations'];
      if (translations is List && translations.isNotEmpty) {
        final first = translations.first;
        if (first is Map) {
          final v = first['text'] ?? first['translatedText'];
          if (v is String && v.trim().isNotEmpty) return v.trim();
        }
      }
      final choices = decoded['choices'];
      if (choices is List && choices.isNotEmpty) {
        final first = choices.first;
        if (first is Map && first['message'] is Map) {
          final content = (first['message'] as Map)['content'];
          if (content is String && content.trim().isNotEmpty) {
            return content.trim();
          }
        }
      }
    }
    return null;
  }

  static Future<I18nTranslationResult?> _callRemoteProvider({
    required String text,
    required String srcLang,
    required String tgtLang,
    required String targetLocale,
    required TranslationProviderConfig config,
  }) async {
    final type = config.type;
    if (type == TranslationProviderType.myMemory) {
      return _callMyMemory(
        text: text,
        srcLang: srcLang,
        tgtLang: tgtLang,
        config: config,
      );
    }

    final uri = Uri.parse(config.endpointUrl.trim());
    final headers = _buildHeaders(config);
    final extra = _parseExtraParams(config.extraParamsJson);

    Map<String, dynamic> payload;
    if (type == TranslationProviderType.spinozza) {
      payload = {
        ...extra,
        'text': text,
        'q': text,
        'source_language': srcLang,
        'target_language': tgtLang,
        'target_locale': targetLocale,
        'model': config.modelOrProfile,
        'domain': config.domainContext,
        if (config.apiKey.trim().isNotEmpty) 'api_key': config.apiKey.trim(),
      };
    } else if (type == TranslationProviderType.deepL) {
      payload = {
        ...extra,
        'text': [text],
        'source_lang': srcLang.toUpperCase(),
        'target_lang': tgtLang.toUpperCase(),
      };
    } else if (type == TranslationProviderType.googleTranslate) {
      payload = {
        ...extra,
        'q': text,
        'source': srcLang,
        'target': tgtLang,
      };
    } else if (type == TranslationProviderType.openAiCompatible) {
      payload = {
        ...extra,
        'model': config.modelOrProfile.isEmpty ? 'gpt-4o-mini' : config.modelOrProfile,
        'messages': [
          {
            'role': 'system',
            'content':
                'Translate accurately from $srcLang to $targetLocale ($tgtLang) keeping legal and technical precision. Return only the translated text.',
          },
          {'role': 'user', 'content': text},
        ],
      };
    } else {
      // LibreTranslate & Custom HTTP JSON
      payload = {
        ...extra,
        'q': text,
        'text': text,
        'source': srcLang,
        'target': tgtLang,
        if (config.apiKey.trim().isNotEmpty) 'api_key': config.apiKey.trim(),
      };
    }

    final resp = await http
        .post(uri, headers: headers, body: jsonEncode(payload))
        .timeout(const Duration(seconds: 7));

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      final decoded = jsonDecode(resp.body);
      final extracted = _extractTranslatedString(decoded);
      if (extracted != null && extracted.isNotEmpty) {
        return I18nTranslationResult(
          originalText: text,
          translatedText: extracted,
          sourceLanguage: srcLang,
          targetLanguage: tgtLang,
          providerUsed: config.providerId,
          usedRemoteApi: true,
          statusCode: resp.statusCode,
          diagnosticMessage:
              'Traduzido com sucesso via ${config.providerId} (HTTP ${resp.statusCode}).',
        );
      }
    }
    return null;
  }

  static Future<I18nTranslationResult?> _callMyMemory({
    required String text,
    required String srcLang,
    required String tgtLang,
    required TranslationProviderConfig config,
  }) async {
    final base = config.endpointUrl.trim().isEmpty
        ? 'https://api.mymemory.translated.net/get'
        : config.endpointUrl.trim();
    final uri = Uri.parse(base).replace(queryParameters: {
      'q': text,
      'langpair': '$srcLang|$tgtLang',
    });
    final resp = await http
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 6));
    if (resp.statusCode == 200) {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map) {
        final responseData = decoded['responseData'];
        if (responseData is Map &&
            responseData['translatedText'] is String &&
            responseData['translatedText'].toString().trim().isNotEmpty) {
          return I18nTranslationResult(
            originalText: text,
            translatedText: responseData['translatedText'].toString().trim(),
            sourceLanguage: srcLang,
            targetLanguage: tgtLang,
            providerUsed: config.providerId,
            usedRemoteApi: true,
            statusCode: resp.statusCode,
            diagnosticMessage: 'Traduzido via MyMemory REST (HTTP 200).',
          );
        }
      }
    }
    return null;
  }
}

/// Resultado isolado da simulação no Painel Administrativo ("Testar internacionalização").
class AdminI18nTestSnapshot {
  final String countryCode;
  final DriverAddress simulatedAddress;
  final I18nCountryRulePack rulePack;
  final String formattedSampleAmount;
  final String converted100BrlFormatted;
  final String formattedSampleDate;
  final String formattedSampleDistance;
  final I18nTranslationResult? sampleTranslation;
  final DateTime testedAt;

  const AdminI18nTestSnapshot({
    required this.countryCode,
    required this.simulatedAddress,
    required this.rulePack,
    required this.formattedSampleAmount,
    required this.converted100BrlFormatted,
    required this.formattedSampleDate,
    required this.formattedSampleDistance,
    required this.sampleTranslation,
    required this.testedAt,
  });
}

/// Controlador Central de Internacionalização (Híbrido + Regra Estrita do Brasil).
/// Compõe `I18nGlobalLocalizationService` existente sem duplicar FX ou unidades.
class I18nController extends ChangeNotifier {
  static const String _translationPrefKey = 'omni_i18n_translation_cfg_v1';
  static const String _formCountryPrefKey = 'omni_i18n_form_country_v1';
  static const String _formExplicitPrefKey = 'omni_i18n_form_explicit_v1';

  final I18nGlobalLocalizationService globalLocalizationService;

  I18nController({required this.globalLocalizationService});

  TranslationProviderConfig _translationConfig =
      TranslationProviderConfig.spinozzaDefault();
  String? _detectedGeoCountryCode;
  String? _detectedGeoCountryName;
  String _formSavedCountryCode = 'BR';
  bool _hasExplicitFormSelection = false;
  DriverAddress? _lastSavedAddress;
  AdminI18nTestSnapshot? _adminTestSnapshot;
  bool _initialized = false;

  TranslationProviderConfig get translationConfig => _translationConfig;
  String? get detectedGeoCountryCode => _detectedGeoCountryCode;
  String? get detectedGeoCountryName => _detectedGeoCountryName;
  String get formSavedCountryCode => _formSavedCountryCode;
  bool get hasExplicitFormSelection => _hasExplicitFormSelection;
  DriverAddress? get lastSavedAddress => _lastSavedAddress;
  AdminI18nTestSnapshot? get adminTestSnapshot => _adminTestSnapshot;
  bool get isInitialized => _initialized;

  /// Código de país efetivo em produção (considerando prioridade do formulário explícito + GPS).
  String get effectiveProductionCountryCode {
    if (_hasExplicitFormSelection) {
      return _formSavedCountryCode.toUpperCase();
    }
    final geo = (_detectedGeoCountryCode ?? '').trim().toUpperCase();
    if (geo.isNotEmpty) {
      return geo;
    }
    return _formSavedCountryCode.toUpperCase();
  }

  /// REGRA ESTRITA DO BRASIL:
  /// Se o país efetivo for Brasil ('BR'), nenhuma lógica de i18n deve ser
  /// processada ou aplicada em produção — preservando 100% do estado brasileiro original.
  bool get isBrazilOriginExempt => effectiveProductionCountryCode == 'BR';

  /// True somente quando fora do Brasil (geolocalização ou formulário salvo != 'BR').
  bool get isProductionI18nActive => !isBrazilOriginExempt;

  I18nActivationSource get activationSource {
    if (isBrazilOriginExempt) return I18nActivationSource.brazilOriginExempt;
    if (_hasExplicitFormSelection) {
      return I18nActivationSource.formAddressSelection;
    }
    return I18nActivationSource.geolocationAuto;
  }

  I18nCountryRulePack get activeRulePack =>
      I18nCountryCatalog.byCode(effectiveProductionCountryCode);

  Locale? get materialAppLocale =>
      isBrazilOriginExempt ? null : activeRulePack.flutterLocale;

  TextDirection get materialTextDirection => isBrazilOriginExempt
      ? TextDirection.ltr
      : (activeRulePack.textDirection == TextFlowDirection.rtl
          ? TextDirection.rtl
          : TextDirection.ltr);

  Future<void> initialize(MatrizPlugavelConfig matrizConfig) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawTrans = prefs.getString(_translationPrefKey);
      if (rawTrans != null && rawTrans.trim().isNotEmpty) {
        final decoded = jsonDecode(rawTrans);
        if (decoded is Map) {
          _translationConfig = TranslationProviderConfig.fromJson(
            Map<String, dynamic>.from(decoded),
          );
        }
      } else {
        // Caso exista URL/chave no catálogo sem sobrescrever o preset Spinozza
        final catProvider =
            matrizConfig.credential('ops_translation_i18n', 'provider');
        final catUrl =
            matrizConfig.credential('ops_translation_i18n', 'api_url');
        final catKey =
            matrizConfig.credential('ops_translation_i18n', 'api_key');
        final base = TranslationProviderConfig.spinozzaDefault();
        _translationConfig = base.copyWith(
          providerId: (catProvider.isNotEmpty &&
                  catProvider != 'libretranslate_or_google')
              ? catProvider
              : 'spinozza',
          endpointUrl: catUrl.isNotEmpty ? catUrl : base.endpointUrl,
          apiKey: catKey.isNotEmpty ? catKey : base.apiKey,
        );
      }

      final savedCountry = prefs.getString(_formCountryPrefKey);
      if (savedCountry != null && savedCountry.trim().isNotEmpty) {
        _formSavedCountryCode = savedCountry.trim().toUpperCase();
      }
      _hasExplicitFormSelection = prefs.getBool(_formExplicitPrefKey) ?? false;
    } catch (_) {}

    _syncGlobalServiceWithEffectiveCountry();
    _initialized = true;
    notifyListeners();
  }

  void _syncGlobalServiceWithEffectiveCountry() {
    final targetCode =
        isBrazilOriginExempt ? 'BR' : activeRulePack.countryCode;
    if (globalLocalizationService.activeCountryPolicy.countryCode !=
        targetCode) {
      globalLocalizationService.setCountryProfile(targetCode);
    }
    if (!isBrazilOriginExempt &&
        globalLocalizationService.activeUnitSystem != activeRulePack.unitSystem) {
      globalLocalizationService.setUnitSystem(activeRulePack.unitSystem);
    } else if (isBrazilOriginExempt &&
        globalLocalizationService.activeUnitSystem !=
            MeasurementUnitSystem.metric) {
      globalLocalizationService.setUnitSystem(MeasurementUnitSystem.metric);
    }
  }

  /// Atualiza detecção automática pela geolocalização gratuita (sem duplicar GPS).
  void syncFromGeolocation({
    required String? countryCode,
    String? countryName,
  }) {
    final clean = (countryCode ?? '').trim().toUpperCase();
    if (clean.length != 2) return;
    if (_detectedGeoCountryCode == clean &&
        _detectedGeoCountryName == countryName) {
      return;
    }
    _detectedGeoCountryCode = clean;
    _detectedGeoCountryName = countryName;
    _syncGlobalServiceWithEffectiveCountry();
    notifyListeners();
  }

  /// Aplica endereço e país selecionados e salvos pelo usuário no formulário.
  Future<void> applySavedFormAddress({
    required String countryCode,
    required DriverAddress address,
    bool explicitUserSelection = true,
  }) async {
    final clean = countryCode.trim().isEmpty
        ? 'BR'
        : countryCode.trim().toUpperCase();
    _formSavedCountryCode = clean;
    _lastSavedAddress = address.copyWith(countryCode: clean);
    if (explicitUserSelection) {
      _hasExplicitFormSelection = true;
    }
    _syncGlobalServiceWithEffectiveCountry();
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_formCountryPrefKey, clean);
      await prefs.setBool(_formExplicitPrefKey, _hasExplicitFormSelection);
    } catch (_) {}
  }

  /// Restaura detecção automática por GPS (limpa override manual do formulário).
  Future<void> resetToAutomaticGeolocation() async {
    _hasExplicitFormSelection = false;
    _formSavedCountryCode = 'BR';
    _syncGlobalServiceWithEffectiveCountry();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_formExplicitPrefKey, false);
      await prefs.setString(_formCountryPrefKey, 'BR');
    } catch (_) {}
  }

  /// Salva a configuração do provedor de tradução em segundo plano (Spinozza etc.).
  Future<void> saveTranslationConfig(TranslationProviderConfig config) async {
    _translationConfig = config;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_translationPrefKey, jsonEncode(config.toJson()));
    } catch (_) {}
  }

  /// Formata moeda respeitando a Regra Estrita do Brasil.
  String formatCurrencyForActiveCountry(
    double brlAmount, {
    bool convertFromBrl = true,
  }) {
    if (isBrazilOriginExempt) {
      return formatBrazilianReal(brlAmount);
    }
    return formatCurrencyForPack(
      brlAmount,
      pack: activeRulePack,
      convertFromBrl: convertFromBrl,
    );
  }

  String formatBrazilianReal(double amount) {
    final abs = amount.abs();
    final formatted = abs.toStringAsFixed(2).replaceAll('.', ',');
    return amount < 0 ? '-R\$ $formatted' : 'R\$ $formatted';
  }

  String formatCurrencyForPack(
    double baseAmount, {
    required I18nCountryRulePack pack,
    bool convertFromBrl = true,
  }) {
    if (pack.isBrazil) {
      return formatBrazilianReal(baseAmount);
    }
    final converted = convertFromBrl
        ? globalLocalizationService.convertCurrency(
            baseAmount,
            from: 'BRL',
            to: pack.currencyCode,
          )
        : baseAmount;
    try {
      return NumberFormat.currency(
        locale: pack.defaultLocale,
        symbol: pack.currencySymbol,
        decimalDigits: pack.currencyDecimals,
      ).format(converted);
    } catch (_) {
      return '${pack.currencySymbol} ${converted.toStringAsFixed(pack.currencyDecimals)}';
    }
  }

  String formatDateForPack(DateTime date, I18nCountryRulePack pack) {
    try {
      return DateFormat('${pack.datePattern} ${pack.timePattern}').format(date);
    } catch (_) {
      return DateFormat('yyyy-MM-dd HH:mm').format(date);
    }
  }

  String formatDistanceForPack(double km, I18nCountryRulePack pack) {
    if (pack.unitSystem == MeasurementUnitSystem.imperial) {
      final miles = globalLocalizationService.convertDistance(
        km,
        targetSystem: MeasurementUnitSystem.imperial,
      );
      return '${miles.toStringAsFixed(1)} mi';
    }
    return '${km.toStringAsFixed(1)} km';
  }

  /// Traduz texto em produção SOMENTE se estiver fora do Brasil (Regra Estrita do Brasil).
  Future<String> translateProductionText(
    String ptBrText, {
    bool forceTranslate = false,
  }) async {
    if (!forceTranslate && isBrazilOriginExempt) {
      return ptBrText;
    }
    final res = await I18nTranslationOrchestrator.translate(
      text: ptBrText,
      targetLocale: activeRulePack.defaultLocale,
      config: _translationConfig,
    );
    return res.translatedText;
  }

  /// Executa simulação ISOLADA dentro do Painel Administrativo após preenchimento
  /// de endereço, seleção no combobox de país e clique em "Testar internacionalização".
  /// Não altera o estado de produção nem viola a Regra Estrita do Brasil.
  Future<AdminI18nTestSnapshot> runAdminTestSimulation({
    required String countryCode,
    required DriverAddress simulatedAddress,
    String sampleText = 'Sistema pronto para operação',
  }) async {
    final pack = I18nCountryCatalog.byCode(countryCode);
    I18nTranslationResult? trans;
    if (pack.isBrazil) {
      trans = I18nTranslationResult(
        originalText: sampleText,
        translatedText: sampleText,
        sourceLanguage: 'pt',
        targetLanguage: 'pt',
        providerUsed: _translationConfig.providerId,
        usedRemoteApi: false,
        diagnosticMessage:
            'Brasil (BR): origem da matriz — nenhuma tradução/conversão aplicada.',
      );
    } else {
      trans = await I18nTranslationOrchestrator.translate(
        text: sampleText,
        targetLocale: pack.defaultLocale,
        config: _translationConfig,
        forceBypassCache: true,
      );
    }

    final snapshot = AdminI18nTestSnapshot(
      countryCode: pack.countryCode,
      simulatedAddress: simulatedAddress.copyWith(countryCode: pack.countryCode),
      rulePack: pack,
      formattedSampleAmount: formatCurrencyForPack(
        100.0,
        pack: pack,
        convertFromBrl: false,
      ),
      converted100BrlFormatted: formatCurrencyForPack(
        100.0,
        pack: pack,
        convertFromBrl: true,
      ),
      formattedSampleDate: formatDateForPack(DateTime.now(), pack),
      formattedSampleDistance: formatDistanceForPack(10.0, pack),
      sampleTranslation: trans,
      testedAt: DateTime.now(),
    );

    _adminTestSnapshot = snapshot;
    notifyListeners();
    return snapshot;
  }

  void clearAdminTestSimulation() {
    _adminTestSnapshot = null;
    notifyListeners();
  }
}

/// Combobox profissional de seleção de país com bandeira em emoji e padrão visual OmniTheme.
class I18nCountryFlagDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final String label;
  final bool enabled;

  const I18nCountryFlagDropdown({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'País de Atuação / Endereço',
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cleanCode = I18nCountryCatalog.isSupported(value)
        ? value.trim().toUpperCase()
        : 'BR';

    return DropdownButtonFormField<String>(
      value: cleanCode,
      isExpanded: true,
      dropdownColor: isDark ? OmniTheme.slate900 : Colors.white,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.public_rounded, size: 18),
      ),
      items: I18nCountryCatalog.countries.map((c) {
        return DropdownMenuItem<String>(
          value: c.countryCode,
          child: Text(
            '${c.flagEmoji}  ${c.countryNamePt} (${c.currencyCode} • ${c.privacyLawCode})',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : OmniTheme.slate900,
            ),
          ),
        );
      }).toList(),
      onChanged: enabled
          ? (v) {
              if (v != null && v.trim().isNotEmpty) {
                onChanged(v.trim().toUpperCase());
              }
            }
          : null,
    );
  }
}

/// Banner compacto exibido SOMENTE quando o usuário/entidade estiver operando
/// fora do Brasil (Regra Estrita do Brasil garantida).
class I18nComplianceAdaptationBanner extends StatelessWidget {
  const I18nComplianceAdaptationBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final i18n = context.watch<I18nController>();
    if (i18n.isBrazilOriginExempt) {
      return const SizedBox.shrink();
    }

    final pack = i18n.activeRulePack;
    final sourceLabel =
        i18n.activationSource == I18nActivationSource.geolocationAuto
            ? 'Geolocalização Automática'
            : 'Endereço do Formulário';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(11),
      decoration: OmniTheme.neonCardDecoration(
        borderColor: OmniTheme.alpha(OmniTheme.neonCyan, 0.55),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(pack.flagEmoji, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${pack.countryNamePt} (${pack.countryNameLocal}) • ${pack.privacyLawCode}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
              OmniPillBadge(
                text: '${pack.currencyCode} • $sourceLabel',
                color: OmniTheme.neonCyan,
                fontSize: 9.5,
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Natureza: ${pack.institutionalNatureLabel}',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: OmniTheme.neonEmerald,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Leis & Conformidade: ${pack.privacyLawFullReference} • Docs: ${pack.personalTaxIdLabel}/${pack.businessTaxIdLabel}',
            style: const TextStyle(
              fontSize: 10.5,
              color: OmniTheme.slate300,
            ),
          ),
        ],
      ),
    );
  }
}

/// Painel Administrativo Completo de Internacionalização (i18n):
/// 1) Status ao Vivo & Regra Estrita do Brasil;
/// 2) Configuração de APIs de Tradução em segundo plano (Spinozza pré-definida
///    e funcional diretamente pelo painel sem exigir PHP anexado);
/// 3) Área isolada de Teste ("Testar internacionalização") com endereço completo +
///    combobox de país com bandeiras — comportamentos de teste só rodam aqui
///    após preenchimento e clique no botão.
class AdminI18nSpinozzaAndTestPanel extends StatefulWidget {
  const AdminI18nSpinozzaAndTestPanel({super.key});

  @override
  State<AdminI18nSpinozzaAndTestPanel> createState() =>
      _AdminI18nSpinozzaAndTestPanelState();
}

class _AdminI18nSpinozzaAndTestPanelState
    extends State<AdminI18nSpinozzaAndTestPanel> {
  late String _providerId;
  late TextEditingController _endpointCtrl;
  late TextEditingController _apiKeyCtrl;
  late TextEditingController _authHeaderCtrl;
  late TextEditingController _authPrefixCtrl;
  late TextEditingController _modelCtrl;
  late TextEditingController _domainCtrl;
  late TextEditingController _extraParamsCtrl;
  bool _providerEnabled = true;
  bool _autoTranslate = true;
  bool _allowOfflineFallback = true;
  bool _obscureKey = true;

  // Campos isolados do simulador de teste ("Testar internacionalização")
  String _testCountryCode = 'US';
  final _testPostalCtrl = TextEditingController(text: '10001');
  final _testStreetCtrl = TextEditingController(text: '350 Fifth Avenue');
  final _testNumberCtrl = TextEditingController(text: '350');
  final _testDistrictCtrl = TextEditingController(text: 'Midtown Manhattan');
  final _testCityCtrl = TextEditingController(text: 'New York');
  final _testStateCtrl = TextEditingController(text: 'NY');
  final _testSampleTextCtrl =
      TextEditingController(text: 'Sistema pronto para operação');

  bool _busyConfig = false;
  bool _busyTest = false;
  String? _statusMsg;
  bool _statusIsError = false;
  bool _syncedInitial = false;

  @override
  void initState() {
    super.initState();
    final def = TranslationProviderConfig.spinozzaDefault();
    _providerId = def.providerId;
    _endpointCtrl = TextEditingController(text: def.endpointUrl);
    _apiKeyCtrl = TextEditingController(text: def.apiKey);
    _authHeaderCtrl = TextEditingController(text: def.authHeaderName);
    _authPrefixCtrl = TextEditingController(text: def.authPrefix);
    _modelCtrl = TextEditingController(text: def.modelOrProfile);
    _domainCtrl = TextEditingController(text: def.domainContext);
    _extraParamsCtrl = TextEditingController(text: def.extraParamsJson);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_syncedInitial) {
      _syncedInitial = true;
      final cfg = context.read<I18nController>().translationConfig;
      _applyConfigToControllers(cfg);
    }
  }

  void _applyConfigToControllers(TranslationProviderConfig cfg) {
    _providerId = cfg.providerId;
    _endpointCtrl.text = cfg.endpointUrl;
    _apiKeyCtrl.text = cfg.apiKey;
    _authHeaderCtrl.text = cfg.authHeaderName;
    _authPrefixCtrl.text = cfg.authPrefix;
    _modelCtrl.text = cfg.modelOrProfile;
    _domainCtrl.text = cfg.domainContext;
    _extraParamsCtrl.text = cfg.extraParamsJson;
    _providerEnabled = cfg.enabled;
    _autoTranslate = cfg.autoTranslateDynamicTexts;
    _allowOfflineFallback = cfg.allowOfflineGlossaryFallback;
  }

  void _prefillSampleAddressForCountry(String cc) {
    switch (cc.toUpperCase()) {
      case 'PT':
        _testPostalCtrl.text = '1100-148';
        _testStreetCtrl.text = 'Avenida da Liberdade';
        _testNumberCtrl.text = '180';
        _testDistrictCtrl.text = 'Santo António';
        _testCityCtrl.text = 'Lisboa';
        _testStateCtrl.text = 'Lisboa';
        break;
      case 'ES':
        _testPostalCtrl.text = '28013';
        _testStreetCtrl.text = 'Gran Vía';
        _testNumberCtrl.text = '42';
        _testDistrictCtrl.text = 'Centro';
        _testCityCtrl.text = 'Madrid';
        _testStateCtrl.text = 'MD';
        break;
      case 'GB':
        _testPostalCtrl.text = 'SW1A 2AA';
        _testStreetCtrl.text = 'Whitehall';
        _testNumberCtrl.text = '10';
        _testDistrictCtrl.text = 'Westminster';
        _testCityCtrl.text = 'London';
        _testStateCtrl.text = 'Greater London';
        break;
      case 'DE':
        _testPostalCtrl.text = '10117';
        _testStreetCtrl.text = 'Unter den Linden';
        _testNumberCtrl.text = '77';
        _testDistrictCtrl.text = 'Mitte';
        _testCityCtrl.text = 'Berlin';
        _testStateCtrl.text = 'BE';
        break;
      case 'FR':
        _testPostalCtrl.text = '75008';
        _testStreetCtrl.text = 'Avenue des Champs-Élysées';
        _testNumberCtrl.text = '101';
        _testDistrictCtrl.text = '8e Arrondissement';
        _testCityCtrl.text = 'Paris';
        _testStateCtrl.text = 'IDF';
        break;
      case 'JP':
        _testPostalCtrl.text = '100-0005';
        _testStreetCtrl.text = 'Marunouchi';
        _testNumberCtrl.text = '1-1';
        _testDistrictCtrl.text = 'Chiyoda-ku';
        _testCityCtrl.text = 'Tokyo';
        _testStateCtrl.text = 'Tokyo';
        break;
      case 'AE':
        _testPostalCtrl.text = '00000';
        _testStreetCtrl.text = 'Sheikh Zayed Road';
        _testNumberCtrl.text = '45';
        _testDistrictCtrl.text = 'Downtown Dubai';
        _testCityCtrl.text = 'Dubai';
        _testStateCtrl.text = 'DU';
        break;
      case 'BR':
        _testPostalCtrl.text = '01310-100';
        _testStreetCtrl.text = 'Avenida Paulista';
        _testNumberCtrl.text = '1000';
        _testDistrictCtrl.text = 'Bela Vista';
        _testCityCtrl.text = 'São Paulo';
        _testStateCtrl.text = 'SP';
        break;
      default:
        _testPostalCtrl.text = '10001';
        _testStreetCtrl.text = '350 Fifth Avenue';
        _testNumberCtrl.text = '350';
        _testDistrictCtrl.text = 'Midtown';
        _testCityCtrl.text = 'New York';
        _testStateCtrl.text = 'NY';
        break;
    }
  }

  TranslationProviderConfig _collectProviderConfig() {
    return TranslationProviderConfig(
      providerId: _providerId,
      endpointUrl: _endpointCtrl.text.trim(),
      apiKey: _apiKeyCtrl.text.trim(),
      authHeaderName: _authHeaderCtrl.text.trim(),
      authPrefix: _authPrefixCtrl.text.trim(),
      modelOrProfile: _modelCtrl.text.trim(),
      domainContext: _domainCtrl.text.trim(),
      extraParamsJson: _extraParamsCtrl.text.trim().isEmpty
          ? '{}'
          : _extraParamsCtrl.text.trim(),
      enabled: _providerEnabled,
      autoTranslateDynamicTexts: _autoTranslate,
      allowOfflineGlossaryFallback: _allowOfflineFallback,
    );
  }

  Future<void> _saveTranslationConfig(I18nController i18n) async {
    setState(() {
      _busyConfig = true;
      _statusMsg = null;
    });
    try {
      final cfg = _collectProviderConfig();
      await i18n.saveTranslationConfig(cfg);
      await OmniSoundService.playSuccess();
      if (!mounted) return;
      setState(() {
        _statusMsg =
            'API de Tradução (${cfg.type.displayName}) salva e ativa no painel sem necessidade de arquivo PHP!';
        _statusIsError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMsg = 'Erro ao salvar provedor de tradução: $e';
        _statusIsError = true;
      });
    } finally {
      if (mounted) setState(() => _busyConfig = false);
    }
  }

  Future<void> _runIsolatedI18nTest(I18nController i18n) async {
    if (_testStreetCtrl.text.trim().isEmpty || _testCityCtrl.text.trim().isEmpty) {
      OmniSoundService.playAlert();
      setState(() {
        _statusMsg =
            'Preencha pelo menos Logradouro/Rua e Cidade do endereço de teste antes de clicar em Testar internacionalização.';
        _statusIsError = true;
      });
      return;
    }

    setState(() {
      _busyTest = true;
      _statusMsg = null;
    });
    try {
      // Salva eventual alteração feita na Spinozza/API antes de testar
      final cfg = _collectProviderConfig();
      await i18n.saveTranslationConfig(cfg);

      final simAddress = DriverAddress(
        cep: _testPostalCtrl.text.trim(),
        street: _testStreetCtrl.text.trim(),
        number: _testNumberCtrl.text.trim().isEmpty
            ? 'S/N'
            : _testNumberCtrl.text.trim(),
        neighborhood: _testDistrictCtrl.text.trim(),
        city: _testCityCtrl.text.trim(),
        state: _testStateCtrl.text.trim(),
        countryCode: _testCountryCode,
      );

      final snap = await i18n.runAdminTestSimulation(
        countryCode: _testCountryCode,
        simulatedAddress: simAddress,
        sampleText: _testSampleTextCtrl.text.trim().isEmpty
            ? 'Sistema pronto para operação'
            : _testSampleTextCtrl.text.trim(),
      );
      await OmniSoundService.playSuccess();
      if (!mounted) return;
      setState(() {
        _statusMsg =
            'Simulação isolada concluída para ${snap.rulePack.displayWithFlag}! O estado real do aplicativo permanece intacto.';
        _statusIsError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMsg = 'Erro ao executar teste isolado de i18n: $e';
        _statusIsError = true;
      });
    } finally {
      if (mounted) setState(() => _busyTest = false);
    }
  }

  @override
  void dispose() {
    _endpointCtrl.dispose();
    _apiKeyCtrl.dispose();
    _authHeaderCtrl.dispose();
    _authPrefixCtrl.dispose();
    _modelCtrl.dispose();
    _domainCtrl.dispose();
    _extraParamsCtrl.dispose();
    _testPostalCtrl.dispose();
    _testStreetCtrl.dispose();
    _testNumberCtrl.dispose();
    _testDistrictCtrl.dispose();
    _testCityCtrl.dispose();
    _testStateCtrl.dispose();
    _testSampleTextCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i18n = context.watch<I18nController>();
    final livePack = i18n.activeRulePack;
    final snap = i18n.adminTestSnapshot;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // 1. Cartão de Status em Produção & Regra Estrita do Brasil
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(
            borderColor: i18n.isBrazilOriginExempt
                ? OmniTheme.neonEmerald
                : OmniTheme.neonCyan,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(livePack.flagEmoji, style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          i18n.isBrazilOriginExempt
                              ? 'Regra do Brasil Ativa • Origem 100% Preservada'
                              : 'i18n Ativo em Produção • ${livePack.countryNamePt}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            color: i18n.isBrazilOriginExempt
                                ? OmniTheme.neonEmerald
                                : OmniTheme.neonCyan,
                          ),
                        ),
                        Text(
                          i18n.isBrazilOriginExempt
                              ? 'Confirmado BR: nenhuma conversão de idioma, moeda ou leis está sendo processada fora deste simulador.'
                              : 'Origem: ${i18n.activationSource.name} • Moeda ${livePack.currencyCode} • ${livePack.privacyLawCode}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: OmniTheme.slate300,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  OmniPillBadge(
                    text: 'GPS: ${i18n.detectedGeoCountryCode ?? 'BR/Aguardando'}',
                    color: OmniTheme.sky400,
                  ),
                  OmniPillBadge(
                    text:
                        'Form: ${i18n.hasExplicitFormSelection ? i18n.formSavedCountryCode : 'Auto'}',
                    color: OmniTheme.neonCyan,
                  ),
                  OmniPillBadge(
                    text: 'API: ${i18n.translationConfig.providerId.toUpperCase()}',
                    color: OmniTheme.neonEmerald,
                  ),
                ],
              ),
              if (i18n.hasExplicitFormSelection) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => i18n.resetToAutomaticGeolocation(),
                  icon: const Icon(Icons.gps_fixed_rounded, size: 15),
                  label: const Text('Voltar ao Modo Automático por Geolocalização'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_statusMsg != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: OmniTheme.alpha(
                _statusIsError ? OmniTheme.rose500 : OmniTheme.neonEmerald,
                0.14,
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _statusIsError ? OmniTheme.rose500 : OmniTheme.neonEmerald,
              ),
            ),
            child: Text(
              _statusMsg!,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _statusIsError ? OmniTheme.rose400 : OmniTheme.neonEmerald,
              ),
            ),
          ),
        ],

        // 2. Configuração de APIs de Tradução (Spinozza pré-definida e ativa sem PHP)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(
            borderColor: OmniTheme.alpha(OmniTheme.neonCyan, 0.45),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.translate_rounded,
                      color: OmniTheme.neonCyan, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Motor de Tradução em Segundo Plano (Spinozza & APIs)',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Spinozza já vem pré-definida e operacional diretamente pelo painel em Dart (sem exigir arquivo PHP anexado). Você também pode alternar entre APIs gratuitas ou pagas em segundo plano.',
                style: TextStyle(fontSize: 11, color: OmniTheme.slate400),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _providerId,
                isExpanded: true,
                dropdownColor: OmniTheme.slate900,
                decoration: const InputDecoration(
                  labelText: 'Provedor de Tradução Selecionado',
                ),
                items: TranslationProviderType.values.map((t) {
                  return DropdownMenuItem<String>(
                    value: t.id,
                    child: Text(
                      '${t.displayName} ${t.hasFreeTier ? '• Gratuito/Híbrido' : '• Pago'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val == null) return;
                  final preset = TranslationProviderConfig.presetFor(
                    TranslationProviderType.fromId(val),
                  );
                  setState(() {
                    _applyConfigToControllers(
                      preset.copyWith(apiKey: _apiKeyCtrl.text.trim()),
                    );
                  });
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _endpointCtrl,
                style: OmniTheme.monoStyle(fontSize: 11.5, color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Endpoint URL da API (Spinozza / Outro)',
                  hintText: 'https://api.spinozza.ai/v1/translate',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _apiKeyCtrl,
                obscureText: _obscureKey,
                style: OmniTheme.monoStyle(fontSize: 11.5, color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'API Key / Token de Autenticação',
                  hintText: 'Cole sua chave Spinozza ou provedor escolhido',
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscureKey = !_obscureKey),
                    icon: Icon(
                      _obscureKey ? Icons.visibility : Icons.visibility_off,
                      size: 18,
                      color: OmniTheme.slate400,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _authHeaderCtrl,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Header Auth',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _authPrefixCtrl,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Prefixo (ex: Bearer)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _modelCtrl,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Modelo / Motor',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _domainCtrl,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                      decoration: const InputDecoration(
                        labelText: 'Contexto / Domínio',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _extraParamsCtrl,
                style: OmniTheme.monoStyle(fontSize: 11, color: OmniTheme.slate200),
                decoration: const InputDecoration(
                  labelText: 'Parâmetros Extras (JSON)',
                ),
              ),
              const SizedBox(height: 6),
              SwitchListTile.adaptive(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _providerEnabled,
                onChanged: (v) => setState(() => _providerEnabled = v),
                title: const Text(
                  'Ativar API de Tradução em Segundo Plano',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              SwitchListTile.adaptive(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: _allowOfflineFallback,
                onChanged: (v) => setState(() => _allowOfflineFallback = v),
                title: const Text(
                  'Fallback Automático Gratuito (MyMemory + Glossário Offline)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed:
                      _busyConfig ? null : () => _saveTranslationConfig(i18n),
                  icon: const Icon(Icons.save_rounded, size: 17),
                  label: Text(
                    _busyConfig
                        ? 'Salvando Configuração...'
                        : 'Salvar & Ativar Provedor de Tradução',
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3. Simulador Isolado de Internacionalização ("Testar internacionalização")
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(
            borderColor: OmniTheme.alpha(OmniTheme.amber400, 0.55),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.science_rounded,
                      color: OmniTheme.amber400, size: 19),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Simulador Isolado de Internacionalização',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  OmniPillBadge(
                    text: 'MODO TESTE ISOLADO',
                    color: OmniTheme.amber400,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Preencha o endereço de teste, escolha o país no combobox com bandeira e clique em "Testar internacionalização". Mesmo com o app operando no Brasil, o resultado abaixo executa exclusivamente neste painel.',
                style: TextStyle(fontSize: 11, color: OmniTheme.slate400),
              ),
              const SizedBox(height: 10),
              I18nCountryFlagDropdown(
                value: _testCountryCode,
                label: 'País do Teste (Combobox com Bandeira)',
                onChanged: (cc) {
                  setState(() {
                    _testCountryCode = cc;
                    _prefillSampleAddressForCountry(cc);
                  });
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _testStreetCtrl,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                      decoration: const InputDecoration(labelText: 'Logradouro / Street'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _testNumberCtrl,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                      decoration: const InputDecoration(labelText: 'Número'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _testDistrictCtrl,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                      decoration: const InputDecoration(labelText: 'Bairro / District'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _testCityCtrl,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                      decoration: const InputDecoration(labelText: 'Cidade / City'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _testStateCtrl,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                      decoration: const InputDecoration(labelText: 'Estado / Province'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _testPostalCtrl,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                      decoration: const InputDecoration(labelText: 'CEP / Postal Code'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _testSampleTextCtrl,
                style: const TextStyle(fontSize: 12, color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Frase de Teste para Tradução (Spinozza / API)',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed:
                          _busyTest ? null : () => _runIsolatedI18nTest(i18n),
                      icon: _busyTest
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF05080F),
                              ),
                            )
                          : const Icon(Icons.play_arrow_rounded, size: 19),
                      label: Text(
                        _busyTest
                            ? 'Processando Teste...'
                            : 'Testar internacionalização',
                      ),
                    ),
                  ),
                  if (snap != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Limpar Resultado do Teste',
                      onPressed: () => i18n.clearAdminTestSimulation(),
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: OmniTheme.slate400),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),

        // 4. Resultado do Simulador Isolado (exibido SOMENTE após clicar em "Testar internacionalização")
        if (snap != null) ...[
          const SizedBox(height: 12),
          _AdminTestSnapshotResultCard(snapshot: snap),
        ],
      ],
    );
  }
}

class _AdminTestSnapshotResultCard extends StatelessWidget {
  final AdminI18nTestSnapshot snapshot;
  const _AdminTestSnapshotResultCard({required this.snapshot});

  @override
  Widget build(BuildContext context) {
    final p = snapshot.rulePack;
    final trans = snapshot.sampleTranslation;
    return Directionality(
      textDirection: p.textDirection == TextFlowDirection.rtl
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: OmniTheme.neonCardDecoration(
          active: true,
          borderColor: OmniTheme.neonEmerald,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(p.flagEmoji, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Resultado Isolado: ${p.countryNamePt} (${p.countryNameLocal})',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: OmniTheme.neonEmerald,
                    ),
                  ),
                ),
                OmniPillBadge(
                  text: p.complianceTermsVersion,
                  color: OmniTheme.neonCyan,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Endereço Simulado: ${snapshot.simulatedAddress.street}, ${snapshot.simulatedAddress.number} • ${snapshot.simulatedAddress.city}/${snapshot.simulatedAddress.state} • ${p.postalCodeLabel}: ${snapshot.simulatedAddress.cep}',
              style: const TextStyle(fontSize: 11.5, color: OmniTheme.slate200),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                OmniPillBadge(
                  text: 'Idioma: ${p.defaultLocale}',
                  color: OmniTheme.neonCyan,
                ),
                OmniPillBadge(
                  text: 'Moeda Local: ${snapshot.formattedSampleAmount}',
                  color: OmniTheme.neonEmerald,
                ),
                OmniPillBadge(
                  text: 'R\$ 100 ≈ ${snapshot.converted100BrlFormatted}',
                  color: OmniTheme.amber400,
                ),
                OmniPillBadge(
                  text: '10km = ${snapshot.formattedSampleDistance}',
                  color: OmniTheme.sky400,
                ),
                OmniPillBadge(
                  text: 'Fluxo ${p.textDirection.name.toUpperCase()}',
                  color: OmniTheme.indigo400,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Data/Hora Local: ${snapshot.formattedSampleDate} (${p.defaultTimezoneLabel})',
              style: OmniTheme.monoStyle(fontSize: 10.5, color: OmniTheme.slate300),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: OmniTheme.slate900,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: OmniTheme.slate800),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tradução (${trans?.providerUsed ?? 'spinozza'})',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: OmniTheme.neonCyan,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Original: ${trans?.originalText ?? ''}',
                    style: const TextStyle(fontSize: 11, color: OmniTheme.slate400),
                  ),
                  Text(
                    'Traduzido: ${trans?.translatedText ?? ''}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    trans?.diagnosticMessage ?? '',
                    style: const TextStyle(fontSize: 10, color: OmniTheme.slate400),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Natureza Institucional / Profissional: ${p.institutionalNatureLabel}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              p.professionalRelationshipDescription,
              style: const TextStyle(fontSize: 11, color: OmniTheme.slate300),
            ),
            const SizedBox(height: 6),
            Text(
              'Documentação & Tributos (${p.personalTaxIdLabel} / ${p.businessTaxIdLabel}): ${p.documentValidationRule} • ${p.fiscalAndTaxComplianceNote}',
              style: const TextStyle(fontSize: 10.5, color: OmniTheme.slate300),
            ),
            const SizedBox(height: 6),
            Text(
              'Leis Reais Aplicáveis (${p.privacyLawCode} • ${p.dataProtectionAuthority}):',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: OmniTheme.amber400,
              ),
            ),
            ...p.applicablePrimaryLaws.map(
              (law) => Text(
                '• $law',
                style: const TextStyle(fontSize: 10.5, color: OmniTheme.slate300),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Aceites Contratuais & Regulatórios Adaptados:',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: OmniTheme.neonCyan,
              ),
            ),
            ...p.acceptances.map(
              (acc) => Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '✓ ${acc.title} (${acc.legalBasis}) — ${acc.summary}',
                  style: const TextStyle(fontSize: 10.5, color: OmniTheme.slate200),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
