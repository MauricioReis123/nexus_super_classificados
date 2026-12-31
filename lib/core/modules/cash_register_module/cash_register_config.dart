import '../../../config/matriz_plugavel_config.dart';

class CashRegisterConfig {
  final bool enabled;
  final String defaultCurrency;
  final bool requireBlindClose;
  final double maxBleedingAlertAmount;
  final double defaultTaxRatePct;

  const CashRegisterConfig({
    this.enabled = true,
    this.defaultCurrency = 'BRL',
    this.requireBlindClose = true,
    this.maxBleedingAlertAmount = 1000.0,
    this.defaultTaxRatePct = 6.0,
  });

  factory CashRegisterConfig.fromMatriz(MatrizPlugavelConfig config) {
    final mod = config.modules['cash_register_module'];
    final baseWallet = config.modules['finance_wallet_ledger'];
    final enabled = mod?.enabled ?? (baseWallet?.enabled ?? true);

    String cred(String key, [String def = '']) {
      final v = (mod?.credentials[key] ?? '').trim();
      if (v.isNotEmpty) return v;
      final b = (baseWallet?.credentials[key] ?? '').trim();
      return b.isEmpty ? def : b;
    }

    return CashRegisterConfig(
      enabled: enabled,
      defaultCurrency: cred('default_currency', 'BRL'),
      requireBlindClose: cred('require_blind_close', 'true').toLowerCase() != 'false',
      maxBleedingAlertAmount:
          double.tryParse(cred('max_bleeding_alert_amount', '1000.0')) ?? 1000.0,
      defaultTaxRatePct:
          double.tryParse(cred('default_tax_rate_pct', '6.0')) ?? 6.0,
    );
  }
}
