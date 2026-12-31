import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'rbac_audit_service.dart';

/// Painel visual reutilizável (Tema Neon Luxuoso) do Bloco E — RBAC, Biometria & Trilha Imutável de Auditoria.
class RbacAuditControlCard extends StatefulWidget {
  final RbacAuditService service;

  const RbacAuditControlCard({
    super.key,
    required this.service,
  });

  @override
  State<RbacAuditControlCard> createState() => _RbacAuditControlCardState();
}

class _RbacAuditControlCardState extends State<RbacAuditControlCard> {
  String _statusMsg = '';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? OmniTheme.bgCard : Colors.white;
    final borderCol = isDark
        ? OmniTheme.alpha(OmniTheme.neonCyan, 0.25)
        : const Color(0xFFE2E8F0);
    final accent = isDark ? OmniTheme.neonCyan : OmniTheme.neonTeal;
    final muted = isDark ? OmniTheme.slate400 : OmniTheme.slate500;
    final chainValid = widget.service.verifyAuditChainIntegrity();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_rounded, color: accent, size: 19),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Bloco E • RBAC & Auditoria Imutável',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
              ),
              OmniPillBadge(
                text: chainValid ? 'CADEIA ÍNTEGRA' : 'ALERTA HASH',
                color: chainValid ? OmniTheme.neonEmerald : OmniTheme.neonRose,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Cargo ativo: ${widget.service.currentRoleId} • '
            'Eventos auditados: ${widget.service.auditEntries.length} • '
            'SHA-256 encadeado',
            style: TextStyle(fontSize: 11.5, color: muted),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: widget.service.currentRoleId,
            decoration: const InputDecoration(
              labelText: 'Simular Cargo RBAC',
              isDense: true,
            ),
            items: widget.service.registeredRoles
                .map(
                  (r) => DropdownMenuItem(
                    value: r.roleId,
                    child: Text('${r.displayName} (${r.roleId})'),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) {
                widget.service.setCurrentActor(
                  actorId: widget.service.currentActorId,
                  roleId: val,
                );
                setState(() {
                  _statusMsg = 'Cargo RBAC alterado para $val.';
                });
              }
            },
          ),
          if (_statusMsg.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _statusMsg,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: !widget.service.isEnabled
                    ? null
                    : () async {
                        final entry = await widget.service.recordAuditEvent(
                          action: 'diagnostic_update',
                          resourceType: 'matriz_core',
                          resourceId: 'audit_check',
                          beforeState: {'step': 'before'},
                          afterState: {'step': 'after'},
                        );
                        if (!mounted) return;
                        setState(() {
                          _statusMsg =
                              'Evento gravado • Hash ${entry.entryHash.substring(0, 12)}...';
                        });
                      },
                icon: const Icon(Icons.history_edu_rounded, size: 15),
                label: const Text('Registrar Auditoria'),
              ),
              OutlinedButton.icon(
                onPressed: !widget.service.isEnabled
                    ? null
                    : () async {
                        final ok =
                            await widget.service.authorizeCriticalOperation(
                          operationCode: 'approve_payout',
                          reason: 'Confirmar ação crítica de teste na Matriz',
                        );
                        if (!mounted) return;
                        setState(() {
                          _statusMsg = ok
                              ? 'Operação crítica autorizada e auditada.'
                              : 'Operação crítica negada/cancelada (registrado na auditoria).';
                        });
                      },
                icon: const Icon(Icons.shield_outlined, size: 15),
                label: const Text('Testar Biometria Crítica'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
