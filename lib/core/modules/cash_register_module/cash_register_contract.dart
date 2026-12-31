import '../matriz_module_contract.dart';

enum CashShiftStatus {
  closed,
  open,
}

enum CashMovementKind {
  openingFloat,
  saleInflow,
  supply,
  bleeding,
  payableSettlement,
  receivableSettlement,
}

enum AccountEntryType {
  payable,
  receivable,
}

enum AccountEntryStatus {
  pending,
  paid,
  overdue,
}

class CashMovement {
  final String movementId;
  final String shiftId;
  final CashMovementKind kind;
  final double amount;
  final String paymentMethod;
  final String description;
  final String operatorId;
  final DateTime createdAt;

  const CashMovement({
    required this.movementId,
    required this.shiftId,
    required this.kind,
    required this.amount,
    this.paymentMethod = 'cash',
    required this.description,
    this.operatorId = 'op_local',
    required this.createdAt,
  });

  bool get isInflow =>
      kind == CashMovementKind.openingFloat ||
      kind == CashMovementKind.saleInflow ||
      kind == CashMovementKind.supply ||
      kind == CashMovementKind.receivableSettlement;

  Map<String, dynamic> toJson() => {
        'movement_id': movementId,
        'shift_id': shiftId,
        'kind': kind.name,
        'amount': amount,
        'payment_method': paymentMethod,
        'description': description,
        'operator_id': operatorId,
        'created_at': createdAt.toIso8601String(),
      };

  factory CashMovement.fromJson(Map<String, dynamic> json) => CashMovement(
        movementId: (json['movement_id'] ?? '').toString(),
        shiftId: (json['shift_id'] ?? '').toString(),
        kind: CashMovementKind.values.firstWhere(
          (k) => k.name == (json['kind'] ?? 'saleInflow').toString(),
          orElse: () => CashMovementKind.saleInflow,
        ),
        amount: (json['amount'] is num) ? (json['amount'] as num).toDouble() : 0.0,
        paymentMethod: (json['payment_method'] ?? 'cash').toString(),
        description: (json['description'] ?? '').toString(),
        operatorId: (json['operator_id'] ?? 'op_local').toString(),
        createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ?? DateTime.now(),
      );
}

class CashShift {
  final String shiftId;
  final String operatorId;
  final CashShiftStatus status;
  final double openingBalance;
  final double expectedClosingBalance;
  final double? declaredClosingBalance;
  final DateTime openedAt;
  final DateTime? closedAt;

  const CashShift({
    required this.shiftId,
    required this.operatorId,
    required this.status,
    required this.openingBalance,
    required this.expectedClosingBalance,
    this.declaredClosingBalance,
    required this.openedAt,
    this.closedAt,
  });

  double get variance =>
      declaredClosingBalance == null ? 0.0 : declaredClosingBalance! - expectedClosingBalance;

  Map<String, dynamic> toJson() => {
        'shift_id': shiftId,
        'operator_id': operatorId,
        'status': status.name,
        'opening_balance': openingBalance,
        'expected_closing_balance': expectedClosingBalance,
        if (declaredClosingBalance != null)
          'declared_closing_balance': declaredClosingBalance,
        'opened_at': openedAt.toIso8601String(),
        if (closedAt != null) 'closed_at': closedAt!.toIso8601String(),
      };

  factory CashShift.fromJson(Map<String, dynamic> json) => CashShift(
        shiftId: (json['shift_id'] ?? '').toString(),
        operatorId: (json['operator_id'] ?? 'op_local').toString(),
        status: (json['status'] ?? 'closed') == 'open'
            ? CashShiftStatus.open
            : CashShiftStatus.closed,
        openingBalance: (json['opening_balance'] is num)
            ? (json['opening_balance'] as num).toDouble()
            : 0.0,
        expectedClosingBalance: (json['expected_closing_balance'] is num)
            ? (json['expected_closing_balance'] as num).toDouble()
            : 0.0,
        declaredClosingBalance: (json['declared_closing_balance'] is num)
            ? (json['declared_closing_balance'] as num).toDouble()
            : null,
        openedAt: DateTime.tryParse((json['opened_at'] ?? '').toString()) ?? DateTime.now(),
        closedAt: json['closed_at'] != null
            ? DateTime.tryParse(json['closed_at'].toString())
            : null,
      );
}

class AccountLedgerEntry {
  final String entryId;
  final AccountEntryType type;
  final String title;
  final String category;
  final double amount;
  final DateTime dueDate;
  final AccountEntryStatus status;
  final DateTime? settledAt;

  const AccountLedgerEntry({
    required this.entryId,
    required this.type,
    required this.title,
    this.category = 'geral',
    required this.amount,
    required this.dueDate,
    this.status = AccountEntryStatus.pending,
    this.settledAt,
  });

  AccountLedgerEntry markPaid() => AccountLedgerEntry(
        entryId: entryId,
        type: type,
        title: title,
        category: category,
        amount: amount,
        dueDate: dueDate,
        status: AccountEntryStatus.paid,
        settledAt: DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'entry_id': entryId,
        'type': type.name,
        'title': title,
        'category': category,
        'amount': amount,
        'due_date': dueDate.toIso8601String(),
        'status': status.name,
        if (settledAt != null) 'settled_at': settledAt!.toIso8601String(),
      };

  factory AccountLedgerEntry.fromJson(Map<String, dynamic> json) =>
      AccountLedgerEntry(
        entryId: (json['entry_id'] ?? '').toString(),
        type: (json['type'] ?? 'payable') == 'receivable'
            ? AccountEntryType.receivable
            : AccountEntryType.payable,
        title: (json['title'] ?? '').toString(),
        category: (json['category'] ?? 'geral').toString(),
        amount: (json['amount'] is num) ? (json['amount'] as num).toDouble() : 0.0,
        dueDate: DateTime.tryParse((json['due_date'] ?? '').toString()) ?? DateTime.now(),
        status: AccountEntryStatus.values.firstWhere(
          (s) => s.name == (json['status'] ?? 'pending').toString(),
          orElse: () => AccountEntryStatus.pending,
        ),
        settledAt: json['settled_at'] != null
            ? DateTime.tryParse(json['settled_at'].toString())
            : null,
      );
}

class DreSummary {
  final DateTime periodStart;
  final DateTime periodEnd;
  final double grossRevenue;
  final double taxDeductions;
  final double netRevenue;
  final double operatingExpenses;
  final double netProfit;
  final double netMarginPercent;

  const DreSummary({
    required this.periodStart,
    required this.periodEnd,
    required this.grossRevenue,
    required this.taxDeductions,
    required this.netRevenue,
    required this.operatingExpenses,
    required this.netProfit,
    required this.netMarginPercent,
  });
}

abstract class CashRegisterContract extends MatrizCoreModuleContract {
  CashShift? get activeShift;
  List<CashShift> get shiftHistory;
  List<CashMovement> get movements;
  List<AccountLedgerEntry> get ledgerEntries;
  double get currentDrawerBalance;

  Future<CashShift> openShift({
    required String operatorId,
    required double openingFloat,
  });
  Future<CashShift?> closeShift({required double declaredClosingBalance});
  Future<CashMovement> recordMovement({
    required CashMovementKind kind,
    required double amount,
    required String description,
    String paymentMethod = 'cash',
    String operatorId = 'op_local',
  });
  Future<AccountLedgerEntry> addAccountEntry(AccountLedgerEntry entry);
  Future<AccountLedgerEntry?> settleAccountEntry(String entryId);
  DreSummary generateDre({DateTime? from, DateTime? to, double estimatedTaxRatePct = 6.0});
}
