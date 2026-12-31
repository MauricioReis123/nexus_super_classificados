import '../core/modules/i18n_global_localization_module/i18n_global_localization_service.dart';
import '../tools/i18n.dart';

export '../tools/i18n.dart'
    show
        I18nController,
        I18nCountryCatalog,
        I18nCountryRulePack,
        I18nTranslationResult,
        TranslationProviderConfig;

/// Serviço 07 — Fachada unificada de Internacionalização (i18n).
/// Reutiliza integralmente `lib/tools/i18n.dart` e `I18nGlobalLocalizationService` (Bloco G),
/// evitando qualquer duplicação de catálogos jurídicos, tradução Spinozza ou câmbio.
class I18nService {
  final I18nController toolsController;
  final I18nGlobalLocalizationService? globalLocalization;

  const I18nService({
    required this.toolsController,
    this.globalLocalization,
  });

  String get activeCountryCode => toolsController.effectiveProductionCountryCode;
  String get activeLanguageCode => toolsController.activeRulePack.languageCode;
  String get activeCurrencyCode => toolsController.activeRulePack.currencyCode;
  I18nCountryRulePack get activeRulePack => toolsController.activeRulePack;

  Future<I18nTranslationResult> translate(
    String text, {
    String? targetLanguage,
  }) {
    return I18nTranslationOrchestrator.translate(
      text: text,
      targetLocale: targetLanguage ?? activeLanguageCode,
      config: toolsController.translationConfig,
    );
  }

  String formatLocalCurrency(double amount) {
    return globalLocalization?.formatCurrency(
          amount,
          currencyCode: activeCurrencyCode,
        ) ??
        '${toolsController.activeRulePack.currencySymbol} ${amount.toStringAsFixed(2)}';
  }
}
