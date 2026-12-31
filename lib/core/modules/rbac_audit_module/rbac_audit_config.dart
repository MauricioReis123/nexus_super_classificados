import '../../../config/matriz_plugavel_config.dart';

class RbacAuditConfig {
  final bool enabled;
  final bool requireBiometricOnCriticalOps;
  final int maxLocalAuditEntries;
  final List<String> criticalOperations;

  const RbacAuditConfig({
    this.enabled = true,
    this.requireBiometricOnCriticalOps = true,
    this.maxLocalAuditEntries = 500,
    this.criticalOperations = const [
      'cancel_record',
      'apply_discount',
      'close_cash_register',
      'approve_payout',
      'delete_entity',
      'change_permissions',
    ],
  });

  factory RbacAuditConfig.fromMatriz(MatrizPlugavelConfig matriz) {
    final enabled = matriz.isEnabled(
      'rbac_audit_module',
      fallback: matriz.isEnabled('auth_rbac_permissions', fallback: true),
    );

    String cred(String key, {String fallback = ''}) {
      final p = matriz.credential('rbac_audit_module', key);
      if (p.isNotEmpty) return p;
      return matriz.credential('auth_rbac_permissions', key, fallback: fallback);
    }

    final opsRaw = cred(
      'critical_operations',
      fallback:
          'cancel_record,apply_discount,close_cash_register,approve_payout,delete_entity,change_permissions',
    );
    final ops = opsRaw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    return RbacAuditConfig(
      enabled: enabled,
      requireBiometricOnCriticalOps:
          cred('require_biometric_critical_ops', fallback: 'true') != 'false',
      maxLocalAuditEntries:
          int.tryParse(cred('max_local_audit_entries', fallback: '500')) ?? 500,
      criticalOperations: ops,
    );
  }
}
