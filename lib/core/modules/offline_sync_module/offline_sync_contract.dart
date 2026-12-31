import '../matriz_module_contract.dart';

enum ConflictResolutionStrategy {
  serverWins,
  clientWins,
  latestTimestampWins,
  manualQueue,
}

enum BackgroundTaskStatus {
  queued,
  running,
  completed,
  failedRetryable,
  deadLetter,
}

class OfflineCollectionRecord {
  final String collection;
  final String recordId;
  final Map<String, dynamic> data;
  final DateTime updatedAtUtc;
  final int localVersion;
  final bool dirty;
  final bool deleted;

  const OfflineCollectionRecord({
    required this.collection,
    required this.recordId,
    required this.data,
    required this.updatedAtUtc,
    this.localVersion = 1,
    this.dirty = true,
    this.deleted = false,
  });

  Map<String, dynamic> toJson() => {
        'collection': collection,
        'record_id': recordId,
        'data': data,
        'updated_at_utc': updatedAtUtc.toIso8601String(),
        'local_version': localVersion,
        'dirty': dirty,
        'deleted': deleted,
      };

  factory OfflineCollectionRecord.fromJson(Map<String, dynamic> json) {
    return OfflineCollectionRecord(
      collection: (json['collection'] ?? '').toString(),
      recordId: (json['record_id'] ?? '').toString(),
      data: json['data'] is Map
          ? Map<String, dynamic>.from(json['data'] as Map)
          : const {},
      updatedAtUtc: DateTime.tryParse((json['updated_at_utc'] ?? '').toString()) ??
          DateTime.now().toUtc(),
      localVersion: (json['local_version'] as num?)?.toInt() ?? 1,
      dirty: json['dirty'] == true,
      deleted: json['deleted'] == true,
    );
  }
}

class OfflineConflictItem {
  final String collection;
  final String recordId;
  final OfflineCollectionRecord localRecord;
  final Map<String, dynamic> remotePayload;
  final DateTime detectedAtUtc;

  const OfflineConflictItem({
    required this.collection,
    required this.recordId,
    required this.localRecord,
    required this.remotePayload,
    required this.detectedAtUtc,
  });
}

class BackgroundSyncTask {
  final String taskId;
  final String taskType; // sync_outbox | batch_report | cache_cleanup | custom
  final Map<String, dynamic> payload;
  final int attempts;
  final int maxAttempts;
  final DateTime nextRunAtUtc;
  final BackgroundTaskStatus status;
  final String? lastError;

  const BackgroundSyncTask({
    required this.taskId,
    required this.taskType,
    this.payload = const {},
    this.attempts = 0,
    this.maxAttempts = 5,
    required this.nextRunAtUtc,
    this.status = BackgroundTaskStatus.queued,
    this.lastError,
  });

  BackgroundSyncTask copyWith({
    int? attempts,
    DateTime? nextRunAtUtc,
    BackgroundTaskStatus? status,
    String? lastError,
  }) {
    return BackgroundSyncTask(
      taskId: taskId,
      taskType: taskType,
      payload: payload,
      attempts: attempts ?? this.attempts,
      maxAttempts: maxAttempts,
      nextRunAtUtc: nextRunAtUtc ?? this.nextRunAtUtc,
      status: status ?? this.status,
      lastError: lastError ?? this.lastError,
    );
  }

  Map<String, dynamic> toJson() => {
        'task_id': taskId,
        'task_type': taskType,
        'payload': payload,
        'attempts': attempts,
        'max_attempts': maxAttempts,
        'next_run_at_utc': nextRunAtUtc.toIso8601String(),
        'status': status.name,
        'last_error': lastError,
      };

  factory BackgroundSyncTask.fromJson(Map<String, dynamic> json) {
    final statusStr = (json['status'] ?? 'queued').toString();
    final parsedStatus = BackgroundTaskStatus.values.firstWhere(
      (e) => e.name == statusStr,
      orElse: () => BackgroundTaskStatus.queued,
    );
    return BackgroundSyncTask(
      taskId: (json['task_id'] ?? '').toString(),
      taskType: (json['task_type'] ?? 'custom').toString(),
      payload: json['payload'] is Map
          ? Map<String, dynamic>.from(json['payload'] as Map)
          : const {},
      attempts: (json['attempts'] as num?)?.toInt() ?? 0,
      maxAttempts: (json['max_attempts'] as num?)?.toInt() ?? 5,
      nextRunAtUtc: DateTime.tryParse((json['next_run_at_utc'] ?? '').toString()) ??
          DateTime.now().toUtc(),
      status: parsedStatus,
      lastError: json['last_error']?.toString(),
    );
  }
}

typedef OfflineRemoteSyncHandler = Future<bool> Function(
  OfflineCollectionRecord record,
);

typedef BackgroundTaskExecutor = Future<bool> Function(BackgroundSyncTask task);

abstract class OfflineSyncContract implements MatrizCoreModuleContract {
  Future<void> putRecord({
    required String collection,
    required String recordId,
    required Map<String, dynamic> data,
    bool markDirty = true,
  });

  OfflineCollectionRecord? getRecord(String collection, String recordId);

  List<OfflineCollectionRecord> queryCollection(
    String collection, {
    bool Function(OfflineCollectionRecord record)? where,
  });

  Future<void> deleteRecord(String collection, String recordId);

  Future<OfflineCollectionRecord> resolveConflict({
    required OfflineCollectionRecord localRecord,
    required Map<String, dynamic> remoteData,
    required DateTime remoteUpdatedAtUtc,
    ConflictResolutionStrategy? overrideStrategy,
  });

  Future<String> enqueueBackgroundTask({
    required String taskType,
    Map<String, dynamic> payload = const {},
    Duration initialDelay = Duration.zero,
  });

  Future<int> runPendingTasks({BackgroundTaskExecutor? customExecutor});
  Future<int> syncDirtyRecords(OfflineRemoteSyncHandler syncHandler);
  Future<int> purgeCleanCacheOlderThan(Duration ttl);

  int get totalCachedRecordsCount;
  int get dirtyRecordsCount;
  int get queuedTasksCount;
  List<OfflineConflictItem> get manualConflicts;
}
