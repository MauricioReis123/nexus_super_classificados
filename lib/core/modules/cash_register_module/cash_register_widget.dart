import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'cash_register_contract.dart';
import 'cash_register_service.dart';

/// Painel visual Neon Luxuoso para Caixa Avançado & DRE (Bloco D).
class CashRegisterControlCard extends StatelessWidget {
  final CashRegisterService service;

  const CashRegisterControlCard({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: service,
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final cardBg = isDark ? OmniTheme.bgCard : Colors.white;
        final borderCol = isDark
            ? OmniTheme.alpha(OmniTheme.neonCyan, 0.25)
            : const Color(0xFFE2E8F0);
        final accent = isDark ? OmniTheme.neonCyan : OmniTheme.neonTeal;
        final muted = isDark ? OmniTheme.slate400 : OmniTheme.slate500;

        if (!service.isEnabled) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Row(
              children: [
                Icon(Icons.point_of_sale_rounded, color: muted, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Caixa Avançado & DRE (Bloco D) desplugado.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }

        final isOpen = service.activeShift != null;
        final dre = service.generateDre();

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
                  Icon(Icons.point_of_sale_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bloco D • Caixa, Turno & DRE Gerencial',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  OmniPillBadge(
                    text: isOpen ? 'CAIXA ABERTO' : 'FECHADO',
                    color: isOpen ? OmniTheme.neonEmerald : OmniTheme.neonAmber,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Gaveta: ${service.defaultCurrency} ${service.currentDrawerBalance.toStringAsFixed(2)} • DRE Lucro Líq.: ${dre.netProfit.toStringAsFixed(2)} (${dre.netMarginPercent.toStringAsFixed(1)}%)',
                style: OmniTheme.monoStyle(fontSize: 11, color: accent),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      if (isOpen) {
                        service.closeShift(
                          declaredClosingBalance: service.currentDrawerBalance,
                        );
                      } else {
                        service.openShift(
                          operatorId: 'op_principal',
                          openingFloat: 150.0,
                        );
                      }
                    },
                    icon: Icon(
                      isOpen ? Icons.lock_rounded : Icons.lock_open_rounded,
                      size: 15,
                    ),
                    label: Text(isOpen ? 'Fechar Turno' : 'Abrir Caixa (150)'),
                  ),
                  OutlinedButton(
                    onPressed: () => service.recordMovement(
                      kind: CashMovementKind.saleInflow,
                      amount: 85.0,
                      description: 'Entrada rápida de teste',
                    ),
                    child: const Text('+Entrada 85'),
                  ),
                  OutlinedButton(
                    onPressed: () => service.recordMovement(
                      kind: CashMovementKind.bleeding,
                      amount: 30.0,
                      description: 'Sangria operacional',
                    ),
                    child: const Text('-Sangria 30'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
