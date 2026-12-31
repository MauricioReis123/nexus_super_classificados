import '../../../config/matriz_plugavel_config.dart';

class I18nGlobalLocalizationConfig {
  final bool enabled;
  final String defaultLocale;
  final String defaultCurrency;
  final String defaultCountryCode;
  final String unitSystem;
  final String fxApiUrl;

  const I18nGlobalLocalizationConfig({
    this.enabled = true,
    this.defaultLocale = 'pt_BR',
    this.defaultCurrency = 'BRL',
    this.defaultCountryCode = 'BR',
    this.unitSystem = 'metric',
    this.fxApiUrl = 'https://api.frankfurter.app/latest?from=USD',
  });

  factory I18nGlobalLocalizationConfig.fromMatriz(MatrizPlugavelConfig config) {
    final mod = config.modules['i18n_global_localization_module'];
    final ops = config.modules['ops_translation_i18n'];
    final enabled = mod?.enabled ?? (ops?.enabled ?? true);

    String cred(String key, [String def = '']) {
      final v = (mod?.credentials[key] ?? '').trim();
      if (v.isNotEmpty) return v;
      final b = (ops?.credentials[key] ?? '').trim();
      return b.isEmpty ? def : b;
    }

    return I18nGlobalLocalizationConfig(
      enabled: enabled,
      defaultLocale: cred('default_locale', config.segmentProfile.defaultLocale),
      defaultCurrency: cred('default_currency', 'BRL'),
      defaultCountryCode: cred('default_country_code', 'BR'),
      unitSystem: cred('unit_system', 'metric'),
      fxApiUrl: cred('fx_api_url', 'https://api.frankfurter.app/latest?from=USD'),
    );
  }
}
