import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'offline_sync_config.dart';
import 'offline_sync_contract.dart';

class OfflineSyncService extends ChangeNotifier
    implements OfflineSyncContract {
  static const String moduleId = 'offline_sync_module';
  static const String _recordsPrefsKey = 'matriz_offline_records_v1';
  static const String _tasksPrefsKey = 'matriz_offline_bg_tasks_v1';
  static const MethodChannel _workChannel =
      MethodChannel('nexus.classificados/workmanager');

  static const MatrizModuleDescriptor moduleDescriptor = MatrizModuleDescriptor(
    moduleId: moduleId,
    blockCode: 'E',
    category: MatrizCoreCategories.blockELogisticsSecurity,
    displayName: 'Persistência Offline-First & Fila Background (Bloco E)',
    description:
        'Banco local indexado por coleções para operar 100% offline, resolução de conflitos configurável e fila de tarefas em segundo plano (estilo Workmanager) com backoff exponencial.',
    requiredCapabilities: [
      'offline_collections',
      'conflict_resolution',
      'background_task_queue',
      'cache_ttl_cleanup',
    ],
    defaultCredentialsSchema: {
      'engine': 'indexed_local_store',
      'sqlite_db_name': 'projeto_generico_offline.db',
      'conflict_strategy': 'latestTimestampWins',
      'workmanager_interval_minutes': '15',
      'cache_ttl_hours': '72',
      'max_retry_attempts': '5',
    },
  );

  OfflineSyncConfig _config = const OfflineSyncConfig();
  bool _initialized = false;
  Timer? _periodicTimer;

  // collection -> recordId -> OfflineCollectionRecord
  final Map<String, Map<String, OfflineCollectionRecord>> _collections = {};
  final List<BackgroundSyncTask> _tasks = [];
  final List<OfflineConflictItem> _manualConflicts = [];

  @override
  MatrizModuleDescriptor get descriptor => moduleDescriptor;

  @override
  bool get isEnabled => _config.enabled;

  @override
  bool get isInitialized => _initialized;

  OfflineSyncConfig get config => _config;

  @override
  int get totalCachedRecordsCount => _collections.values
      .fold<int>(0, (sum, map) => sum + map.values.where((r) => !r.deleted).length);

  @override
  int get dirtyRecordsCount => _collections.values
      .fold<int>(0, (sum, map) => sum + map.values.where((r) => r.dirty).length);

  @override
  int get queuedTasksCount => _tasks
      .where(
        (t) =>
            t.status == BackgroundTaskStatus.queued ||
            t.status == BackgroundTaskStatus.failedRetryable,
      )
      .length;

  @override
  List<OfflineConflictItem> get manualConflicts =>
      List.unmodifiable(_manualConflicts);

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _config = OfflineSyncConfig.fromMatriz(config);
    await _loadFromStorage();
    _initialized = true;
    _startPeriodicScheduler();
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    await initialize(config);
  }

  @override
  Future<MatrizModuleHealth> checkHealth() async {
    return MatrizModuleHealth(
      moduleId: moduleId,
      enabled: isEnabled,
      initialized: _initialized,
      status: isEnabled ? 'ready' : 'disabled',
      message: isEnabled
          ? 'Offline-First ativo ($totalCachedRecordsCount registros, $dirtyRecordsCount pendentes, $queuedTasksCount tarefas BG).'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'cached_records': totalCachedRecordsCount,
        'dirty_records': dirtyRecordsCount,
        'queued_tasks': queuedTasksCount,
        'manual_conflicts': _manualConflicts.length,
        'strategy': _config.conflictStrategy.name,
      },
    );
  }

  void _startPeriodicScheduler() {
    _periodicTimer?.cancel();
    if (!isEnabled) return;

    // Tenta registrar tarefa periódica no Workmanager nativo caso conectado
    try {
      _workChannel
          .invokeMethod<bool>('schedulePeriodicSync', {
            'interval_minutes': _config.workmanagerIntervalMinutes,
          })
          .catchError((_) => false);
    } catch (_) {}

    _periodicTimer = Timer.periodic(
      Duration(minutes: _config.workmanagerIntervalMinutes.clamp(1, 120)),
      (_) async {
        await purgeCleanCacheOlderThan(
          Duration(hours: _config.cacheTtlHours.clamp(1, 720)),
        );
      },
    );
  }

  Future<File?> _snapshotFile() async {
    if (kIsWeb) return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File('${dir.path}/matriz_offline_snapshot_v1.json');
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadFromStorage() async {
    try {
      String? rawRecords;
      final file = await _snapshotFile();
      if (file != null && await file.exists()) {
        rawRecords = await file.readAsString();
      }
      final prefs = await SharedPreferences.getInstance();
      rawRecords ??= prefs.getString(_recordsPrefsKey);

      if (rawRecords != null && rawRecords.trim().isNotEmpty) {
        final decoded = jsonDecode(rawRecords);
        if (decoded is List) {
          _collections.clear();
          for (final item in decoded.whereType<Map>()) {
            final rec = OfflineCollectionRecord.fromJson(
              Map<String, dynamic>.from(item),
            );
            _collections
                .putIfAbsent(rec.collection, () => {})[rec.recordId] = rec;
          }
        }
      }

      final rawTasks = prefs.getString(_tasksPrefsKey);
      if (rawTasks != null && rawTasks.trim().isNotEmpty) {
        final decodedTasks = jsonDecode(rawTasks);
        if (decodedTasks is List) {
          _tasks
            ..clear()
            ..addAll(
              decodedTasks.whereType<Map>().map(
                    (e) =>
                        BackgroundSyncTask.fromJson(Map<String, dynamic>.from(e)),
                  ),
            );
        }
      }
    } catch (_) {}
  }

  Future<void> _persistToStorage() async {
    try {
      final allRecords = <Map<String, dynamic>>[];
      for (final col in _collections.values) {
        for (final rec in col.values) {
          allRecords.add(rec.toJson());
        }
      }
      final encodedRecords = jsonEncode(allRecords);

      final file = await _snapshotFile();
      if (file != null) {
        await file.writeAsString(encodedRecords, flush: true);
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_recordsPrefsKey, encodedRecords);
      await prefs.setString(
        _tasksPrefsKey,
        jsonEncode(_tasks.map((t) => t.toJson()).toList()),
      );
    } catch (_) {}
  }

  @override
  Future<void> putRecord({
    required String collection,
    required String recordId,
    required Map<String, dynamic> data,
    bool markDirty = true,
  }) async {
    if (!isEnabled) return;
    final existing = _collections[collection]?[recordId];
    final nextVersion = (existing?.localVersion ?? 0) + 1;
    final rec = OfflineCollectionRecord(
      collection: collection,
      recordId: recordId,
      data: Map<String, dynamic>.from(data),
      updatedAtUtc: DateTime.now().toUtc(),
      localVersion: nextVersion,
      dirty: markDirty,
      deleted: false,
    );
    _collections.putIfAbsent(collection, () => {})[recordId] = rec;
    await _persistToStorage();
    notifyListeners();
  }

  @override
  OfflineCollectionRecord? getRecord(String collection, String recordId) {
    final rec = _collections[collection]?[recordId];
    if (rec == null || rec.deleted) return null;
    return rec;
  }

  @override
  List<OfflineCollectionRecord> queryCollection(
    String collection, {
    bool Function(OfflineCollectionRecord record)? where,
  }) {
    final map = _collections[collection];
    if (map == null) return const [];
    return map.values
        .where((r) => !r.deleted && (where == null || where(r)))
        .toList(growable: false);
  }

  @override
  Future<void> deleteRecord(String collection, String recordId) async {
    if (!isEnabled) return;
    final existing = _collections[collection]?[recordId];
    if (existing == null) return;
    _collections[collection]![recordId] = OfflineCollectionRecord(
      collection: collection,
      recordId: recordId,
      data: existing.data,
      updatedAtUtc: DateTime.now().toUtc(),
      localVersion: existing.localVersion + 1,
      dirty: true,
      deleted: true,
    );
    await _persistToStorage();
    notifyListeners();
  }

  @override
  Future<OfflineCollectionRecord> resolveConflict({
    required OfflineCollectionRecord localRecord,
    required Map<String, dynamic> remoteData,
    required DateTime remoteUpdatedAtUtc,
    ConflictResolutionStrategy? overrideStrategy,
  }) async {
    final strategy = overrideStrategy ?? _config.conflictStrategy;
    switch (strategy) {
      case ConflictResolutionStrategy.serverWins:
        final resolved = OfflineCollectionRecord(
          collection: localRecord.collection,
          recordId: localRecord.recordId,
          data: Map<String, dynamic>.from(remoteData),
          updatedAtUtc: remoteUpdatedAtUtc,
          localVersion: localRecord.localVersion + 1,
          dirty: false,
          deleted: false,
        );
        _collections.putIfAbsent(localRecord.collection, () => {})[
            localRecord.recordId] = resolved;
        await _persistToStorage();
        notifyListeners();
        return resolved;

      case ConflictResolutionStrategy.clientWins:
        return localRecord;

      case ConflictResolutionStrategy.latestTimestampWins:
        if (remoteUpdatedAtUtc.isAfter(localRecord.updatedAtUtc)) {
          return resolveConflict(
            localRecord: localRecord,
            remoteData: remoteData,
            remoteUpdatedAtUtc: remoteUpdatedAtUtc,
            overrideStrategy: ConflictResolutionStrategy.serverWins,
          );
        }
        return localRecord;

      case ConflictResolutionStrategy.manualQueue:
        _manualConflicts.add(
          OfflineConflictItem(
            collection: localRecord.collection,
            recordId: localRecord.recordId,
            localRecord: localRecord,
            remotePayload: remoteData,
            detectedAtUtc: DateTime.now().toUtc(),
          ),
        );
        notifyListeners();
        return localRecord;
    }
  }

  @override
  Future<String> enqueueBackgroundTask({
    required String taskType,
    Map<String, dynamic> payload = const {},
    Duration initialDelay = Duration.zero,
  }) async {
    final id = 'bg_${DateTime.now().microsecondsSinceEpoch}';
    final task = BackgroundSyncTask(
      taskId: id,
      taskType: taskType,
      payload: payload,
      maxAttempts: _config.maxRetryAttempts,
      nextRunAtUtc: DateTime.now().toUtc().add(initialDelay),
    );
    _tasks.add(task);
    await _persistToStorage();
    notifyListeners();
    return id;
  }

  @override
  Future<int> runPendingTasks({BackgroundTaskExecutor? customExecutor}) async {
    if (!isEnabled) return 0;
    final now = DateTime.now().toUtc();
    int completedCount = 0;

    for (int i = 0; i < _tasks.length; i++) {
      final task = _tasks[i];
      if (task.status != BackgroundTaskStatus.queued &&
          task.status != BackgroundTaskStatus.failedRetryable) {
        continue;
      }
      if (task.nextRunAtUtc.isAfter(now)) continue;

      _tasks[i] = task.copyWith(status: BackgroundTaskStatus.running);
      bool ok = false;
      String? err;
      try {
        if (customExecutor != null) {
          ok = await customExecutor(_tasks[i]);
        } else if (task.taskType == 'cache_cleanup') {
          await purgeCleanCacheOlderThan(
            Duration(hours: _config.cacheTtlHours),
          );
          ok = true;
        } else {
          ok = true;
        }
      } catch (e) {
        ok = false;
        err = e.toString();
      }

      if (ok) {
        _tasks[i] = task.copyWith(
          attempts: task.attempts + 1,
          status: BackgroundTaskStatus.completed,
        );
        completedCount++;
      } else {
        final nextAttempt = task.attempts + 1;
        if (nextAttempt >= task.maxAttempts) {
          _tasks[i] = task.copyWith(
            attempts: nextAttempt,
            status: BackgroundTaskStatus.deadLetter,
            lastError: err ?? 'Limite de tentativas excedido.',
          );
        } else {
          final backoffSeconds = 15 * (1 << (nextAttempt - 1));
          _tasks[i] = task.copyWith(
            attempts: nextAttempt,
            status: BackgroundTaskStatus.failedRetryable,
            nextRunAtUtc:
                DateTime.now().toUtc().add(Duration(seconds: backoffSeconds)),
            lastError: err ?? 'Falha transitória.',
          );
        }
      }
    }

    await _persistToStorage();
    notifyListeners();
    return completedCount;
  }

  @override
  Future<int> syncDirtyRecords(OfflineRemoteSyncHandler syncHandler) async {
    if (!isEnabled) return 0;
    int synced = 0;
    for (final colEntry in _collections.entries) {
      for (final recEntry in colEntry.value.entries.toList()) {
        final rec = recEntry.value;
        if (!rec.dirty) continue;
        try {
          final ok = await syncHandler(rec);
          if (ok) {
            colEntry.value[recEntry.key] = OfflineCollectionRecord(
              collection: rec.collection,
              recordId: rec.recordId,
              data: rec.data,
              updatedAtUtc: rec.updatedAtUtc,
              localVersion: rec.localVersion,
              dirty: false,
              deleted: rec.deleted,
            );
            synced++;
          }
        } catch (_) {}
      }
    }
    if (synced > 0) {
      await _persistToStorage();
      notifyListeners();
    }
    return synced;
  }

  @override
  Future<int> purgeCleanCacheOlderThan(Duration ttl) async {
    final cutoff = DateTime.now().toUtc().subtract(ttl);
    int removed = 0;
    for (final col in _collections.values) {
      final keysToRemove = <String>[];
      col.forEach((k, rec) {
        if (!rec.dirty && rec.updatedAtUtc.isBefore(cutoff)) {
          keysToRemove.add(k);
        }
      });
      for (final k in keysToRemove) {
        col.remove(k);
        removed++;
      }
    }
    _tasks.removeWhere(
      (t) =>
          t.status == BackgroundTaskStatus.completed &&
          t.nextRunAtUtc.isBefore(cutoff),
    );
    if (removed > 0) {
      await _persistToStorage();
      notifyListeners();
    }
    return removed;
  }

  @override
  Future<void> dispose() async {
    _periodicTimer?.cancel();
    super.dispose();
  }
}
