import '../matriz_module_contract.dart';

enum TextFlowDirection {
  ltr,
  rtl,
}

enum MeasurementUnitSystem {
  metric,
  imperial,
}

class CurrencyQuote {
  final String currencyCode;
  final String symbol;
  final double rateFromUsd;
  final DateTime updatedAtUtc;

  const CurrencyQuote({
    required this.currencyCode,
    required this.symbol,
    required this.rateFromUsd,
    required this.updatedAtUtc,
  });
}

class CountryPolicyProfile {
  final String countryCode; // BR | US | PT | ES | AR | GB | AE
  final String countryName;
  final String defaultLocale;
  final String currencyCode;
  final String dialingCodeDdi;
  final String postalMaskHint;
  final RegExp postalRegex;
  final String personalTaxIdLabel;
  final String businessTaxIdLabel;
  final String privacyRegulation; // LGPD | CCPA | GDPR | PDPL
  final double standardVatOrTaxPct;
  final TextFlowDirection textDirection;

  const CountryPolicyProfile({
    required this.countryCode,
    required this.countryName,
    required this.defaultLocale,
    required this.currencyCode,
    required this.dialingCodeDdi,
    required this.postalMaskHint,
    required this.postalRegex,
    required this.personalTaxIdLabel,
    required this.businessTaxIdLabel,
    required this.privacyRegulation,
    required this.standardVatOrTaxPct,
    this.textDirection = TextFlowDirection.ltr,
  });
}

abstract class I18nGlobalLocalizationContract extends MatrizCoreModuleContract {
  String get activeLocale;
  String get activeCurrency;
  CountryPolicyProfile get activeCountryPolicy;
  MeasurementUnitSystem get activeUnitSystem;
  TextFlowDirection get textDirection;

  void setLocale(String localeCode);
  void setCountryProfile(String countryCode);
  void setUnitSystem(MeasurementUnitSystem system);

  String translateKey(
    String key, {
    int? count,
    String gender = 'neutral',
    Map<String, String> params = const {},
  });

  String formatCurrency(double amount, {String? currencyCode, String? locale});
  double convertCurrency(double amount, {required String from, required String to});
  Future<bool> refreshFxRates({String baseCurrency = 'USD'});

  double convertDistance(double kmValue, {MeasurementUnitSystem? targetSystem});
  double convertWeight(double kgValue, {MeasurementUnitSystem? targetSystem});
  double convertTemperature(double celsiusValue, {MeasurementUnitSystem? targetSystem});

  bool validateRegionalDocument(String value, {String? countryCode, bool isBusiness = false});
  bool validatePostalCode(String postalCode, {String? countryCode});
  String formatUtcToTimezone(DateTime utcTime, int offsetHours);
}
