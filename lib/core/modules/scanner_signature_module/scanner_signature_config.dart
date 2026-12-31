import '../../../config/matriz_plugavel_config.dart';

class ScannerSignatureConfig {
  final bool enabled;
  final List<String> supportedFormats;
  final bool requireSignerName;
  final bool autoSaveProofFiles;

  const ScannerSignatureConfig({
    this.enabled = true,
    this.supportedFormats = const ['qr', 'ean13', 'ean8', 'code128', 'pix', 'nfe'],
    this.requireSignerName = true,
    this.autoSaveProofFiles = true,
  });

  factory ScannerSignatureConfig.fromMatriz(MatrizPlugavelConfig config) {
    final mod = config.modules['scanner_signature_module'];
    final qr = config.modules['hw_qr_barcode_scanner'];
    final enabled = mod?.enabled ?? true;

    String cred(String key, [String def = '']) {
      final v = (mod?.credentials[key] ?? '').trim();
      if (v.isNotEmpty) return v;
      final b = (qr?.credentials[key] ?? '').trim();
      return b.isEmpty ? def : b;
    }

    final formats = cred('supported_formats', 'qr,ean13,ean8,code128,pix,nfe')
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    return ScannerSignatureConfig(
      enabled: enabled,
      supportedFormats: formats.isEmpty
          ? const ['qr', 'ean13', 'ean8', 'code128']
          : formats,
      requireSignerName: cred('require_signer_name', 'true').toLowerCase() != 'false',
      autoSaveProofFiles: cred('auto_save_proof_files', 'true').toLowerCase() != 'false',
    );
  }
}
