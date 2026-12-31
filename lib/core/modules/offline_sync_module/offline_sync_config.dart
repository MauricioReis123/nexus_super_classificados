import '../../../config/matriz_plugavel_config.dart';
import 'offline_sync_contract.dart';

class OfflineSyncConfig {
  final bool enabled;
  final String storageEngine; // indexed_local_store | sqlite_bridge
  final String databaseName;
  final ConflictResolutionStrategy conflictStrategy;
  final int workmanagerIntervalMinutes;
  final int cacheTtlHours;
  final int maxRetryAttempts;

  const OfflineSyncConfig({
    this.enabled = true,
    this.storageEngine = 'indexed_local_store',
    this.databaseName = 'projeto_generico_offline.db',
    this.conflictStrategy = ConflictResolutionStrategy.latestTimestampWins,
    this.workmanagerIntervalMinutes = 15,
    this.cacheTtlHours = 72,
    this.maxRetryAttempts = 5,
  });

  factory OfflineSyncConfig.fromMatriz(MatrizPlugavelConfig matriz) {
    final enabled = matriz.isEnabled(
      'offline_sync_module',
      fallback: matriz.isEnabled('cache_offline_sync', fallback: true),
    );

    String cred(String key, {String fallback = ''}) {
      final p = matriz.credential('offline_sync_module', key);
      if (p.isNotEmpty) return p;
      return matriz.credential('cache_offline_sync', key, fallback: fallback);
    }

    final strategyStr =
        cred('conflict_strategy', fallback: 'latestTimestampWins');
    final strategy = ConflictResolutionStrategy.values.firstWhere(
      (s) => s.name == strategyStr,
      orElse: () => ConflictResolutionStrategy.latestTimestampWins,
    );

    return OfflineSyncConfig(
      enabled: enabled,
      storageEngine: cred('engine', fallback: 'indexed_local_store'),
      databaseName:
          cred('sqlite_db_name', fallback: 'projeto_generico_offline.db'),
      conflictStrategy: strategy,
      workmanagerIntervalMinutes:
          int.tryParse(cred('workmanager_interval_minutes', fallback: '15')) ??
              15,
      cacheTtlHours:
          int.tryParse(cred('cache_ttl_hours', fallback: '72')) ?? 72,
      maxRetryAttempts:
          int.tryParse(cred('max_retry_attempts', fallback: '5')) ?? 5,
    );
  }
}
