import 'package:flutter/foundation.dart';
import '../config/omni_integration_contracts.dart';
import '../core/modules/rbac_audit_module/rbac_audit_contract.dart';
import '../core/modules/rbac_audit_module/rbac_audit_service.dart';
import 'auth_service.dart';
import 'backends_service.dart';

/// Serviço 17 — Segurança, Controle de Acesso RBAC, Proteção de Ações Críticas e Auditoria WP Admin.
class SegurancaAcessoService extends ChangeNotifier {
  final OmniAuthService _authService;
  final RbacAuditService _rbacAudit;
  final BackendsService _backends;

  bool _isOwnerVerified = false;
  String _ownerLabel = '';
  String _ownerSessionToken = '';
  String _currentUserId = '';
  String _currentUserEmail = '';
  String _currentRole = MatrizRoles.operatorRole;

  SegurancaAcessoService({
    required OmniAuthService authService,
    required RbacAuditService rbacAudit,
    required BackendsService backends,
  })  : _authService = authService,
        _rbacAudit = rbacAudit,
        _backends = backends;

  bool get isOwnerVerified => _isOwnerVerified;
  String get ownerLabel => _ownerLabel;
  String get ownerSessionToken => _ownerSessionToken;
  String get currentUserId => _currentUserId;
  String get currentUserEmail => _currentUserEmail;
  String get currentRole => _currentRole;

  Future<void> syncActorContext({
    required String userId,
    required String email,
    required String roleId,
    String tenantId = '',
  }) async {
    _currentUserId = userId.trim();
    _currentUserEmail = email.trim();
    _currentRole = roleId.trim().isNotEmpty ? roleId.trim() : MatrizRoles.operatorRole;
    _rbacAudit.setCurrentActor(
      actorId: _currentUserId.isNotEmpty ? _currentUserId : 'system',
      roleId: _currentRole,
      tenantId: tenantId,
    );
    notifyListeners();
  }

  /// Valida credenciais administrativas reais do WordPress (`manage_options`) para acesso Dono do App.
  Future<Map<String, dynamic>> verifyWpAdminOwner({
    required String identifier,
    required String password,
  }) async {
    final resp = await _backends.executeRouter(
      method: OmniBackendMethods.verifyAppOwner,
      arguments: {
        'identifier': identifier.trim(),
        'password': password,
      },
    );
    if (resp['success'] == true && resp['data'] is Map) {
      final data = Map<String, dynamic>.from(resp['data'] as Map);
      _isOwnerVerified = true;
      _ownerSessionToken = (data['owner_session_token'] ?? '').toString();
      _ownerLabel = (data['owner_label'] ?? identifier.trim()).toString();
      _rbacAudit.setCurrentActor(
        actorId: 'owner_${_ownerLabel.replaceAll(' ', '_')}',
        roleId: MatrizRoles.admin,
      );
      await _rbacAudit.recordAuditEvent(
        action: 'owner_wp_admin_verified',
        resourceType: 'auth_owner',
        resourceId: _ownerLabel,
        afterState: {'verified': true},
      );
      notifyListeners();
    }
    return resp;
  }

  void revokeOwnerSession() {
    _isOwnerVerified = false;
    _ownerLabel = '';
    _ownerSessionToken = '';
    notifyListeners();
  }

  void syncExternalOwnerState({
    required bool isOwnerVerified,
    String ownerLabel = '',
    String sessionToken = '',
    String userId = '',
    String email = '',
  }) {
    final changed = _isOwnerVerified != isOwnerVerified ||
        _ownerSessionToken != sessionToken ||
        _currentUserId != userId ||
        _currentUserEmail != email;
    _isOwnerVerified = isOwnerVerified;
    if (ownerLabel.isNotEmpty) _ownerLabel = ownerLabel;
    if (sessionToken.isNotEmpty) _ownerSessionToken = sessionToken;
    if (userId.isNotEmpty) _currentUserId = userId;
    if (email.isNotEmpty) _currentUserEmail = email;
    if (changed) notifyListeners();
  }

  bool hasPermission(String permission) {
    if (_isOwnerVerified) return true;
    return _rbacAudit.hasPermission(permission);
  }

  bool canAccessRoute(String routeKey) {
    if (_isOwnerVerified) return true;
    return _rbacAudit.canAccessRoute(routeKey);
  }

  /// Exige biometria/validação local para ações críticas (financeiro, upgrade, consulta de crédito, hardware).
  Future<bool> authorizeCriticalOperation({
    required String operationKey,
    required String reason,
    Map<String, dynamic> metadata = const {},
  }) async {
    final approved = await _rbacAudit.authorizeCriticalOperation(
      operationCode: operationKey,
      reason: reason,
    );
    await _rbacAudit.recordAuditEvent(
      action: approved
          ? 'critical_op_authorized_$operationKey'
          : 'critical_op_denied_$operationKey',
      resourceType: 'critical_action',
      resourceId: operationKey,
      afterState: {
        'approved': approved,
        'user_id': _currentUserId,
        'role': _currentRole,
        'owner_verified': _isOwnerVerified,
        ...metadata,
      },
    );
    return approved;
  }

  Future<void> logSecurityEvent({
    required String action,
    required String resourceType,
    required String resourceId,
    Map<String, dynamic> metadata = const {},
  }) {
    return _rbacAudit.recordAuditEvent(
      action: action,
      resourceType: resourceType,
      resourceId: resourceId,
      afterState: metadata,
    );
  }

  Future<String> getDeviceFingerprint() => _authService.getOrCreateDeviceId();
}
