import '../matriz_module_contract.dart';

enum SplitRecipientRole {
  merchant,
  platform,
  partner,
  affiliate,
  taxReserve,
}

enum PaymentChannelKind {
  pix,
  creditCard,
  debitCard,
  walletBalance,
}

class SplitRuleSpec {
  final String recipientId;
  final String recipientName;
  final SplitRecipientRole role;
  final double percentage; // 0..100
  final double fixedFee;

  const SplitRuleSpec({
    required this.recipientId,
    required this.recipientName,
    required this.role,
    required this.percentage,
    this.fixedFee = 0.0,
  });
}

class SplitAllocationResult {
  final String recipientId;
  final String recipientName;
  final SplitRecipientRole role;
  final double amount;

  const SplitAllocationResult({
    required this.recipientId,
    required this.recipientName,
    required this.role,
    required this.amount,
  });

  Map<String, dynamic> toJson() => {
        'recipient_id': recipientId,
        'recipient_name': recipientName,
        'role': role.name,
        'amount': amount,
      };
}

class SplitPaymentCalculation {
  final double grossAmount;
  final double gatewayFee;
  final double netDistributable;
  final List<SplitAllocationResult> allocations;

  const SplitPaymentCalculation({
    required this.grossAmount,
    required this.gatewayFee,
    required this.netDistributable,
    required this.allocations,
  });
}

class PixEmvChargePayload {
  final String txId;
  final double amount;
  final String pixKey;
  final String brcodeCopiaECola;
  final String crc16;
  final DateTime createdAt;

  const PixEmvChargePayload({
    required this.txId,
    required this.amount,
    required this.pixKey,
    required this.brcodeCopiaECola,
    required this.crc16,
    required this.createdAt,
  });
}

class WebhookReconciliationRecord {
  final String eventId;
  final String txId;
  final String gateway;
  final String status; // approved | pending | refunded | chargeback
  final double settledAmount;
  final DateTime reconciledAt;

  const WebhookReconciliationRecord({
    required this.eventId,
    required this.txId,
    required this.gateway,
    required this.status,
    required this.settledAmount,
    required this.reconciledAt,
  });
}

abstract class PaymentSplitContract extends MatrizCoreModuleContract {
  List<SplitRuleSpec> get defaultRules;
  List<WebhookReconciliationRecord> get reconciliationLog;

  void setSplitRules(List<SplitRuleSpec> rules);
  SplitPaymentCalculation calculateSplit({
    required double grossAmount,
    PaymentChannelKind channel = PaymentChannelKind.pix,
    int installments = 1,
    List<SplitRuleSpec>? overrideRules,
  });
  PixEmvChargePayload generatePixCopiaECola({
    required double amount,
    String? pixKey,
    String? txId,
    String? description,
  });
  WebhookReconciliationRecord reconcileWebhookEvent({
    required String eventId,
    required String txId,
    required String gateway,
    required String status,
    required double settledAmount,
  });
}
