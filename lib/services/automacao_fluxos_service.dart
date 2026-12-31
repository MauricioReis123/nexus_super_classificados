import 'dart:async';
import 'package:flutter/foundation.dart';
import 'ponte_sincronizacao_service.dart';
import 'segment_context_service.dart';
import 'sql_service.dart';

class AutomatedFlowRule {
  final String id;
  final String title;
  final String triggerType; // 'schedule' | 'overdue_reminder' | 'queue_flush' | 'low_stock'
  final int intervalMinutes;
  final bool enabled;
  final DateTime? lastRunAt;
  final int runCount;

  const AutomatedFlowRule({
    required this.id,
    required this.title,
    required this.triggerType,
    this.intervalMinutes = 60,
    this.enabled = true,
    this.lastRunAt,
    this.runCount = 0,
  });

  AutomatedFlowRule copyWith({
    bool? enabled,
    DateTime? lastRunAt,
    int? runCount,
  }) {
    return AutomatedFlowRule(
      id: id,
      title: title,
      triggerType: triggerType,
      intervalMinutes: intervalMinutes,
      enabled: enabled ?? this.enabled,
      lastRunAt: lastRunAt ?? this.lastRunAt,
      runCount: runCount ?? this.runCount,
    );
  }
}

/// Serviço 15 — Automações, Filas, Agendamentos, Lembretes e Varreduras Recorrentes.
class AutomacaoFluxosService extends ChangeNotifier {
  final SegmentContextService _segmentContext;
  final SqlService _sqlService;

  final List<AutomatedFlowRule> _rules = [
    const AutomatedFlowRule(
      id: 'flow_offline_sync',
      title: 'Sincronização automática de fila SQL offline',
      triggerType: 'queue_flush',
      intervalMinutes: 15,
    ),
    const AutomatedFlowRule(
      id: 'flow_operational_reminder',
      title: 'Lembrete inteligente de pendências e prazos do segmento',
      triggerType: 'overdue_reminder',
      intervalMinutes: 120,
    ),
  ];

  Timer? _ticker;
  bool _running = false;

  AutomacaoFluxosService({
    required SegmentContextService segmentContext,
    required SqlService sqlService,
  })  : _segmentContext = segmentContext,
        _sqlService = sqlService;

  List<AutomatedFlowRule> get rules => List.unmodifiable(_rules);
  bool get running => _running;

  void startScheduler() {
    _ticker?.cancel();
    _ticker = Timer.periodic(
      const Duration(minutes: 5),
      (_) => runDueFlows(),
    );
  }

  Future<int> runDueFlows({bool forceAll = false}) async {
    if (_running) return 0;
    _running = true;
    notifyListeners();
    int executed = 0;
    try {
      final now = DateTime.now();
      for (int i = 0; i < _rules.length; i++) {
        final r = _rules[i];
        if (!r.enabled) continue;
        final isDue = forceAll ||
            r.lastRunAt == null ||
            now.difference(r.lastRunAt!).inMinutes >= r.intervalMinutes;
        if (!isDue) continue;

        if (r.triggerType == 'queue_flush') {
          await _sqlService.flushPendingQueue();
        } else {
          await _sqlService.upsertEntity(
            entityType: 'automation_sweep',
            entityId: '${r.id}_${now.millisecondsSinceEpoch}',
            title: '${r.title} (${_segmentContext.profile.segmentId})',
            data: {
              'trigger': r.triggerType,
              'segment_id': _segmentContext.profile.segmentId,
              'channel': PonteSincronizacaoService.channelHighPriority,
            },
          );
        }
        _rules[i] = r.copyWith(lastRunAt: now, runCount: r.runCount + 1);
        executed++;
      }
    } finally {
      _running = false;
      notifyListeners();
    }
    return executed;
  }

  void toggleRule(String ruleId, bool enabled) {
    final idx = _rules.indexWhere((r) => r.id == ruleId);
    if (idx < 0) return;
    _rules[idx] = _rules[idx].copyWith(enabled: enabled);
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
