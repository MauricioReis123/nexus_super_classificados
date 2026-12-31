import 'package:flutter/foundation.dart';
import '../config/omni_integration_contracts.dart';
import '../core/modules/offline_sync_module/offline_sync_contract.dart';
import '../core/modules/offline_sync_module/offline_sync_service.dart';
import 'backends_service.dart';

/// Serviço 10 — Camada unificada SQL Remoto + Offline-First Local.
/// Integra `OfflineSyncService` (Bloco E) com os endpoints PDO do backend PHP sem duplicar persistência.
class SqlService extends ChangeNotifier {
  final OfflineSyncService _offlineSync;
  final BackendsService _backends;

  bool _isSyncing = false;
  DateTime? _lastSyncAt;
  String? _lastError;

  SqlService({
    required OfflineSyncService offlineSync,
    required BackendsService backends,
  })  : _offlineSync = offlineSync,
        _backends = backends;

  bool get isSyncing => _isSyncing;
  DateTime? get lastSyncAt => _lastSyncAt;
  String? get lastError => _lastError;
  int get pendingDirtyCount => _offlineSync.dirtyRecordsCount;
  int get totalCachedCount => _offlineSync.totalCachedRecordsCount;

  /// Salva localmente com segurança imediata e sincroniza com MySQL via PHP `omni_global_router`.
  Future<Map<String, dynamic>> upsertEntity({
    required String entityType,
    required String entityId,
    required String title,
    required Map<String, dynamic> data,
    String status = 'ativo',
    String ownerUserId = '',
    String segmentId = '',
  }) async {
    final now = DateTime.now();
    await _offlineSync.putRecord(
      collection: entityType,
      recordId: entityId,
      data: {
        'entity_id': entityId,
        'entity_type': entityType,
        'title': title,
        'status': status,
        'owner_user_id': ownerUserId,
        'segment_id': segmentId,
        ...data,
      },
      markDirty: true,
    );

    final resp = await _backends.executeRouter(
      method: MatrizBackendMethods.matrizUpsertEntity,
      arguments: {
        'entity_type': entityType,
        'entity_id': entityId,
        'title': title,
        'status': status,
        'owner_user_id': ownerUserId,
        'segment_id': segmentId,
        'payload': data,
      },
    );

    if (resp['success'] == true) {
      await _offlineSync.putRecord(
        collection: entityType,
        recordId: entityId,
        data: {
          'entity_id': entityId,
          'entity_type': entityType,
          'title': title,
          'status': status,
          'owner_user_id': ownerUserId,
          'segment_id': segmentId,
          ...data,
        },
        markDirty: false,
      );
      _lastSyncAt = now;
      _lastError = null;
    } else {
      await _offlineSync.enqueueBackgroundTask(
        taskType: 'sql_upsert_entity',
        payload: {
          'entity_type': entityType,
          'entity_id': entityId,
          'title': title,
          'status': status,
          'owner_user_id': ownerUserId,
          'segment_id': segmentId,
          'payload': data,
        },
      );
      _lastError = (resp['error'] ?? 'Salvo offline para sincronização posterior.').toString();
    }
    notifyListeners();
    return resp;
  }

  /// Lista registros remotos com fallback instantâneo para o cache local indexado offline.
  Future<List<Map<String, dynamic>>> listEntities({
    required String entityType,
    String? status,
  }) async {
    final resp = await _backends.executeRouter(
      method: MatrizBackendMethods.matrizListEntities,
      arguments: {
        'entity_type': entityType,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );

    if (resp['success'] == true &&
        resp['data'] is Map &&
        (resp['data'] as Map)['entities'] is List) {
      final list = ((resp['data'] as Map)['entities'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      for (final item in list) {
        final id = (item['entity_id'] ?? item['id'] ?? '').toString();
        if (id.isNotEmpty) {
          await _offlineSync.putRecord(
            collection: entityType,
            recordId: id,
            data: item,
            markDirty: false,
          );
        }
      }
      _lastSyncAt = DateTime.now();
      return list;
    }

    final local = _offlineSync.queryCollection(entityType);
    return local
        .where((r) => status == null || status.isEmpty || r.data['status'] == status)
        .map((r) => Map<String, dynamic>.from(r.data))
        .toList();
  }

  Future<Map<String, dynamic>> transitionWorkflow({
    required String workflowId,
    required String entityType,
    required String entityId,
    required String targetState,
    String notes = '',
  }) {
    return _backends.executeRouter(
      method: MatrizBackendMethods.matrizWorkflowTransition,
      arguments: {
        'workflow_id': workflowId,
        'entity_type': entityType,
        'entity_id': entityId,
        'target_state': targetState,
        'notes': notes,
      },
    );
  }

  Future<int> flushPendingQueue() async {
    if (_isSyncing) return 0;
    _isSyncing = true;
    notifyListeners();
    int flushed = 0;
    try {
      flushed += await _offlineSync.syncDirtyRecords(
        (OfflineCollectionRecord rec) async {
          final resp = await _backends.executeRouter(
            method: MatrizBackendMethods.matrizUpsertEntity,
            arguments: {
              'entity_type': rec.collection,
              'entity_id': rec.recordId,
              'title': (rec.data['title'] ?? rec.recordId).toString(),
              'status': (rec.data['status'] ?? 'ativo').toString(),
              'payload': rec.data,
            },
          );
          return resp['success'] == true;
        },
      );
      await _offlineSync.runPendingTasks(
        customExecutor: (BackgroundSyncTask task) async {
          if (task.taskType == 'sql_upsert_entity') {
            final resp = await _backends.executeRouter(
              method: MatrizBackendMethods.matrizUpsertEntity,
              arguments: task.payload,
            );
            return resp['success'] == true;
          }
          return true;
        },
      );
      _lastSyncAt = DateTime.now();
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
    return flushed;
  }
}
