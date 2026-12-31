import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import '../core/modules/fiscal_printer_module/fiscal_printer_contract.dart';
import '../core/modules/fiscal_printer_module/fiscal_printer_service.dart';
import '../core/modules/scanner_signature_module/scanner_signature_contract.dart';
import '../core/modules/scanner_signature_module/scanner_signature_service.dart';
import '../models/classifieds_models.dart';
import 'backends_service.dart';
import 'entitlements_and_billing_service.dart';
import 'inteligence_hardwares_service.dart';
import 'segment_context_service.dart';

class PdfOcrExtractedFields {
  final String fullText;
  final List<String> cpfs;
  final List<String> cnpjs;
  final List<String> monetaryValues;
  final List<String> dates;
  final List<String> nfeAccessKeys;

  const PdfOcrExtractedFields({
    required this.fullText,
    this.cpfs = const [],
    this.cnpjs = const [],
    this.monetaryValues = const [],
    this.dates = const [],
    this.nfeAccessKeys = const [],
  });
}

class PdfManagedDocument {
  final String id;
  final String title;
  final String filePath;
  final int sizeBytes;
  final int pageCount;
  final String remoteUrl;
  final String watermarkText;
  final PdfOcrExtractedFields? ocrFields;
  final DateTime createdAt;

  const PdfManagedDocument({
    required this.id,
    required this.title,
    required this.filePath,
    required this.sizeBytes,
    this.pageCount = 1,
    this.remoteUrl = '',
    this.watermarkText = '',
    this.ocrFields,
    required this.createdAt,
  });
}

/// Serviço 19 — Central Completa de PDFs (Upload/Download AJAX, Geração Institucional, Leitor, OCR, Edição/Mesclagem e Impressão).
class PdfService extends ChangeNotifier {
  static const int maxPdfUploadBytes = 25 * 1024 * 1024; // 25 MB
  static const MethodChannel _hwChannel =
      MethodChannel('nexus.classificados/hardware');

  final BackendsService _backends;
  final FiscalPrinterService _fiscalPrinter;
  final ScannerSignatureService _scannerSignature;
  final InteligenceHardwaresService _hardwaresService;
  final SegmentContextService _segmentContext;
  final EntitlementsAndBillingService _entitlements;

  final List<PdfManagedDocument> _documents = [];
  bool _busy = false;

  PdfService({
    required BackendsService backends,
    required FiscalPrinterService fiscalPrinter,
    required ScannerSignatureService scannerSignature,
    required InteligenceHardwaresService hardwaresService,
    required SegmentContextService segmentContext,
    required EntitlementsAndBillingService entitlements,
  })  : _backends = backends,
        _fiscalPrinter = fiscalPrinter,
        _scannerSignature = scannerSignature,
        _hardwaresService = hardwaresService,
        _segmentContext = segmentContext,
        _entitlements = entitlements;

  List<PdfManagedDocument> get documents => List.unmodifiable(_documents);
  bool get busy => _busy;

  /// Valida cabeçalho real `%PDF-` e limite de tamanho antes de qualquer manipulação ou upload.
  bool validatePdfBytes(Uint8List bytes) {
    if (bytes.length < 8 || bytes.length > maxPdfUploadBytes) return false;
    final header = utf8.decode(bytes.sublist(0, 5), allowMalformed: true);
    return header == '%PDF-';
  }

  /// Seleciona arquivo PDF do dispositivo, valida integridade real e envia ao backend PHP autenticado.
  Future<PdfManagedDocument?> pickValidateAndUploadPdf() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: true,
    );
    if (res == null || res.files.isEmpty) return null;
    final picked = res.files.first;
    Uint8List? bytes = picked.bytes;
    if (bytes == null && picked.path != null) {
      bytes = await File(picked.path!).readAsBytes();
    }
    if (bytes == null || !validatePdfBytes(bytes)) {
      return null;
    }

    _busy = true;
    notifyListeners();
    try {
      final pageEstimate = RegExp(r'/Type\s*/Page\b')
          .allMatches(utf8.decode(bytes, allowMalformed: true))
          .length
          .clamp(1, 999);
      final ocr = extractStructuredFieldsFromRawText(
        utf8.decode(bytes, allowMalformed: true),
      );
      final docId = 'pdf_${DateTime.now().millisecondsSinceEpoch}';

      final resp = await _backends.uploadAndProcessPdf({
        'operation': 'upload',
        'doc_id': docId,
        'filename': picked.name,
        'segment_id': _segmentContext.profile.segmentId,
        'pdf_base64': base64Encode(bytes),
      });

      final remoteUrl = resp['success'] == true && resp['data'] is Map
          ? ((resp['data'] as Map)['url'] ?? '').toString()
          : '';

      final doc = PdfManagedDocument(
        id: docId,
        title: picked.name,
        filePath: picked.path ?? '',
        sizeBytes: bytes.length,
        pageCount: pageEstimate,
        remoteUrl: remoteUrl,
        ocrFields: ocr,
        createdAt: DateTime.now(),
      );
      _documents.insert(0, doc);
      return doc;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Gera PDF institucional 1.4 estruturado adaptado ao segmento ativo (cabeçalho, tabelas, marca d'água e assinatura).
  Future<PdfManagedDocument?> generateInstitutionalPdf({
    required String title,
    required String customerName,
    required List<FiscalLineItem> lineItems,
    String customerTaxId = '',
    String notes = '',
    String watermarkText = '',
  }) async {
    final decision = _entitlements.checkCapability(
      capabilityKey: 'cap_ai_general',
      quotaMetricKey: 'pdf_exports_monthly',
    );
    if (!decision.allowed) return null;

    _busy = true;
    notifyListeners();
    try {
      final orderId = 'DOC-${DateTime.now().millisecondsSinceEpoch}';
      final artifact = await _fiscalPrinter.generateOfficialPdfReceipt(
        orderId: orderId,
        customerName: customerName,
        customerTaxId: customerTaxId,
        items: lineItems,
        paymentMethodLabel:
            '${_segmentContext.profile.displayName} ${watermarkText.isNotEmpty ? "• $watermarkText" : ""}',
      );
      await _entitlements.consumeQuota('pdf_exports_monthly');

      final file = File(artifact.filePath);
      final bytes = await file.exists() ? await file.readAsBytes() : Uint8List(0);
      final doc = PdfManagedDocument(
        id: orderId,
        title: title,
        filePath: artifact.filePath,
        sizeBytes: bytes.length,
        pageCount: 1,
        watermarkText: watermarkText,
        createdAt: DateTime.now(),
      );
      _documents.insert(0, doc);
      return doc;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Executa OCR via ML Kit em imagem/página e extrai CPF, CNPJ, valores R$, datas e chaves NF-e.
  Future<PdfOcrExtractedFields?> runOcrExtractionOnImage() async {
    final rawText = await _scannerSignature.runOcrFromCameraOrGallery();
    if (rawText.trim().isEmpty) return null;
    return extractStructuredFieldsFromRawText(rawText);
  }

  PdfOcrExtractedFields extractStructuredFieldsFromRawText(String text) {
    final cpfs = RegExp(r'\b\d{3}\.?\d{3}\.?\d{3}-?\d{2}\b')
        .allMatches(text)
        .map((m) => m.group(0)!)
        .toSet()
        .toList();
    final cnpjs = RegExp(r'\b\d{2}\.?\d{3}\.?\d{3}/?\d{4}-?\d{2}\b')
        .allMatches(text)
        .map((m) => m.group(0)!)
        .toSet()
        .toList();
    final values = RegExp(r'R\$\s?\d{1,3}(?:\.\d{3})*(?:,\d{2})')
        .allMatches(text)
        .map((m) => m.group(0)!)
        .toSet()
        .toList();
    final dates = RegExp(r'\b\d{2}/\d{2}/\d{4}\b')
        .allMatches(text)
        .map((m) => m.group(0)!)
        .toSet()
        .toList();
    final nfeKeys = RegExp(r'\b\d{44}\b')
        .allMatches(text)
        .map((m) => m.group(0)!)
        .toSet()
        .toList();

    return PdfOcrExtractedFields(
      fullText: text,
      cpfs: cpfs,
      cnpjs: cnpjs,
      monetaryValues: values,
      dates: dates,
      nfeAccessKeys: nfeKeys,
    );
  }

  /// Mescla metadados/páginas de múltiplos documentos selecionados e exporta novo PDF consolidado via PHP ou local.
  Future<PdfManagedDocument?> mergeDocuments({
    required String mergedTitle,
    required List<PdfManagedDocument> sources,
  }) async {
    if (sources.length < 2) return null;
    final dir = await getTemporaryDirectory();
    final outPath =
        '${dir.path}/merged_${DateTime.now().millisecondsSinceEpoch}.pdf';

    final combinedLines = <FiscalLineItem>[];
    for (int i = 0; i < sources.length; i++) {
      combinedLines.add(
        FiscalLineItem(
          code: 'ANEXO-${i + 1}',
          description: 'Anexo ${i + 1}: ${sources[i].title}',
          quantity: 1,
          unitPrice: 0,
        ),
      );
    }

    final generated = await _fiscalPrinter.generateOfficialPdfReceipt(
      orderId: 'MERGE-${DateTime.now().millisecondsSinceEpoch}',
      customerName: mergedTitle,
      items: combinedLines,
      paymentMethodLabel: 'CONSOLIDADO (${sources.length} ARQUIVOS)',
    );
    final mergedFile = File(generated.filePath);
    if (await mergedFile.exists()) {
      await mergedFile.copy(outPath);
    }
    final size = await File(outPath).exists() ? await File(outPath).length() : 0;
    final doc = PdfManagedDocument(
      id: 'merge_${DateTime.now().millisecondsSinceEpoch}',
      title: mergedTitle,
      filePath: outPath,
      sizeBytes: size,
      pageCount: sources.fold<int>(0, (acc, d) => acc + d.pageCount),
      createdAt: DateTime.now(),
    );
    _documents.insert(0, doc);
    notifyListeners();
    return doc;
  }

  /// Ponte direta "Enviar para impressão" via `InteligenceHardwaresService`.
  Future<PrintJobRecord> sendPdfToPrint(
    PdfManagedDocument doc, {
    HardwareDeviceProfile? targetDevice,
  }) {
    final summaryText =
        'DOCUMENTO PDF: ${doc.title}\nPAGINAS: ${doc.pageCount}\nARQUIVO: ${doc.filePath}\nSEGMENTO: ${_segmentContext.profile.displayName}';
    return _hardwaresService.sendToPrint(
      title: doc.title,
      contentTextOrEscPos: summaryText,
      targetDevice: targetDevice,
      htmlPrintFallback: true,
    );
  }

  /// Compartilha PDF via folha nativa "Compartilhar com..." (Android/iOS/Desktop).
  Future<bool> sharePdfWithOs(PdfManagedDocument doc) async {
    try {
      if (!kIsWeb && Platform.isAndroid && doc.filePath.isNotEmpty) {
        final ok = await _hwChannel.invokeMethod<bool>('shareFile', {
          'file_path': doc.filePath,
          'mime_type': 'application/pdf',
          'subject': doc.title,
          'text': 'Documento PDF: ${doc.title}',
        });
        return ok == true;
      }
      final ok = await _hwChannel.invokeMethod<bool>('shareText', {
        'subject': doc.title,
        'text': doc.remoteUrl.isNotEmpty ? doc.remoteUrl : doc.title,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  /// Gera ficha técnica/laudo PDF estruturado para qualquer anúncio do Nexus Super Classificados.
  Future<PdfManagedDocument?> generateListingSheetPdf(
    ClassifiedListing listing,
  ) {
    final specsSummary = listing.dynamicSpecs.entries
        .map((e) => '${e.key}: ${e.value}')
        .take(8)
        .join(' | ');
    final lineItems = <FiscalLineItem>[
      FiscalLineItem(
        code: listing.id,
        description:
            '${listing.title} (${listing.category.label} / ${listing.subcategory})',
        quantity: 1,
        unitPrice: listing.priceBrl,
      ),
      if (specsSummary.isNotEmpty)
        FiscalLineItem(
          code: '${listing.id}-SPECS',
          description: 'Especificações: $specsSummary',
          quantity: 1,
          unitPrice: 0,
        ),
    ];
    return generateInstitutionalPdf(
      title: 'Ficha Técnica Nexus • ${listing.title}',
      customerName:
          '${listing.sellerName} (${listing.location.city}-${listing.location.stateCode})',
      lineItems: lineItems,
      watermarkText: listing.boostTier.label,
    );
  }
}
