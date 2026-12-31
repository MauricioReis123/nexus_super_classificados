import '../matriz_module_contract.dart';

class MatrizRbacRole {
  final String roleId;
  final String displayName;
  final Set<String> permissions; // '*' = acesso irrestrito
  final Set<String> allowedRoutes;

  const MatrizRbacRole({
    required this.roleId,
    required this.displayName,
    required this.permissions,
    required this.allowedRoutes,
  });
}

class MatrizNavRouteItem {
  final String routeId;
  final String title;
  final String requiredPermission;

  const MatrizNavRouteItem({
    required this.routeId,
    required this.title,
    required this.requiredPermission,
  });
}

class AuditTrailEntry {
  final String entryId;
  final String actorId;
  final String actorRole;
  final String tenantId;
  final String action;
  final String resourceType;
  final String resourceId;
  final Map<String, dynamic>? beforeState;
  final Map<String, dynamic>? afterState;
  final DateTime occurredAtUtc;
  final String previousHash;
  final String entryHash;

  const AuditTrailEntry({
    required this.entryId,
    required this.actorId,
    required this.actorRole,
    this.tenantId = '',
    required this.action,
    required this.resourceType,
    required this.resourceId,
    this.beforeState,
    this.afterState,
    required this.occurredAtUtc,
    required this.previousHash,
    required this.entryHash,
  });

  Map<String, dynamic> toJson() => {
        'entry_id': entryId,
        'actor_id': actorId,
        'actor_role': actorRole,
        'tenant_id': tenantId,
        'action': action,
        'resource_type': resourceType,
        'resource_id': resourceId,
        'before_state': beforeState,
        'after_state': afterState,
        'occurred_at_utc': occurredAtUtc.toIso8601String(),
        'previous_hash': previousHash,
        'entry_hash': entryHash,
      };

  factory AuditTrailEntry.fromJson(Map<String, dynamic> json) {
    return AuditTrailEntry(
      entryId: (json['entry_id'] ?? '').toString(),
      actorId: (json['actor_id'] ?? '').toString(),
      actorRole: (json['actor_role'] ?? '').toString(),
      tenantId: (json['tenant_id'] ?? '').toString(),
      action: (json['action'] ?? '').toString(),
      resourceType: (json['resource_type'] ?? '').toString(),
      resourceId: (json['resource_id'] ?? '').toString(),
      beforeState: json['before_state'] is Map
          ? Map<String, dynamic>.from(json['before_state'] as Map)
          : null,
      afterState: json['after_state'] is Map
          ? Map<String, dynamic>.from(json['after_state'] as Map)
          : null,
      occurredAtUtc: DateTime.tryParse((json['occurred_at_utc'] ?? '').toString()) ??
          DateTime.now().toUtc(),
      previousHash: (json['previous_hash'] ?? '').toString(),
      entryHash: (json['entry_hash'] ?? '').toString(),
    );
  }
}

typedef TwoFactorCodeVerifier = Future<bool> Function(String operationCode);
typedef AuditRemoteSink = Future<void> Function(AuditTrailEntry entry);

abstract class RbacAuditContract implements MatrizCoreModuleContract {
  void setCurrentActor({
    required String actorId,
    required String roleId,
    String tenantId = '',
  });

  String get currentActorId;
  String get currentRoleId;
  List<MatrizRbacRole> get registeredRoles;

  void registerRole(MatrizRbacRole role);
  bool hasPermission(String permissionKey);
  bool canAccessRoute(String routeId);
  List<MatrizNavRouteItem> filterAllowedRoutes(List<MatrizNavRouteItem> routes);

  Future<bool> authorizeCriticalOperation({
    required String operationCode,
    required String reason,
    bool requireBiometricOr2fa = true,
    TwoFactorCodeVerifier? twoFactorVerifier,
  });

  Future<AuditTrailEntry> recordAuditEvent({
    required String action,
    required String resourceType,
    required String resourceId,
    Map<String, dynamic>? beforeState,
    Map<String, dynamic>? afterState,
  });

  List<AuditTrailEntry> get auditEntries;
  bool verifyAuditChainIntegrity();
}
