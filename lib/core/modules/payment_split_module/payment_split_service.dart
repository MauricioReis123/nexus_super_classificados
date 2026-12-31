import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'payment_split_config.dart';
import 'payment_split_contract.dart';

/// Motor Completo de Split Multi-Recebedor, PIX EMV Copia e Cola (CRC-16),
/// Cartão Crédito/Débito e Conciliação Idempotente de Webhooks (Bloco D).
class PaymentSplitService extends ChangeNotifier implements PaymentSplitContract {
  static const MatrizModuleDescriptor _descriptor = MatrizModuleDescriptor(
    moduleId: 'payment_split_module',
    blockCode: 'D',
    category: MatrizCoreCategories.blockDFinanceFiscal,
    displayName: 'Split Multi-Recebedor, PIX EMV & Conciliação (Bloco D)',
    description:
        'Divisão exata de repasses multi-recebedor, geração PIX EMV Copia e Cola (CRC-16) e conciliação.',
    requiredCapabilities: [
      'multi_recipient_split',
      'pix_emv_crc16',
      'card_installments',
      'webhook_reconciliation',
    ],
    defaultCredentialsSchema: {
      'default_platform_fee_pct': '8.0',
      'default_partner_pct': '12.0',
      'pix_fee_pct': '0.99',
      'credit_card_base_pct': '3.49',
      'debit_card_pct': '1.69',
      'default_pix_key': '',
      'merchant_name': 'PROJETO MATRIZ',
      'merchant_city': 'SAO PAULO',
    },
  );

  PaymentSplitConfig _cfg = const PaymentSplitConfig();
  bool _initialized = false;
  List<SplitRuleSpec> _rules = const [];
  final List<WebhookReconciliationRecord> _reconciliationLog = [];
  final Set<String> _processedEventIds = {};

  @override
  MatrizModuleDescriptor get descriptor => _descriptor;

  @override
  bool get isEnabled => _cfg.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  List<SplitRuleSpec> get defaultRules => List.unmodifiable(_rules);

  @override
  List<WebhookReconciliationRecord> get reconciliationLog =>
      List.unmodifiable(_reconciliationLog);

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _cfg = PaymentSplitConfig.fromMatriz(config);
    _rebuildDefaultRules();
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    _cfg = PaymentSplitConfig.fromMatriz(config);
    _rebuildDefaultRules();
    notifyListeners();
  }

  void _rebuildDefaultRules() {
    final plat = _cfg.defaultPlatformFeePct.clamp(0.0, 90.0);
    final part = _cfg.defaultPartnerPct.clamp(0.0, 90.0 - plat);
    final merch = (100.0 - plat - part).clamp(0.0, 100.0);
    _rules = [
      SplitRuleSpec(
        recipientId: 'rec_platform',
        recipientName: 'Plataforma Matriz',
        role: SplitRecipientRole.platform,
        percentage: plat,
      ),
      if (part > 0)
        SplitRuleSpec(
          recipientId: 'rec_partner',
          recipientName: 'Parceiro / Operador',
          role: SplitRecipientRole.partner,
          percentage: part,
        ),
      SplitRuleSpec(
        recipientId: 'rec_merchant',
        recipientName: 'Estabelecimento / Principal',
        role: SplitRecipientRole.merchant,
        percentage: merch,
      ),
    ];
  }

  @override
  Future<MatrizModuleHealth> checkHealth() async {
    return MatrizModuleHealth(
      moduleId: _descriptor.moduleId,
      enabled: isEnabled,
      initialized: _initialized,
      status: !isEnabled ? 'disabled' : 'ready',
      message: isEnabled
          ? '${_rules.length} regra(s) de split • ${_reconciliationLog.length} conciliação(ões)'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'rules_count': _rules.length,
        'reconciled_events': _reconciliationLog.length,
      },
    );
  }

  @override
  void setSplitRules(List<SplitRuleSpec> rules) {
    _rules = List<SplitRuleSpec>.from(rules);
    notifyListeners();
  }

  double _round2(double v) => (v * 100).roundToDouble() / 100.0;

  @override
  SplitPaymentCalculation calculateSplit({
    required double grossAmount,
    PaymentChannelKind channel = PaymentChannelKind.pix,
    int installments = 1,
    List<SplitRuleSpec>? overrideRules,
  }) {
    final safeGross = _round2(grossAmount.clamp(0.0, 10000000.0));
    final feePct = switch (channel) {
      PaymentChannelKind.pix => _cfg.pixFeePct,
      PaymentChannelKind.debitCard => _cfg.debitCardPct,
      PaymentChannelKind.creditCard =>
        _cfg.creditCardBasePct + ((installments - 1).clamp(0, 11) * 1.15),
      PaymentChannelKind.walletBalance => 0.0,
    };
    final gatewayFee = _round2(safeGross * (feePct / 100.0));
    final netDist = _round2((safeGross - gatewayFee).clamp(0.0, safeGross));

    final activeRules = (overrideRules != null && overrideRules.isNotEmpty)
        ? overrideRules
        : _rules;
    if (activeRules.isEmpty) {
      return SplitPaymentCalculation(
        grossAmount: safeGross,
        gatewayFee: gatewayFee,
        netDistributable: netDist,
        allocations: [
          SplitAllocationResult(
            recipientId: 'rec_merchant',
            recipientName: 'Principal',
            role: SplitRecipientRole.merchant,
            amount: netDist,
          ),
        ],
      );
    }

    final allocations = <SplitAllocationResult>[];
    double allocatedSum = 0.0;
    for (int i = 0; i < activeRules.length; i++) {
      final r = activeRules[i];
      final double amt;
      if (i == activeRules.length - 1) {
        // Garante soma exata sem diferença de centavos
        amt = _round2((netDist - allocatedSum).clamp(0.0, netDist));
      } else {
        amt = _round2((netDist * (r.percentage / 100.0)) + r.fixedFee);
        allocatedSum = _round2(allocatedSum + amt);
      }
      allocations.add(SplitAllocationResult(
        recipientId: r.recipientId,
        recipientName: r.recipientName,
        role: r.role,
        amount: amt,
      ));
    }

    return SplitPaymentCalculation(
      grossAmount: safeGross,
      gatewayFee: gatewayFee,
      netDistributable: netDist,
      allocations: allocations,
    );
  }

  /// Gera Payload padrão EMVCo BR Code (PIX Copia e Cola) com CRC-16/CCITT-FALSE.
  @override
  PixEmvChargePayload generatePixCopiaECola({
    required double amount,
    String? pixKey,
    String? txId,
    String? description,
  }) {
    final key = (pixKey ?? _cfg.defaultPixKey).trim().isNotEmpty
        ? (pixKey ?? _cfg.defaultPixKey).trim()
        : 'chave-pix@projetomatriz.local';
    final cleanTx = (txId ?? 'MP${DateTime.now().millisecondsSinceEpoch % 10000000}')
        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
        .padRight(3, '0');
    final amtStr = amount.toStringAsFixed(2);

    String tlv(String id, String val) =>
        '$id${val.length.toString().padLeft(2, '0')}$val';

    final mai = tlv('00', 'br.gov.bcb.pix') +
        tlv('01', key) +
        ((description != null && description.trim().isNotEmpty)
            ? tlv('02', description.trim().substring(0, description.trim().length.clamp(0, 40)))
            : '');

    final merchName = _cfg.merchantName
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9 ]'), '')
        .trim();
    final safeName = merchName.isEmpty
        ? 'MATRIZ'
        : merchName.substring(0, merchName.length.clamp(1, 25));

    final merchCity = _cfg.merchantCity
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9 ]'), '')
        .trim();
    final safeCity = merchCity.isEmpty
        ? 'SAO PAULO'
        : merchCity.substring(0, merchCity.length.clamp(1, 15));

    final addData = tlv('05', cleanTx.substring(0, cleanTx.length.clamp(1, 25)));

    final partial = tlv('00', '01') +
        tlv('26', mai) +
        tlv('52', '0000') +
        tlv('53', '986') +
        (amount > 0 ? tlv('54', amtStr) : '') +
        tlv('58', 'BR') +
        tlv('59', safeName) +
        tlv('60', safeCity) +
        tlv('62', addData) +
        '6304';

    final crc = _crc16CcittFalse(utf8.encode(partial));
    final brcode = '$partial$crc';

    return PixEmvChargePayload(
      txId: cleanTx,
      amount: amount,
      pixKey: key,
      brcodeCopiaECola: brcode,
      crc16: crc,
      createdAt: DateTime.now(),
    );
  }

  String _crc16CcittFalse(List<int> bytes) {
    int crc = 0xFFFF;
    for (final b in bytes) {
      crc ^= (b & 0xFF) << 8;
      for (int i = 0; i < 8; i++) {
        if ((crc & 0x8000) != 0) {
          crc = ((crc << 1) ^ 0x1021) & 0xFFFF;
        } else {
          crc = (crc << 1) & 0xFFFF;
        }
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }

  @override
  WebhookReconciliationRecord reconcileWebhookEvent({
    required String eventId,
    required String txId,
    required String gateway,
    required String status,
    required double settledAmount,
  }) {
    if (_processedEventIds.contains(eventId)) {
      return _reconciliationLog.firstWhere((e) => e.eventId == eventId);
    }
    final rec = WebhookReconciliationRecord(
      eventId: eventId,
      txId: txId,
      gateway: gateway,
      status: status,
      settledAmount: settledAmount,
      reconciledAt: DateTime.now(),
    );
    _processedEventIds.add(eventId);
    _reconciliationLog.insert(0, rec);
    if (_reconciliationLog.length > 100) _reconciliationLog.removeLast();
    notifyListeners();
    return rec;
  }

  @override
  Future<void> dispose() async {
    super.dispose();
  }
}
