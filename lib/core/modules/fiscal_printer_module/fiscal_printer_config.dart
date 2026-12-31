import '../../../config/matriz_plugavel_config.dart';

class FiscalPrinterConfig {
  final bool enabled;
  final String taxRegime;
  final double defaultIcmsPct;
  final double defaultIssPct;
  final double defaultPisCofinsPct;
  final int paperWidthMm;
  final String printerIp;
  final int printerPort;
  final String fiscalBridgeUrl;
  final String issuerName;
  final String issuerCnpj;

  const FiscalPrinterConfig({
    this.enabled = true,
    this.taxRegime = 'simplesNacional',
    this.defaultIcmsPct = 4.0,
    this.defaultIssPct = 3.0,
    this.defaultPisCofinsPct = 1.65,
    this.paperWidthMm = 80,
    this.printerIp = '',
    this.printerPort = 9100,
    this.fiscalBridgeUrl = '',
    this.issuerName = 'PROJETO GENERICO MATRIZ',
    this.issuerCnpj = '00.000.000/0001-00',
  });

  factory FiscalPrinterConfig.fromMatriz(MatrizPlugavelConfig config) {
    final mod = config.modules['fiscal_printer_module'];
    final fin = config.modules['finance_splits_coupons_tax'];
    final enabled = mod?.enabled ?? true;

    String cred(String key, [String def = '']) {
      final v = (mod?.credentials[key] ?? '').trim();
      if (v.isNotEmpty) return v;
      final b = (fin?.credentials[key] ?? '').trim();
      return b.isEmpty ? def : b;
    }

    return FiscalPrinterConfig(
      enabled: enabled,
      taxRegime: cred('tax_regime', 'simplesNacional'),
      defaultIcmsPct: double.tryParse(cred('default_icms_pct', '4.0')) ?? 4.0,
      defaultIssPct: double.tryParse(cred('default_iss_pct', '3.0')) ?? 3.0,
      defaultPisCofinsPct:
          double.tryParse(cred('default_pis_cofins_pct', '1.65')) ?? 1.65,
      paperWidthMm: int.tryParse(cred('paper_width_mm', '80')) ?? 80,
      printerIp: cred('printer_ip'),
      printerPort: int.tryParse(cred('printer_port', '9100')) ?? 9100,
      fiscalBridgeUrl: cred('fiscal_bridge_url'),
      issuerName: cred('issuer_name', 'PROJETO GENERICO MATRIZ'),
      issuerCnpj: cred('issuer_cnpj', '00.000.000/0001-00'),
    );
  }
}
