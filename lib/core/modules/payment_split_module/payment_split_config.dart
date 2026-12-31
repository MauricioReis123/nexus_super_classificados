import '../../../config/matriz_plugavel_config.dart';

class PaymentSplitConfig {
  final bool enabled;
  final double defaultPlatformFeePct;
  final double defaultPartnerPct;
  final double pixFeePct;
  final double creditCardBasePct;
  final double debitCardPct;
  final String defaultPixKey;
  final String merchantName;
  final String merchantCity;

  const PaymentSplitConfig({
    this.enabled = true,
    this.defaultPlatformFeePct = 8.0,
    this.defaultPartnerPct = 12.0,
    this.pixFeePct = 0.99,
    this.creditCardBasePct = 3.49,
    this.debitCardPct = 1.69,
    this.defaultPixKey = '',
    this.merchantName = 'PROJETO MATRIZ',
    this.merchantCity = 'SAO PAULO',
  });

  factory PaymentSplitConfig.fromMatriz(MatrizPlugavelConfig config) {
    final mod = config.modules['payment_split_module'];
    final mp = config.modules['pay_mercadopago_pix'];
    final enabled = mod?.enabled ?? (mp?.enabled ?? true);

    String cred(String key, [String def = '']) {
      final v = (mod?.credentials[key] ?? '').trim();
      return v.isEmpty ? def : v;
    }

    return PaymentSplitConfig(
      enabled: enabled,
      defaultPlatformFeePct:
          double.tryParse(cred('default_platform_fee_pct', '8.0')) ?? 8.0,
      defaultPartnerPct:
          double.tryParse(cred('default_partner_pct', '12.0')) ?? 12.0,
      pixFeePct: double.tryParse(cred('pix_fee_pct', '0.99')) ?? 0.99,
      creditCardBasePct:
          double.tryParse(cred('credit_card_base_pct', '3.49')) ?? 3.49,
      debitCardPct: double.tryParse(cred('debit_card_pct', '1.69')) ?? 1.69,
      defaultPixKey: cred('default_pix_key'),
      merchantName: cred('merchant_name', 'PROJETO MATRIZ'),
      merchantCity: cred('merchant_city', 'SAO PAULO'),
    );
  }
}
