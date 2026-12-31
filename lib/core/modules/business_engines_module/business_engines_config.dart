import '../../../config/matriz_plugavel_config.dart';

class BusinessEnginesConfig {
  final bool enabled;
  final int defaultSlotMinutes;
  final double cashbackPercent;
  final double pointsPerCurrency;
  final bool lowStockAlertEnabled;
  final String brandPrimaryHex;

  const BusinessEnginesConfig({
    this.enabled = true,
    this.defaultSlotMinutes = 30,
    this.cashbackPercent = 5.0,
    this.pointsPerCurrency = 1.0,
    this.lowStockAlertEnabled = true,
    this.brandPrimaryHex = '#00FFCC',
  });

  factory BusinessEnginesConfig.fromMatriz(MatrizPlugavelConfig config) {
    final mod = config.modules['business_engines_module'];
    final ops = config.modules['ops_catalog_inventory_workflow'];
    final enabled = mod?.enabled ?? true;

    String cred(String key, [String def = '']) {
      final v = (mod?.credentials[key] ?? '').trim();
      if (v.isNotEmpty) return v;
      final b = (ops?.credentials[key] ?? '').trim();
      return b.isEmpty ? def : b;
    }

    return BusinessEnginesConfig(
      enabled: enabled,
      defaultSlotMinutes:
          (int.tryParse(cred('default_slot_minutes', '30')) ?? 30).clamp(5, 240),
      cashbackPercent:
          (double.tryParse(cred('cashback_percent', '5.0')) ?? 5.0).clamp(0.0, 50.0),
      pointsPerCurrency:
          (double.tryParse(cred('points_per_currency', '1.0')) ?? 1.0).clamp(0.0, 100.0),
      lowStockAlertEnabled:
          cred('low_stock_alert_enabled', 'true').toLowerCase() != 'false',
      brandPrimaryHex: cred('brand_primary_hex', '#00FFCC'),
    );
  }
}
