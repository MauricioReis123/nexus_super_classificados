import '../matriz_module_contract.dart';

enum ScannedCodeKind {
  qrCode,
  ean13,
  ean8,
  code128,
  boletoFebraban,
  pixEmv,
  nfeUrl,
  textOcr,
}

class ScannedCodeResult {
  final String rawValue;
  final ScannedCodeKind kind;
  final bool checksumValid;
  final Map<String, String> extractedFields;
  final DateTime scannedAt;

  const ScannedCodeResult({
    required this.rawValue,
    required this.kind,
    this.checksumValid = true,
    this.extractedFields = const {},
    required this.scannedAt,
  });
}

class SignatureStrokePoint {
  final double x;
  final double y;
  final bool isStrokeStart;

  const SignatureStrokePoint({
    required this.x,
    required this.y,
    this.isStrokeStart = false,
  });
}

class SignedDocumentProof {
  final String proofId;
  final String documentTitle;
  final String signerName;
  final String signerDocument;
  final String svgPayload;
  final String sha256Hash;
  final int strokePointsCount;
  final DateTime signedAtUtc;

  const SignedDocumentProof({
    required this.proofId,
    required this.documentTitle,
    required this.signerName,
    required this.signerDocument,
    required this.svgPayload,
    required this.sha256Hash,
    required this.strokePointsCount,
    required this.signedAtUtc,
  });

  Map<String, dynamic> toJson() => {
        'proof_id': proofId,
        'document_title': documentTitle,
        'signer_name': signerName,
        'signer_document': signerDocument,
        'sha256_hash': sha256Hash,
        'stroke_points_count': strokePointsCount,
        'signed_at_utc': signedAtUtc.toIso8601String(),
        'svg_payload': svgPayload,
      };
}

abstract class ScannerSignatureContract extends MatrizCoreModuleContract {
  List<ScannedCodeResult> get scanHistory;
  List<SignatureStrokePoint> get activeSignaturePoints;
  SignedDocumentProof? get lastSignatureProof;

  ScannedCodeResult parseAndClassifyCode(String rawCode);
  bool isValidEan13(String code);
  Future<String> runOcrFromCameraOrGallery({bool fromCamera = false});

  void addSignaturePoint(SignatureStrokePoint pt);
  void clearSignaturePad();
  Future<SignedDocumentProof?> finalizeDigitalSignature({
    required String documentTitle,
    required String signerName,
    String signerDocument = '',
  });
}
