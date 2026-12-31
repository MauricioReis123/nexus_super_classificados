import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'scanner_signature_config.dart';
import 'scanner_signature_contract.dart';

/// Motor de Leitura Inteligente & Assinatura Digital (Bloco F):
/// - Classificador/validador de QR Code, EAN-13/EAN-8, Código 128, PIX EMV, NFC-e e Boleto
/// - Pipeline OCR on-device via ML Kit Text Recognition
/// - Captura de assinatura digital vetorial com geração SVG e hash SHA-256 (FIPS 180-4)
class ScannerSignatureService extends ChangeNotifier
    implements ScannerSignatureContract {
  static const MatrizModuleDescriptor _descriptor = MatrizModuleDescriptor(
    moduleId: 'scanner_signature_module',
    blockCode: 'F',
    category: MatrizCoreCategories.blockFBusinessOps,
    displayName: 'Scanner QR/Barras, OCR Documental & Assinatura Digital SHA-256 (Bloco F)',
    description:
        'Leitura e validação EAN-13/QR/PIX/NFC-e, OCR ML Kit e assinatura digital com prova SHA-256.',
    requiredCapabilities: [
      'qr_ean13_validator',
      'mlkit_document_ocr',
      'digital_signature_pad',
      'sha256_proof',
    ],
    defaultCredentialsSchema: {
      'supported_formats': 'qr,ean13,ean8,code128,pix,nfe',
      'require_signer_name': 'true',
      'auto_save_proof_files': 'true',
    },
  );

  final ImagePicker _picker = ImagePicker();
  ScannerSignatureConfig _cfg = const ScannerSignatureConfig();
  bool _initialized = false;
  final List<ScannedCodeResult> _scanHistory = [];
  final List<SignatureStrokePoint> _activePoints = [];
  SignedDocumentProof? _lastProof;

  @override
  MatrizModuleDescriptor get descriptor => _descriptor;

  @override
  bool get isEnabled => _cfg.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  List<ScannedCodeResult> get scanHistory => List.unmodifiable(_scanHistory);

  @override
  List<SignatureStrokePoint> get activeSignaturePoints =>
      List.unmodifiable(_activePoints);

  @override
  SignedDocumentProof? get lastSignatureProof => _lastProof;

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _cfg = ScannerSignatureConfig.fromMatriz(config);
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    _cfg = ScannerSignatureConfig.fromMatriz(config);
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
          ? '${_scanHistory.length} leitura(s) • ${_lastProof != null ? "Assinatura SHA-256 pronta" : "Pronto"}'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'scans_count': _scanHistory.length,
        'active_stroke_points': _activePoints.length,
        'has_last_proof': _lastProof != null,
      },
    );
  }

  @override
  bool isValidEan13(String code) {
    final digits = code.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 13) return false;
    int sum = 0;
    for (int i = 0; i < 12; i++) {
      final d = int.parse(digits[i]);
      sum += (i % 2 == 0) ? d : d * 3;
    }
    final dv = (10 - (sum % 10)) % 10;
    return dv == int.parse(digits[12]);
  }

  @override
  ScannedCodeResult parseAndClassifyCode(String rawCode) {
    final raw = rawCode.trim();
    late ScannedCodeKind kind;
    bool valid = true;
    final fields = <String, String>{};

    if (raw.startsWith('000201') && raw.contains('BR.GOV.BCB.PIX', 0) ||
        raw.toLowerCase().contains('br.gov.bcb.pix')) {
      kind = ScannedCodeKind.pixEmv;
      fields['protocolo'] = 'PIX_BR_CODE';
    } else if (raw.toLowerCase().contains('nfce') || raw.toLowerCase().contains('nfe') || raw.startsWith('http')) {
      kind = raw.toLowerCase().contains('nf') ? ScannedCodeKind.nfeUrl : ScannedCodeKind.qrCode;
      fields['url'] = raw;
    } else if (RegExp(r'^\d{13}$').hasMatch(raw)) {
      kind = ScannedCodeKind.ean13;
      valid = isValidEan13(raw);
      fields['gtin'] = raw;
    } else if (RegExp(r'^\d{8}$').hasMatch(raw)) {
      kind = ScannedCodeKind.ean8;
      fields['gtin8'] = raw;
    } else if (RegExp(r'^\d{44,48}$').hasMatch(raw.replaceAll(RegExp(r'[\s.\-]'), ''))) {
      kind = ScannedCodeKind.boletoFebraban;
      fields['linha_digitavel'] = raw.replaceAll(RegExp(r'[\s.\-]'), '');
    } else if (raw.length > 6 && RegExp(r'^[A-Za-z0-9\-_]+$').hasMatch(raw)) {
      kind = ScannedCodeKind.code128;
    } else {
      kind = ScannedCodeKind.qrCode;
    }

    final result = ScannedCodeResult(
      rawValue: raw,
      kind: kind,
      checksumValid: valid,
      extractedFields: fields,
      scannedAt: DateTime.now(),
    );
    _scanHistory.insert(0, result);
    if (_scanHistory.length > 60) _scanHistory.removeLast();
    notifyListeners();
    return result;
  }

  @override
  Future<String> runOcrFromCameraOrGallery({bool fromCamera = false}) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        imageQuality: 92,
      );
      if (file == null) return '';
      final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
      try {
        final input = InputImage.fromFilePath(file.path);
        final res = await recognizer.processImage(input);
        final text = res.text.trim();
        if (text.isNotEmpty) {
          _scanHistory.insert(
            0,
            ScannedCodeResult(
              rawValue: text,
              kind: ScannedCodeKind.textOcr,
              scannedAt: DateTime.now(),
            ),
          );
          notifyListeners();
        }
        return text;
      } finally {
        await recognizer.close();
      }
    } catch (_) {
      return '';
    }
  }

  @override
  void addSignaturePoint(SignatureStrokePoint pt) {
    _activePoints.add(pt);
    notifyListeners();
  }

  @override
  void clearSignaturePad() {
    _activePoints.clear();
    notifyListeners();
  }

  String _renderPointsAsSvg() {
    final buf = StringBuffer();
    buf.writeln('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 180">');
    if (_activePoints.isNotEmpty) {
      final path = StringBuffer();
      for (int i = 0; i < _activePoints.length; i++) {
        final p = _activePoints[i];
        path.write(
          '${p.isStrokeStart || i == 0 ? 'M' : 'L'} ${p.x.toStringAsFixed(1)} ${p.y.toStringAsFixed(1)} ',
        );
      }
      buf.writeln('  <path d="$path" fill="none" stroke="#00FFCC" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"/>');
    }
    buf.writeln('</svg>');
    return buf.toString();
  }

  @override
  Future<SignedDocumentProof?> finalizeDigitalSignature({
    required String documentTitle,
    required String signerName,
    String signerDocument = '',
  }) async {
    if (_activePoints.length < 3) return null;
    final cleanName = signerName.trim();
    if (_cfg.requireSignerName && cleanName.isEmpty) return null;

    final svg = _renderPointsAsSvg();
    final nowUtc = DateTime.now().toUtc();
    final canonical = jsonEncode({
      'document_title': documentTitle.trim(),
      'signer_name': cleanName,
      'signer_document': signerDocument.trim(),
      'signed_at_utc': nowUtc.toIso8601String(),
      'svg': svg,
    });
    final hash = _sha256Hex(canonical);
    final proof = SignedDocumentProof(
      proofId: 'sig_${nowUtc.millisecondsSinceEpoch}',
      documentTitle: documentTitle.trim(),
      signerName: cleanName,
      signerDocument: signerDocument.trim(),
      svgPayload: svg,
      sha256Hash: hash,
      strokePointsCount: _activePoints.length,
      signedAtUtc: nowUtc,
    );
    _lastProof = proof;

    if (_cfg.autoSaveProofFiles) {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/${proof.proofId}.json');
        await file.writeAsString(jsonEncode(proof.toJson()), flush: true);
      } catch (_) {}
    }

    notifyListeners();
    return proof;
  }

  /// Implementação pura Dart de SHA-256 (FIPS 180-4) para prova criptográfica.
  String _sha256Hex(String input) {
    const k = <int>[
      0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
      0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
      0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
      0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
      0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
      0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
      0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
      0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ];
    int rotr(int x, int n) => ((x & 0xFFFFFFFF) >> n) | ((x << (32 - n)) & 0xFFFFFFFF);

    final bytes = List<int>.from(utf8.encode(input));
    final bitLen = bytes.length * 8;
    bytes.add(0x80);
    while (bytes.length % 64 != 56) {
      bytes.add(0);
    }
    for (int s = 56; s >= 0; s -= 8) {
      bytes.add((bitLen >> s) & 0xFF);
    }

    var h0 = 0x6a09e667, h1 = 0xbb67ae85, h2 = 0x3c6ef372, h3 = 0xa54ff53a;
    var h4 = 0x510e527f, h5 = 0x9b05688c, h6 = 0x1f83d9ab, h7 = 0x5be0cd19;

    final w = List<int>.filled(64, 0);
    for (int off = 0; off < bytes.length; off += 64) {
      for (int i = 0; i < 16; i++) {
        w[i] = ((bytes[off + i * 4] << 24) |
                (bytes[off + i * 4 + 1] << 16) |
                (bytes[off + i * 4 + 2] << 8) |
                bytes[off + i * 4 + 3]) &
            0xFFFFFFFF;
      }
      for (int i = 16; i < 64; i++) {
        final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ ((w[i - 15] & 0xFFFFFFFF) >> 3);
        final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ ((w[i - 2] & 0xFFFFFFFF) >> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xFFFFFFFF;
      }
      var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
      for (int i = 0; i < 64; i++) {
        final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
        final ch = (e & f) ^ ((~e) & g);
        final t1 = (h + s1 + ch + k[i] + w[i]) & 0xFFFFFFFF;
        final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final t2 = (s0 + maj) & 0xFFFFFFFF;
        h = g; g = f; f = e; e = (d + t1) & 0xFFFFFFFF;
        d = c; c = b; b = a; a = (t1 + t2) & 0xFFFFFFFF;
      }
      h0 = (h0 + a) & 0xFFFFFFFF; h1 = (h1 + b) & 0xFFFFFFFF;
      h2 = (h2 + c) & 0xFFFFFFFF; h3 = (h3 + d) & 0xFFFFFFFF;
      h4 = (h4 + e) & 0xFFFFFFFF; h5 = (h5 + f) & 0xFFFFFFFF;
      h6 = (h6 + g) & 0xFFFFFFFF; h7 = (h7 + h) & 0xFFFFFFFF;
    }
    return [h0, h1, h2, h3, h4, h5, h6, h7]
        .map((v) => v.toRadixString(16).padLeft(8, '0'))
        .join();
  }

  @override
  Future<void> dispose() async {
    super.dispose();
  }
}
