import 'dart:typed_data';
import '../matriz_module_contract.dart';

enum FiscalDocumentType {
  nfce,
  nfe,
  nfse,
  receiptNonFiscal,
}

enum PrinterTransportType {
  networkTcp,
  bluetoothBridge,
  usbBridge,
}

enum ThermalPaperWidth {
  mm58(32),
  mm80(48);

  final int columns;
  const ThermalPaperWidth(this.columns);
}

enum TaxRegimeType {
  mei,
  simplesNacional,
  lucroPresumido,
  lucroReal,
}

class FiscalLineItem {
  final String code;
  final String description;
  final double quantity;
  final double unitPrice;
  final String ncmOrServiceCode;
  final String cfop;

  const FiscalLineItem({
    required this.code,
    required this.description,
    this.quantity = 1.0,
    required this.unitPrice,
    this.ncmOrServiceCode = '00000000',
    this.cfop = '5102',
  });

  double get subtotal => quantity * unitPrice;
}

class FiscalReceiptRequest {
  final String documentNumber;
  final FiscalDocumentType docType;
  final String customerName;
  final String customerDocument;
  final List<FiscalLineItem> items;
  final double discountAmount;
  final String paymentMethodLabel;
  final String? qrPayloadUrl;

  const FiscalReceiptRequest({
    required this.documentNumber,
    this.docType = FiscalDocumentType.receiptNonFiscal,
    this.customerName = 'Consumidor Final',
    this.customerDocument = '',
    required this.items,
    this.discountAmount = 0.0,
    this.paymentMethodLabel = 'PIX',
    this.qrPayloadUrl,
  });

  double get grossTotal => items.fold(0.0, (a, b) => a + b.subtotal);
  double get netTotal => (grossTotal - discountAmount).clamp(0.0, grossTotal);
}

class TaxBreakdown {
  final TaxRegimeType regime;
  final double baseAmount;
  final double icmsValue;
  final double issValue;
  final double pisCofinsValue;
  final double totalTaxEstimated;

  const TaxBreakdown({
    required this.regime,
    required this.baseAmount,
    required this.icmsValue,
    required this.issValue,
    required this.pisCofinsValue,
    required this.totalTaxEstimated,
  });
}

class FiscalEmissionResult {
  final bool authorized;
  final FiscalDocumentType docType;
  final String accessKey;
  final String protocol;
  final String xmlPayload;
  final String message;

  const FiscalEmissionResult({
    required this.authorized,
    required this.docType,
    required this.accessKey,
    required this.protocol,
    required this.xmlPayload,
    required this.message,
  });
}

class FiscalDocumentArtifact {
  final String documentNumber;
  final String filePath;
  final Uint8List pdfBytes;
  final DateTime generatedAt;

  const FiscalDocumentArtifact({
    required this.documentNumber,
    required this.filePath,
    required this.pdfBytes,
    required this.generatedAt,
  });
}

abstract class FiscalPrinterContract extends MatrizCoreModuleContract {
  TaxBreakdown calculateTaxes(double amount, {bool isService = false});
  Uint8List generateReceiptPdfBytes(FiscalReceiptRequest request);
  Future<String?> saveReceiptPdfFile(FiscalReceiptRequest request);
  Future<FiscalEmissionResult> emitFiscalDocument(FiscalReceiptRequest request);
  Uint8List buildEscPosReceiptBytes(
    FiscalReceiptRequest request, {
    ThermalPaperWidth paperWidth = ThermalPaperWidth.mm80,
  });
  Future<bool> printEscPos(
    FiscalReceiptRequest request, {
    PrinterTransportType transport = PrinterTransportType.networkTcp,
    String? hostIp,
    int? port,
    ThermalPaperWidth paperWidth = ThermalPaperWidth.mm80,
  });
}
