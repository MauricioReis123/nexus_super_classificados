import 'package:flutter/foundation.dart';
import 'backends_service.dart';
import 'firebase_service.dart';
import 'ponte_sincronizacao_service.dart';
import 'segment_context_service.dart';
import 'seguranca_acesso_service.dart';
import 'sql_service.dart';

class MatrixCoreHealthSnapshot {
  final bool backendReachable;
  final bool firebaseReady;
  final String activeSegmentId;
  final String businessModelType;
  final int pendingOfflineRecords;
  final DateTime capturedAt;

  const MatrixCoreHealthSnapshot({
    required this.backendReachable,
    required this.firebaseReady,
    required this.activeSegmentId,
    required this.businessModelType,
    required this.pendingOfflineRecords,
    required this.capturedAt,
  });
}

/// Serviço 01 — Núcleo integrador da matriz: orquestra sessões, contexto do segmento,
/// sincronização SQL <-> PHP <-> RTDB e métricas operacionais reutilizáveis.
class ProjetoGenericoMatrizCoreService extends ChangeNotifier {
  final SegmentContextService segmentContext;
  final BackendsService backends;
  final SqlService sql;
  final SegurancaAcessoService security;
  final OmniFirebaseService firebase;

  MatrixCoreHealthSnapshot? _lastHealth;
  bool _bootstrapped = false;

  ProjetoGenericoMatrizCoreService({
    required this.segmentContext,
    required this.backends,
    required this.sql,
    required this.security,
    required this.firebase,
  });

  bool get bootstrapped => _bootstrapped;
  MatrixCoreHealthSnapshot? get lastHealth => _lastHealth;

  Future<void> bootstrap({
    required String userId,
    required String email,
    required String roleId,
    String tenantId = '',
  }) async {
    await backends.ensureDomainLoaded();
    await security.syncActorContext(
      userId: userId,
      email: email,
      roleId: roleId,
      tenantId: tenantId,
    );
    await refreshHealthSnapshot();
    _bootstrapped = true;
    notifyListeners();
  }

  Future<MatrixCoreHealthSnapshot> refreshHealthSnapshot() async {
    final testRes = await backends.testRouterConnection();
    _lastHealth = MatrixCoreHealthSnapshot(
      backendReachable: testRes['success'] == true,
      firebaseReady: firebase.isInitialized,
      activeSegmentId: segmentContext.profile.segmentId,
      businessModelType: segmentContext.businessModelType.wireValue,
      pendingOfflineRecords: sql.pendingDirtyCount,
      capturedAt: DateTime.now(),
    );
    notifyListeners();
    return _lastHealth!;
  }

  /// Salva entidade de negócio no SQL e propaga envelope em tempo real no RTDB.
  Future<Map<String, dynamic>> persistAndBroadcastEntity({
    required String entityType,
    required String entityId,
    required String title,
    required Map<String, dynamic> data,
    String status = 'ativo',
  }) async {
    final res = await sql.upsertEntity(
      entityType: entityType,
      entityId: entityId,
      title: title,
      data: data,
      status: status,
      ownerUserId: security.currentUserId,
      segmentId: segmentContext.profile.segmentId,
    );

    final envelope = PonteSincronizacaoService.buildSyncEnvelope(
      domain: entityType,
      eventType: 'entity_upserted',
      actorId: security.currentUserId,
      segmentId: segmentContext.profile.segmentId,
      payload: {
        'entity_id': entityId,
        'title': title,
        'status': status,
        ...data,
      },
    );
    await backends.syncRtdb(
      PonteSincronizacaoService.pathEntityNode(entityType, entityId),
      envelope,
    );
    return res;
  }
}
