import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'rbac_audit_config.dart';
import 'rbac_audit_contract.dart';

class RbacAuditService extends ChangeNotifier implements RbacAuditContract {
  static const String moduleId = 'rbac_audit_module';
  static const String _auditPrefsKey = 'matriz_immutable_audit_trail_v1';
  static const String _genesisHash =
      '0000000000000000000000000000000000000000000000000000000000000000';

  static const MatrizModuleDescriptor moduleDescriptor = MatrizModuleDescriptor(
    moduleId: moduleId,
    blockCode: 'E',
    category: MatrizCoreCategories.blockELogisticsSecurity,
    displayName: 'RBAC, Biometria Crítica & Auditoria Imutável (Bloco E)',
    description:
        'Controle de acesso por cargos (Admin, Gerente, Operador, Produção, Parceiro, Cliente), aprovação biométrica/2FA para ações críticas e trilha imutável com hash encadeado SHA-256.',
    requiredCapabilities: [
      'rbac_roles',
      'route_menu_filter',
      'critical_op_biometric_2fa',
      'immutable_audit_chain',
    ],
    defaultCredentialsSchema: {
      'roles': 'admin,manager,operator,production,partner,customer',
      'require_biometric_critical_ops': 'true',
      'max_local_audit_entries': '500',
      'critical_operations':
          'cancel_record,apply_discount,close_cash_register,approve_payout,delete_entity,change_permissions',
    },
  );

  final LocalAuthentication _localAuth = LocalAuthentication();
  RbacAuditConfig _config = const RbacAuditConfig();
  bool _initialized = false;

  String _currentActorId = 'system';
  String _currentRoleId = 'admin';
  String _currentTenantId = '';
  AuditRemoteSink? remoteSink;

  final Map<String, MatrizRbacRole> _roles = {
    'admin': const MatrizRbacRole(
      roleId: 'admin',
      displayName: 'Administrador',
      permissions: {'*'},
      allowedRoutes: {'*'},
    ),
    'manager': const MatrizRbacRole(
      roleId: 'manager',
      displayName: 'Gerente',
      permissions: {
        'entity.read',
        'entity.write',
        'workflow.transition',
        'finance.read',
        'finance.discount',
        'cash.close',
        'reports.export',
        'audit.read',
      },
      allowedRoutes: {
        'home',
        'operations',
        'finance',
        'reports',
        'matriz_control',
      },
    ),
    'operator': const MatrizRbacRole(
      roleId: 'operator',
      displayName: 'Operador',
      permissions: {
        'entity.read',
        'entity.write',
        'workflow.transition',
        'chat.send',
      },
      allowedRoutes: {'home', 'operations', 'chat'},
    ),
    'production': const MatrizRbacRole(
      roleId: 'production',
      displayName: 'Produção / KDS',
      permissions: {'entity.read', 'workflow.transition', 'queue.read'},
      allowedRoutes: {'home', 'production_queue'},
    ),
    'partner': const MatrizRbacRole(
      roleId: 'partner',
      displayName: 'Parceiro',
      permissions: {'entity.read', 'wallet.read', 'location.share'},
      allowedRoutes: {'home', 'wallet', 'profile'},
    ),
    'customer': const MatrizRbacRole(
      roleId: 'customer',
      displayName: 'Cliente',
      permissions: {'catalog.read', 'order.create', 'chat.send'},
      allowedRoutes: {'home', 'catalog', 'orders', 'profile'},
    ),
  };

  final List<AuditTrailEntry> _auditEntries = [];

  @override
  MatrizModuleDescriptor get descriptor => moduleDescriptor;

  @override
  bool get isEnabled => _config.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  String get currentActorId => _currentActorId;

  @override
  String get currentRoleId => _currentRoleId;

  @override
  List<MatrizRbacRole> get registeredRoles => List.unmodifiable(_roles.values);

  @override
  List<AuditTrailEntry> get auditEntries => List.unmodifiable(_auditEntries);

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _config = RbacAuditConfig.fromMatriz(config);
    await _loadAuditTrail();
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    await initialize(config);
  }

  @override
  Future<MatrizModuleHealth> checkHealth() async {
    final chainOk = verifyAuditChainIntegrity();
    return MatrizModuleHealth(
      moduleId: moduleId,
      enabled: isEnabled,
      initialized: _initialized,
      status: !isEnabled ? 'disabled' : (chainOk ? 'ready' : 'degraded'),
      message: isEnabled
          ? 'RBAC ativo (cargo: $_currentRoleId, trilha: ${_auditEntries.length} eventos, integridade=${chainOk ? "OK" : "VIOLADA"}).'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'role': _currentRoleId,
        'audit_entries': _auditEntries.length,
        'chain_integrity_ok': chainOk,
      },
    );
  }

  @override
  void setCurrentActor({
    required String actorId,
    required String roleId,
    String tenantId = '',
  }) {
    _currentActorId = actorId.trim().isNotEmpty ? actorId.trim() : 'anonymous';
    _currentRoleId = _roles.containsKey(roleId) ? roleId : 'customer';
    _currentTenantId = tenantId.trim();
    notifyListeners();
  }

  @override
  void registerRole(MatrizRbacRole role) {
    _roles[role.roleId] = role;
    notifyListeners();
  }

  @override
  bool hasPermission(String permissionKey) {
    if (!isEnabled) return true;
    final role = _roles[_currentRoleId];
    if (role == null) return false;
    if (role.permissions.contains('*')) return true;
    return role.permissions.contains(permissionKey);
  }

  @override
  bool canAccessRoute(String routeId) {
    if (!isEnabled) return true;
    final role = _roles[_currentRoleId];
    if (role == null) return false;
    if (role.allowedRoutes.contains('*')) return true;
    return role.allowedRoutes.contains(routeId);
  }

  @override
  List<MatrizNavRouteItem> filterAllowedRoutes(
    List<MatrizNavRouteItem> routes,
  ) {
    if (!isEnabled) return routes;
    return routes
        .where(
          (r) =>
              canAccessRoute(r.routeId) && hasPermission(r.requiredPermission),
        )
        .toList(growable: false);
  }

  @override
  Future<bool> authorizeCriticalOperation({
    required String operationCode,
    required String reason,
    bool requireBiometricOr2fa = true,
    TwoFactorCodeVerifier? twoFactorVerifier,
  }) async {
    if (!isEnabled) return true;

    final mustConfirm = requireBiometricOr2fa &&
        _config.requireBiometricOnCriticalOps &&
        _config.criticalOperations.contains(operationCode);

    bool authorized = !mustConfirm;
    if (mustConfirm) {
      try {
        final supported = await _localAuth.isDeviceSupported();
        final canCheck = await _localAuth.canCheckBiometrics;
        if (supported || canCheck) {
          authorized = await _localAuth.authenticate(
            localizedReason: reason,
            options: const AuthenticationOptions(
              stickyAuth: true,
              biometricOnly: false,
            ),
          );
        }
      } catch (_) {}

      if (!authorized && twoFactorVerifier != null) {
        authorized = await twoFactorVerifier(operationCode);
      }
    }

    await recordAuditEvent(
      action: authorized
          ? 'critical_op_authorized:$operationCode'
          : 'critical_op_denied:$operationCode',
      resourceType: 'security_gate',
      resourceId: operationCode,
      afterState: {'reason': reason, 'authorized': authorized},
    );

    return authorized;
  }

  String _computeEntryHash({
    required String entryId,
    required String actorId,
    required String actorRole,
    required String tenantId,
    required String action,
    required String resourceType,
    required String resourceId,
    required Map<String, dynamic>? beforeState,
    required Map<String, dynamic>? afterState,
    required DateTime occurredAtUtc,
    required String previousHash,
  }) {
    final canonical = jsonEncode({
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
    });
    return _sha256Hex(utf8.encode(canonical));
  }

  @override
  Future<AuditTrailEntry> recordAuditEvent({
    required String action,
    required String resourceType,
    required String resourceId,
    Map<String, dynamic>? beforeState,
    Map<String, dynamic>? afterState,
  }) async {
    final now = DateTime.now().toUtc();
    final entryId = 'aud_${now.microsecondsSinceEpoch}';
    final prevHash =
        _auditEntries.isNotEmpty ? _auditEntries.last.entryHash : _genesisHash;

    final hash = _computeEntryHash(
      entryId: entryId,
      actorId: _currentActorId,
      actorRole: _currentRoleId,
      tenantId: _currentTenantId,
      action: action,
      resourceType: resourceType,
      resourceId: resourceId,
      beforeState: beforeState,
      afterState: afterState,
      occurredAtUtc: now,
      previousHash: prevHash,
    );

    final entry = AuditTrailEntry(
      entryId: entryId,
      actorId: _currentActorId,
      actorRole: _currentRoleId,
      tenantId: _currentTenantId,
      action: action,
      resourceType: resourceType,
      resourceId: resourceId,
      beforeState: beforeState,
      afterState: afterState,
      occurredAtUtc: now,
      previousHash: prevHash,
      entryHash: hash,
    );

    _auditEntries.add(entry);
    if (_auditEntries.length > _config.maxLocalAuditEntries) {
      _auditEntries.removeRange(
        0,
        _auditEntries.length - _config.maxLocalAuditEntries,
      );
    }

    await _persistAuditTrail();
    if (remoteSink != null) {
      try {
        await remoteSink!(entry);
      } catch (_) {}
    }
    notifyListeners();
    return entry;
  }

  @override
  bool verifyAuditChainIntegrity() {
    if (_auditEntries.isEmpty) return true;
    for (int i = 0; i < _auditEntries.length; i++) {
      final current = _auditEntries[i];
      if (i > 0 && current.previousHash != _auditEntries[i - 1].entryHash) {
        return false;
      }
      final expected = _computeEntryHash(
        entryId: current.entryId,
        actorId: current.actorId,
        actorRole: current.actorRole,
        tenantId: current.tenantId,
        action: current.action,
        resourceType: current.resourceType,
        resourceId: current.resourceId,
        beforeState: current.beforeState,
        afterState: current.afterState,
        occurredAtUtc: current.occurredAtUtc,
        previousHash: current.previousHash,
      );
      if (expected != current.entryHash) return false;
    }
    return true;
  }

  Future<void> _loadAuditTrail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_auditPrefsKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _auditEntries
            ..clear()
            ..addAll(
              decoded.whereType<Map>().map(
                    (e) => AuditTrailEntry.fromJson(Map<String, dynamic>.from(e)),
                  ),
            );
        }
      }
    } catch (_) {}
  }

  Future<void> _persistAuditTrail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _auditPrefsKey,
        jsonEncode(_auditEntries.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  /// Implementação pura em Dart de SHA-256 (FIPS 180-4) sem dependências externas.
  static String _sha256Hex(List<int> input) {
    const k = <int>[
      0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
      0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
      0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
      0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
      0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
      0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
      0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
      0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
      0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
      0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
      0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
    ];

    int rotr(int x, int n) => ((x & 0xffffffff) >>> n) | ((x << (32 - n)) & 0xffffffff);

    var h0 = 0x6a09e667;
    var h1 = 0xbb67ae85;
    var h2 = 0x3c6ef372;
    var h3 = 0xa54ff53a;
    var h4 = 0x510e527f;
    var h5 = 0x9b05688c;
    var h6 = 0x1f83d9ab;
    var h7 = 0x5be0cd19;

    final bitLen = input.length * 8;
    final bytes = List<int>.from(input)..add(0x80);
    while ((bytes.length % 64) != 56) {
      bytes.add(0);
    }
    for (int i = 7; i >= 0; i--) {
      bytes.add((bitLen >> (i * 8)) & 0xff);
    }

    final w = List<int>.filled(64, 0);
    for (int offset = 0; offset < bytes.length; offset += 64) {
      for (int i = 0; i < 16; i++) {
        final idx = offset + i * 4;
        w[i] = ((bytes[idx] << 24) |
                (bytes[idx + 1] << 16) |
                (bytes[idx + 2] << 8) |
                bytes[idx + 3]) &
            0xffffffff;
      }
      for (int i = 16; i < 64; i++) {
        final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ ((w[i - 15] & 0xffffffff) >>> 3);
        final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ ((w[i - 2] & 0xffffffff) >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }

      var a = h0;
      var b = h1;
      var c = h2;
      var d = h3;
      var e = h4;
      var f = h5;
      var g = h6;
      var h = h7;

      for (int i = 0; i < 64; i++) {
        final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
        final ch = (e & f) ^ ((~e) & g);
        final temp1 = (h + s1 + ch + k[i] + w[i]) & 0xffffffff;
        final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xffffffff;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }

      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
      h5 = (h5 + f) & 0xffffffff;
      h6 = (h6 + g) & 0xffffffff;
      h7 = (h7 + h) & 0xffffffff;
    }

    String toHex(int v) => (v & 0xffffffff).toRadixString(16).padLeft(8, '0');
    return '${toHex(h0)}${toHex(h1)}${toHex(h2)}${toHex(h3)}'
        '${toHex(h4)}${toHex(h5)}${toHex(h6)}${toHex(h7)}';
  }

  @override
  Future<void> dispose() async {
    super.dispose();
  }
}
