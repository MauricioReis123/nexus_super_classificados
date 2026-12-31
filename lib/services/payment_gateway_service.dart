import 'package:flutter/foundation.dart';
import '../config/omni_integration_contracts.dart';
import '../core/modules/fiscal_printer_module/fiscal_printer_contract.dart';
import '../core/modules/fiscal_printer_module/fiscal_printer_service.dart';
import '../core/modules/payment_split_module/payment_split_contract.dart';
import '../core/modules/payment_split_module/payment_split_service.dart';
import 'backends_service.dart';
import 'segment_context_service.dart';
import 'seguranca_acesso_service.dart';

class PaymentTransactionReceipt {
  final String transactionId;
  final String method; // 'pix' | 'credit_card' | 'debit_card' | 'boleto' | 'subscription'
  final double grossAmount;
  final double netAmount;
  final String currencyCode;
  final String status;
  final String pixCopyPaste;
  final String checkoutUrl;
  final String receiptPdfPath;
  final List<SplitAllocationResult> splits;

  const PaymentTransactionReceipt({
    required this.transactionId,
    required this.method,
    required this.grossAmount,
    required this.netAmount,
    required this.currencyCode,
    required this.status,
    this.pixCopyPaste = '',
    this.checkoutUrl = '',
    this.receiptPdfPath = '',
    this.splits = const [],
  });
}

/// Serviço 03 — Pagamentos, Assinaturas, Splits, Webhooks & Recibos Multi-Segmento.
/// Integra `PaymentSplitService`, `FiscalPrinterService` e Backend PHP seguro (`class-omni-gateways-pro`).
class PaymentGatewayService extends ChangeNotifier {
  final BackendsService _backends;
  final PaymentSplitService _splitService;
  final FiscalPrinterService _fiscalPrinter;
  final SegmentContextService _segmentContext;
  final SegurancaAcessoService _security;

  final List<PaymentTransactionReceipt> _history = [];
  bool _processing = false;

  PaymentGatewayService({
    required BackendsService backends,
    required PaymentSplitService splitService,
    required FiscalPrinterService fiscalPrinter,
    required SegmentContextService segmentContext,
    required SegurancaAcessoService security,
  })  : _backends = backends,
        _splitService = splitService,
        _fiscalPrinter = fiscalPrinter,
        _segmentContext = segmentContext,
        _security = security;

  List<PaymentTransactionReceipt> get history => List.unmodifiable(_history);
  bool get processing => _processing;

  /// Gera cobrança PIX segura no backend PHP com cálculo local de split e fallback EMV CRC-16.
  Future<PaymentTransactionReceipt> createPixCharge({
    required double amount,
    required String description,
    String customerId = '',
    List<SplitRuleSpec>? customRules,
  }) async {
    _processing = true;
    notifyListeners();
    try {
      final splitCalc = _splitService.calculateSplit(
        grossAmount: amount,
        channel: PaymentChannelKind.pix,
        overrideRules: customRules,
      );

      final resp = await _backends.executeRouter(
        method: OmniBackendMethods.walletGeneratePixCharge,
        arguments: {
          'amount': amount,
          'description': description,
          'customer_id': customerId,
          'segment_id': _segmentContext.profile.segmentId,
          'user_id': _security.currentUserId,
        },
      );

      final data = resp['data'] is Map
          ? Map<String, dynamic>.from(resp['data'] as Map)
          : const <String, dynamic>{};

      final emvFallback = _splitService.generatePixCopiaECola(
        amount: amount,
        txId: 'NXS${DateTime.now().millisecondsSinceEpoch % 1000000}',
        description: description,
      );

      final txId = (data['transaction_id'] ??
              data['payment_id'] ??
              'pix_${DateTime.now().millisecondsSinceEpoch}')
          .toString();
      final pixCode =
          (data['qr_code'] ?? data['pix_copy_paste'] ?? emvFallback.brcodeCopiaECola)
              .toString();

      final receipt = PaymentTransactionReceipt(
        transactionId: txId,
        method: 'pix',
        grossAmount: amount,
        netAmount: splitCalc.netDistributable,
        currencyCode: _segmentContext.profile.currencyCode,
        status: resp['success'] == true ? 'pending_pix' : 'offline_emv_ready',
        pixCopyPaste: pixCode,
        checkoutUrl: (data['ticket_url'] ?? data['checkout_url'] ?? '').toString(),
        splits: splitCalc.allocations,
      );
      _history.insert(0, receipt);
      return receipt;
    } finally {
      _processing = false;
      notifyListeners();
    }
  }

  /// Gera comprovante PDF 1.4 oficial de transação financeira via FiscalPrinterService.
  Future<FiscalDocumentArtifact> generateTransactionReceiptPdf({
    required PaymentTransactionReceipt receipt,
    required String customerName,
    String customerTaxId = '',
    List<FiscalLineItem> items = const [],
  }) async {
    return _fiscalPrinter.generateOfficialPdfReceipt(
      orderId: receipt.transactionId,
      customerName: customerName,
      customerTaxId: customerTaxId,
      items: items.isNotEmpty
          ? items
          : [
              FiscalLineItem(
                code: receipt.transactionId,
                description:
                    'Pagamento (${receipt.method.toUpperCase()}) • ${_segmentContext.profile.displayName}',
                quantity: 1,
                unitPrice: receipt.grossAmount,
              ),
            ],
      paymentMethodLabel: receipt.method.toUpperCase(),
    );
  }
}
