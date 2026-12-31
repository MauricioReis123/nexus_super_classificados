import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../../../config/matriz_plugavel_config.dart';
import '../../../utils/document_validators.dart';
import '../matriz_module_contract.dart';
import 'i18n_global_localization_config.dart';
import 'i18n_global_localization_contract.dart';

/// Motor Global de Internacionalização, Multi-Moeda & Conformidade Regional (Bloco G):
/// - Sistema ARB/`intl` com pluralização (`zero`/`one`/`other`), gênero e LTR/RTL
/// - Multi-Moeda & Câmbio com formatação nativa e cache offline
/// - Conversão métrico/imperial (km/mi, kg/lb, °C/°F), fusos horários, DDI e máscaras postais
/// - `CountryPolicyProfile` (BR, US, PT, ES, AR, GB, AE) com LGPD/GDPR/CCPA/PDPL e validadores
class I18nGlobalLocalizationService extends ChangeNotifier
    implements I18nGlobalLocalizationContract {
  static const MatrizModuleDescriptor _descriptor = MatrizModuleDescriptor(
    moduleId: 'i18n_global_localization_module',
    blockCode: 'G',
    category: MatrizCoreCategories.blockGGlobalization,
    displayName: 'i18n Global (ARB/RTL), Multi-Moeda, Unidades & CountryPolicyProfile (Bloco G)',
    description:
        'Localização ARB/intl, câmbio multi-moeda offline-first, unidades métrico/imperial e políticas por país.',
    requiredCapabilities: [
      'arb_plural_gender_rtl',
      'multi_currency_fx',
      'metric_imperial_ddi_postal',
      'country_policy_lgpd_gdpr_ccpa',
    ],
    defaultCredentialsSchema: {
      'default_locale': 'pt_BR',
      'default_currency': 'BRL',
      'default_country_code': 'BR',
      'unit_system': 'metric',
      'fx_api_url': 'https://api.frankfurter.app/latest?from=USD',
    },
  );

  static final Map<String, CountryPolicyProfile> _countryProfiles = {
    'BR': CountryPolicyProfile(
      countryCode: 'BR',
      countryName: 'Brasil',
      defaultLocale: 'pt_BR',
      currencyCode: 'BRL',
      dialingCodeDdi: '+55',
      postalMaskHint: '00000-000',
      postalRegex: RegExp(r'^\d{5}-?\d{3}$'),
      personalTaxIdLabel: 'CPF',
      businessTaxIdLabel: 'CNPJ',
      privacyRegulation: 'LGPD',
      standardVatOrTaxPct: 12.0,
    ),
    'US': CountryPolicyProfile(
      countryCode: 'US',
      countryName: 'United States',
      defaultLocale: 'en_US',
      currencyCode: 'USD',
      dialingCodeDdi: '+1',
      postalMaskHint: '00000 / 00000-0000',
      postalRegex: RegExp(r'^\d{5}(-\d{4})?$'),
      personalTaxIdLabel: 'SSN',
      businessTaxIdLabel: 'EIN',
      privacyRegulation: 'CCPA',
      standardVatOrTaxPct: 7.5,
    ),
    'PT': CountryPolicyProfile(
      countryCode: 'PT',
      countryName: 'Portugal',
      defaultLocale: 'pt_PT',
      currencyCode: 'EUR',
      dialingCodeDdi: '+351',
      postalMaskHint: '0000-000',
      postalRegex: RegExp(r'^\d{4}-\d{3}$'),
      personalTaxIdLabel: 'NIF',
      businessTaxIdLabel: 'NIPC / VAT',
      privacyRegulation: 'GDPR',
      standardVatOrTaxPct: 23.0,
    ),
    'ES': CountryPolicyProfile(
      countryCode: 'ES',
      countryName: 'España',
      defaultLocale: 'es_ES',
      currencyCode: 'EUR',
      dialingCodeDdi: '+34',
      postalMaskHint: '00000',
      postalRegex: RegExp(r'^\d{5}$'),
      personalTaxIdLabel: 'DNI / NIE',
      businessTaxIdLabel: 'CIF / VAT',
      privacyRegulation: 'GDPR',
      standardVatOrTaxPct: 21.0,
    ),
    'AR': CountryPolicyProfile(
      countryCode: 'AR',
      countryName: 'Argentina',
      defaultLocale: 'es_AR',
      currencyCode: 'ARS',
      dialingCodeDdi: '+54',
      postalMaskHint: 'C1000 / 0000',
      postalRegex: RegExp(r'^([A-Z]?\d{4}[A-Z]{0,3})$'),
      personalTaxIdLabel: 'DNI / CUIL',
      businessTaxIdLabel: 'CUIT',
      privacyRegulation: 'PDPA_AR',
      standardVatOrTaxPct: 21.0,
    ),
    'GB': CountryPolicyProfile(
      countryCode: 'GB',
      countryName: 'United Kingdom',
      defaultLocale: 'en_GB',
      currencyCode: 'GBP',
      dialingCodeDdi: '+44',
      postalMaskHint: 'SW1A 1AA',
      postalRegex: RegExp(r'^[A-Z]{1,2}\d[A-Z\d]?\s?\d[A-Z]{2}$', caseSensitive: false),
      personalTaxIdLabel: 'NINO',
      businessTaxIdLabel: 'VAT UK',
      privacyRegulation: 'UK_GDPR',
      standardVatOrTaxPct: 20.0,
    ),
    'AE': CountryPolicyProfile(
      countryCode: 'AE',
      countryName: 'United Arab Emirates',
      defaultLocale: 'ar_AE',
      currencyCode: 'AED',
      dialingCodeDdi: '+971',
      postalMaskHint: '00000',
      postalRegex: RegExp(r'^[0-9A-Z\-]{3,10}$'),
      personalTaxIdLabel: 'Emirates ID',
      businessTaxIdLabel: 'TRN VAT',
      privacyRegulation: 'PDPL_AE',
      standardVatOrTaxPct: 5.0,
      textDirection: TextFlowDirection.rtl,
    ),
  };

  static const Map<String, Map<String, String>> _arbCatalog = {
    'pt_BR': {
      'welcome': 'Bem-vindo à Projeto Matriz',
      'orders_zero': 'Nenhum registro pendente',
      'orders_one': '1 registro pendente',
      'orders_other': '{count} registros pendentes',
      'consent_notice': 'Seus dados são protegidos conforme a LGPD.',
    },
    'en_US': {
      'welcome': 'Welcome to Generic Matrix',
      'orders_zero': 'No pending records',
      'orders_one': '1 pending record',
      'orders_other': '{count} pending records',
      'consent_notice': 'Your data is protected under CCPA/privacy standards.',
    },
    'es_ES': {
      'welcome': 'Bienvenido a Projeto Matriz',
      'orders_zero': 'Sin registros pendientes',
      'orders_one': '1 registro pendiente',
      'orders_other': '{count} registros pendientes',
      'consent_notice': 'Tus datos están protegidos bajo el GDPR.',
    },
    'ar_AE': {
      'welcome': 'مرحباً بكم في النظام الأساسي',
      'orders_zero': 'لا توجد سجلات معلقة',
      'orders_one': 'سجل واحد معلق',
      'orders_other': '{count} سجلات معلقة',
      'consent_notice': 'بياناتك محمية وفقاً لسياسة الخصوصية.',
    },
  };

  final Map<String, CurrencyQuote> _fxQuotes = {
    'USD': CurrencyQuote(currencyCode: 'USD', symbol: '\$', rateFromUsd: 1.0, updatedAtUtc: DateTime.now().toUtc()),
    'BRL': CurrencyQuote(currencyCode: 'BRL', symbol: 'R\$', rateFromUsd: 5.75, updatedAtUtc: DateTime.now().toUtc()),
    'EUR': CurrencyQuote(currencyCode: 'EUR', symbol: '€', rateFromUsd: 0.92, updatedAtUtc: DateTime.now().toUtc()),
    'GBP': CurrencyQuote(currencyCode: 'GBP', symbol: '£', rateFromUsd: 0.79, updatedAtUtc: DateTime.now().toUtc()),
    'ARS': CurrencyQuote(currencyCode: 'ARS', symbol: 'ARS\$', rateFromUsd: 990.0, updatedAtUtc: DateTime.now().toUtc()),
    'AED': CurrencyQuote(currencyCode: 'AED', symbol: 'AED', rateFromUsd: 3.67, updatedAtUtc: DateTime.now().toUtc()),
  };

  I18nGlobalLocalizationConfig _cfg = const I18nGlobalLocalizationConfig();
  bool _initialized = false;
  String _activeLocale = 'pt_BR';
  String _activeCurrency = 'BRL';
  CountryPolicyProfile _activePolicy = _countryProfiles['BR']!;
  MeasurementUnitSystem _unitSystem = MeasurementUnitSystem.metric;

  @override
  MatrizModuleDescriptor get descriptor => _descriptor;

  @override
  bool get isEnabled => _cfg.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  String get activeLocale => _activeLocale;

  @override
  String get activeCurrency => _activeCurrency;

  @override
  CountryPolicyProfile get activeCountryPolicy => _activePolicy;

  @override
  MeasurementUnitSystem get activeUnitSystem => _unitSystem;

  @override
  TextFlowDirection get textDirection {
    final lang = _activeLocale.split('_').first.toLowerCase();
    return {'ar', 'he', 'fa', 'ur'}.contains(lang)
        ? TextFlowDirection.rtl
        : _activePolicy.textDirection;
  }

  List<CountryPolicyProfile> get supportedCountries =>
      List.unmodifiable(_countryProfiles.values);

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _cfg = I18nGlobalLocalizationConfig.fromMatriz(config);
    setCountryProfile(_cfg.defaultCountryCode);
    _activeLocale = _cfg.defaultLocale;
    _activeCurrency = _cfg.defaultCurrency;
    _unitSystem = _cfg.unitSystem == 'imperial'
        ? MeasurementUnitSystem.imperial
        : MeasurementUnitSystem.metric;
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    _cfg = I18nGlobalLocalizationConfig.fromMatriz(config);
    notifyListeners();
  }

  @override
  Future<MatrizModuleHealth> checkHealth() async {
    return MatrizModuleHealth(
      moduleId: _descriptor.moduleId,
      enabled: isEnabled,
      initialized: _initialized,
      status: !isEnabled ? 'disabled' : 'ready',
      message: isEnabled
          ? '${_activePolicy.countryCode} ($_activeLocale • $_activeCurrency • ${_activePolicy.privacyRegulation})'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'country': _activePolicy.countryCode,
        'locale': _activeLocale,
        'currency': _activeCurrency,
        'rtl': textDirection == TextFlowDirection.rtl,
        'unit_system': _unitSystem.name,
      },
    );
  }

  @override
  void setLocale(String localeCode) {
    _activeLocale = localeCode.trim();
    notifyListeners();
  }

  @override
  void setCountryProfile(String countryCode) {
    final code = countryCode.trim().toUpperCase();
    final profile = _countryProfiles[code] ?? _countryProfiles['BR']!;
    _activePolicy = profile;
    _activeLocale = profile.defaultLocale;
    _activeCurrency = profile.currencyCode;
    notifyListeners();
  }

  @override
  void setUnitSystem(MeasurementUnitSystem system) {
    _unitSystem = system;
    notifyListeners();
  }

  @override
  String translateKey(
    String key, {
    int? count,
    String gender = 'neutral',
    Map<String, String> params = const {},
  }) {
    final dict = _arbCatalog[_activeLocale] ?? _arbCatalog['pt_BR']!;
    String effectiveKey = key;
    if (count != null) {
      effectiveKey = count == 0
          ? '${key}_zero'
          : (count == 1 ? '${key}_one' : '${key}_other');
    } else if (gender != 'neutral' && dict.containsKey('${key}_$gender')) {
      effectiveKey = '${key}_$gender';
    }
    var template = dict[effectiveKey] ?? dict[key] ?? key;
    if (count != null) {
      template = template.replaceAll('{count}', count.toString());
    }
    for (final e in params.entries) {
      template = template.replaceAll('{${e.key}}', e.value);
    }
    return template;
  }

  @override
  String formatCurrency(double amount, {String? currencyCode, String? locale}) {
    final code = (currencyCode ?? _activeCurrency).toUpperCase();
    final sym = _fxQuotes[code]?.symbol ?? code;
    final loc = locale ?? _activeLocale;
    try {
      return NumberFormat.currency(locale: loc, name: code, symbol: sym).format(amount);
    } catch (_) {
      return '$sym ${amount.toStringAsFixed(2)}';
    }
  }

  @override
  double convertCurrency(double amount, {required String from, required String to}) {
    final fRate = _fxQuotes[from.toUpperCase()]?.rateFromUsd ?? 1.0;
    final tRate = _fxQuotes[to.toUpperCase()]?.rateFromUsd ?? 1.0;
    final inUsd = amount / fRate;
    return ((inUsd * tRate) * 100).roundToDouble() / 100.0;
  }

  @override
  Future<bool> refreshFxRates({String baseCurrency = 'USD'}) async {
    try {
      final resp = await http.get(Uri.parse(_cfg.fxApiUrl)).timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final j = jsonDecode(resp.body) as Map;
        final rates = j['rates'] as Map?;
        if (rates != null) {
          final now = DateTime.now().toUtc();
          for (final code in ['BRL', 'EUR', 'GBP']) {
            if (rates[code] is num) {
              final existing = _fxQuotes[code];
              _fxQuotes[code] = CurrencyQuote(
                currencyCode: code,
                symbol: existing?.symbol ?? code,
                rateFromUsd: (rates[code] as num).toDouble(),
                updatedAtUtc: now,
              );
            }
          }
          notifyListeners();
          return true;
        }
      }
    } catch (_) {}
    return false;
  }

  @override
  double convertDistance(double kmValue, {MeasurementUnitSystem? targetSystem}) {
    final sys = targetSystem ?? _unitSystem;
    return sys == MeasurementUnitSystem.imperial ? kmValue * 0.621371 : kmValue;
  }

  @override
  double convertWeight(double kgValue, {MeasurementUnitSystem? targetSystem}) {
    final sys = targetSystem ?? _unitSystem;
    return sys == MeasurementUnitSystem.imperial ? kgValue * 2.20462 : kgValue;
  }

  @override
  double convertTemperature(double celsiusValue, {MeasurementUnitSystem? targetSystem}) {
    final sys = targetSystem ?? _unitSystem;
    return sys == MeasurementUnitSystem.imperial ? (celsiusValue * 9 / 5) + 32 : celsiusValue;
  }

  @override
  bool validateRegionalDocument(
    String value, {
    String? countryCode,
    bool isBusiness = false,
  }) {
    final cc = (countryCode ?? _activePolicy.countryCode).toUpperCase();
    final clean = value.trim();
    if (cc == 'BR') {
      final digits = clean.replaceAll(RegExp(r'\D'), '');
      if (!isBusiness) return isValidBrazilianCpf(digits);
      return _isValidBrazilianCnpj(digits);
    }
    if (cc == 'US') {
      return isBusiness
          ? RegExp(r'^\d{2}-?\d{7}$').hasMatch(clean)
          : RegExp(r'^\d{3}-?\d{2}-?\d{4}$').hasMatch(clean);
    }
    if (cc == 'PT') {
      return RegExp(r'^\d{9}$').hasMatch(clean.replaceAll(RegExp(r'\D'), ''));
    }
    return clean.length >= 6;
  }

  bool _isValidBrazilianCnpj(String digits) {
    if (digits.length != 14 || RegExp(r'^(\d)\1{13}$').hasMatch(digits)) return false;
    const w1 = [5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    const w2 = [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2];
    int s1 = 0;
    for (int i = 0; i < 12; i++) {
      s1 += int.parse(digits[i]) * w1[i];
    }
    final dv1 = (s1 % 11) < 2 ? 0 : 11 - (s1 % 11);
    if (dv1 != int.parse(digits[12])) return false;
    int s2 = 0;
    for (int i = 0; i < 13; i++) {
      s2 += int.parse(digits[i]) * w2[i];
    }
    final dv2 = (s2 % 11) < 2 ? 0 : 11 - (s2 % 11);
    return dv2 == int.parse(digits[13]);
  }

  @override
  bool validatePostalCode(String postalCode, {String? countryCode}) {
    final cc = (countryCode ?? _activePolicy.countryCode).toUpperCase();
    final profile = _countryProfiles[cc] ?? _activePolicy;
    return profile.postalRegex.hasMatch(postalCode.trim());
  }

  @override
  String formatUtcToTimezone(DateTime utcTime, int offsetHours) {
    final shifted = utcTime.toUtc().add(Duration(hours: offsetHours));
    final sign = offsetHours >= 0 ? '+' : '';
    return '${DateFormat('yyyy-MM-dd HH:mm').format(shifted)} (UTC$sign$offsetHours)';
  }

  @override
  Future<void> dispose() async {
    super.dispose();
  }
}
