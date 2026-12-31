import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'cash_register_config.dart';
import 'cash_register_contract.dart';

/// Motor de Caixa Operacional & Financeiro Gerencial (Bloco D):
/// Abertura/fechamento de turno cego, sangria, suprimento, fluxo diário/mensal,
/// contas a pagar/receber e DRE simplificada.
class CashRegisterService extends ChangeNotifier implements CashRegisterContract {
  static const String _storageKey = 'matriz_cash_register_state_v1';

  static const MatrizModuleDescriptor _descriptor = MatrizModuleDescriptor(
    moduleId: 'cash_register_module',
    blockCode: 'D',
    category: MatrizCoreCategories.blockDFinanceFiscal,
    displayName: 'Caixa Avançado, Fluxo, Contas Pagar/Receber & DRE (Bloco D)',
    description:
        'Abertura e fechamento de turno, sangria, suprimento, contas a pagar/receber e DRE automática.',
    requiredCapabilities: [
      'shift_open_close',
      'bleeding_supply',
      'accounts_payable_receivable',
      'dre_report',
    ],
    defaultCredentialsSchema: {
      'default_currency': 'BRL',
      'require_blind_close': 'true',
      'max_bleeding_alert_amount': '1000.0',
      'default_tax_rate_pct': '6.0',
    },
  );

  CashRegisterConfig _cfg = const CashRegisterConfig();
  bool _initialized = false;
  CashShift? _activeShift;
  final List<CashShift> _shiftHistory = [];
  final List<CashMovement> _movements = [];
  final List<AccountLedgerEntry> _ledgerEntries = [];

  @override
  MatrizModuleDescriptor get descriptor => _descriptor;

  @override
  bool get isEnabled => _cfg.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  CashShift? get activeShift => _activeShift;

  @override
  List<CashShift> get shiftHistory => List.unmodifiable(_shiftHistory);

  @override
  List<CashMovement> get movements => List.unmodifiable(_movements);

  @override
  List<AccountLedgerEntry> get ledgerEntries => List.unmodifiable(_ledgerEntries);

  String get defaultCurrency => _cfg.defaultCurrency;

  @override
  double get currentDrawerBalance {
    if (_activeShift == null) return 0.0;
    return _activeShift!.expectedClosingBalance;
  }

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _cfg = CashRegisterConfig.fromMatriz(config);
    await _loadState();
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    _cfg = CashRegisterConfig.fromMatriz(config);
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
          ? 'Caixa ${_activeShift != null ? "ABERTO" : "FECHADO"} • Saldo ${_cfg.defaultCurrency} ${currentDrawerBalance.toStringAsFixed(2)}'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'shift_open': _activeShift != null,
        'drawer_balance': currentDrawerBalance,
        'movements_count': _movements.length,
        'ledger_count': _ledgerEntries.length,
      },
    );
  }

  @override
  Future<CashShift> openShift({
    required String operatorId,
    required double openingFloat,
  }) async {
    if (_activeShift != null && _activeShift!.status == CashShiftStatus.open) {
      return _activeShift!;
    }
    final shift = CashShift(
      shiftId: 'sh_${DateTime.now().millisecondsSinceEpoch}',
      operatorId: operatorId,
      status: CashShiftStatus.open,
      openingBalance: openingFloat,
      expectedClosingBalance: openingFloat,
      openedAt: DateTime.now(),
    );
    _activeShift = shift;
    _movements.insert(
      0,
      CashMovement(
        movementId: 'mov_${DateTime.now().microsecondsSinceEpoch}',
        shiftId: shift.shiftId,
        kind: CashMovementKind.openingFloat,
        amount: openingFloat,
        description: 'Fundo de troco inicial',
        operatorId: operatorId,
        createdAt: DateTime.now(),
      ),
    );
    await _saveState();
    notifyListeners();
    return shift;
  }

  @override
  Future<CashShift?> closeShift({required double declaredClosingBalance}) async {
    if (_activeShift == null) return null;
    final closed = CashShift(
      shiftId: _activeShift!.shiftId,
      operatorId: _activeShift!.operatorId,
      status: CashShiftStatus.closed,
      openingBalance: _activeShift!.openingBalance,
      expectedClosingBalance: _activeShift!.expectedClosingBalance,
      declaredClosingBalance: declaredClosingBalance,
      openedAt: _activeShift!.openedAt,
      closedAt: DateTime.now(),
    );
    _shiftHistory.insert(0, closed);
    if (_shiftHistory.length > 60) _shiftHistory.removeLast();
    _activeShift = null;
    await _saveState();
    notifyListeners();
    return closed;
  }

  @override
  Future<CashMovement> recordMovement({
    required CashMovementKind kind,
    required double amount,
    required String description,
    String paymentMethod = 'cash',
    String operatorId = 'op_local',
  }) async {
    if (_activeShift == null) {
      await openShift(operatorId: operatorId, openingFloat: 0.0);
    }
    final safeAmount = amount.abs();
    final mov = CashMovement(
      movementId: 'mov_${DateTime.now().microsecondsSinceEpoch}',
      shiftId: _activeShift!.shiftId,
      kind: kind,
      amount: safeAmount,
      paymentMethod: paymentMethod,
      description: description,
      operatorId: operatorId,
      createdAt: DateTime.now(),
    );
    _movements.insert(0, mov);
    if (_movements.length > 300) _movements.removeLast();

    final delta = mov.isInflow ? safeAmount : -safeAmount;
    _activeShift = CashShift(
      shiftId: _activeShift!.shiftId,
      operatorId: _activeShift!.operatorId,
      status: CashShiftStatus.open,
      openingBalance: _activeShift!.openingBalance,
      expectedClosingBalance: _activeShift!.expectedClosingBalance + delta,
      openedAt: _activeShift!.openedAt,
    );
    await _saveState();
    notifyListeners();
    return mov;
  }

  @override
  Future<AccountLedgerEntry> addAccountEntry(AccountLedgerEntry entry) async {
    _ledgerEntries.insert(0, entry);
    await _saveState();
    notifyListeners();
    return entry;
  }

  @override
  Future<AccountLedgerEntry?> settleAccountEntry(String entryId) async {
    final idx = _ledgerEntries.indexWhere((e) => e.entryId == entryId);
    if (idx < 0) return null;
    final settled = _ledgerEntries[idx].markPaid();
    _ledgerEntries[idx] = settled;
    await recordMovement(
      kind: settled.type == AccountEntryType.receivable
          ? CashMovementKind.receivableSettlement
          : CashMovementKind.payableSettlement,
      amount: settled.amount,
      description: 'Baixa: ${settled.title}',
    );
    return settled;
  }

  Map<String, double> dailyCashflowSummary(DateTime day) {
    double inflows = 0.0;
    double outflows = 0.0;
    for (final m in _movements) {
      if (m.createdAt.year == day.year &&
          m.createdAt.month == day.month &&
          m.createdAt.day == day.day) {
        if (m.isInflow) {
          inflows += m.amount;
        } else {
          outflows += m.amount;
        }
      }
    }
    return {
      'inflows': inflows,
      'outflows': outflows,
      'net': inflows - outflows,
    };
  }

  @override
  DreSummary generateDre({
    DateTime? from,
    DateTime? to,
    double? estimatedTaxRatePct,
  }) {
    final start = from ?? DateTime.now().subtract(const Duration(days: 30));
    final end = to ?? DateTime.now();
    final taxRate = estimatedTaxRatePct ?? _cfg.defaultTaxRatePct;

    double gross = 0.0;
    double expenses = 0.0;
    for (final m in _movements) {
      if (m.createdAt.isBefore(start) || m.createdAt.isAfter(end)) continue;
      if (m.kind == CashMovementKind.saleInflow ||
          m.kind == CashMovementKind.receivableSettlement) {
        gross += m.amount;
      } else if (m.kind == CashMovementKind.payableSettlement ||
          m.kind == CashMovementKind.bleeding) {
        expenses += m.amount;
      }
    }
    final taxes = gross * (taxRate / 100.0);
    final netRev = gross - taxes;
    final profit = netRev - expenses;
    final margin = gross > 0 ? (profit / gross) * 100.0 : 0.0;

    return DreSummary(
      periodStart: start,
      periodEnd: end,
      grossRevenue: gross,
      taxDeductions: taxes,
      netRevenue: netRev,
      operatingExpenses: expenses,
      netProfit: profit,
      netMarginPercent: margin,
    );
  }

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final j = jsonDecode(raw) as Map;
      if (j['active_shift'] is Map) {
        _activeShift = CashShift.fromJson(Map<String, dynamic>.from(j['active_shift'] as Map));
      }
      if (j['shifts'] is List) {
        _shiftHistory
          ..clear()
          ..addAll((j['shifts'] as List)
              .whereType<Map>()
              .map((m) => CashShift.fromJson(Map<String, dynamic>.from(m))));
      }
      if (j['movements'] is List) {
        _movements
          ..clear()
          ..addAll((j['movements'] as List)
              .whereType<Map>()
              .map((m) => CashMovement.fromJson(Map<String, dynamic>.from(m))));
      }
      if (j['ledger'] is List) {
        _ledgerEntries
          ..clear()
          ..addAll((j['ledger'] as List)
              .whereType<Map>()
              .map((m) => AccountLedgerEntry.fromJson(Map<String, dynamic>.from(m))));
      }
    } catch (_) {}
  }

  Future<void> _saveState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode({
          'active_shift': _activeShift?.toJson(),
          'shifts': _shiftHistory.map((s) => s.toJson()).toList(),
          'movements': _movements.map((m) => m.toJson()).toList(),
          'ledger': _ledgerEntries.map((l) => l.toJson()).toList(),
        }),
      );
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    super.dispose();
  }
}
