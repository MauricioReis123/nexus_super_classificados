import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'business_engines_contract.dart';
import 'business_engines_service.dart';

/// Painel visual Neon Luxuoso para Motores de Negócio (Agenda, Estoque/BOM, Fidelidade & Exportação) (Bloco F).
class BusinessEnginesControlCard extends StatefulWidget {
  final BusinessEnginesService service;

  const BusinessEnginesControlCard({super.key, required this.service});

  @override
  State<BusinessEnginesControlCard> createState() =>
      _BusinessEnginesControlCardState();
}

class _BusinessEnginesControlCardState
    extends State<BusinessEnginesControlCard> {
  String _statusNote = '';

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.service,
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final cardBg = isDark ? OmniTheme.bgCard : Colors.white;
        final borderCol = isDark
            ? OmniTheme.alpha(OmniTheme.neonCyan, 0.25)
            : const Color(0xFFE2E8F0);
        final accent = isDark ? OmniTheme.neonCyan : OmniTheme.neonTeal;
        final muted = isDark ? OmniTheme.slate400 : OmniTheme.slate500;

        if (!widget.service.isEnabled) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Row(
              children: [
                Icon(Icons.business_center_rounded, color: muted, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Motores de Negócio (Agenda, Estoque, BI) (Bloco F) desplugado.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }

        final snap = widget.service.buildAnalyticsSnapshot();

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
                  Icon(Icons.insights_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bloco F • Agenda, Estoque/BOM, BI & Exportação',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  OmniPillBadge(
                    text: '${snap.lowStockItemsCount} ALERTA ESTOQUE',
                    color: snap.lowStockItemsCount > 0
                        ? OmniTheme.neonAmber
                        : OmniTheme.neonEmerald,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Estoque: R\$ ${snap.inventoryTotalCostValue.toStringAsFixed(2)} • Agenda: ${snap.totalAppointments} • Fidelidade: ${snap.loyaltyPointsIssued.toInt()} pts',
                style: TextStyle(fontSize: 11, color: muted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      final ok = widget.service.deductStockByBom('PROD_PADRAO_01');
                      final cb = widget.service.grantCashbackAndLoyalty('cli_01', 100.0);
                      setState(() {
                        _statusNote = ok
                            ? 'Baixa BOM efetuada + Cashback R\$ ${cb.cashbackAmount.toStringAsFixed(2)} (${cb.loyaltyPoints} pts).'
                            : 'SKU não encontrado.';
                      });
                    },
                    icon: const Icon(Icons.inventory_2_rounded, size: 15),
                    label: const Text('Baixar Ficha Técnica + Cashback'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final slot = await widget.service.scheduleAppointment(
                        AppointmentSlot(
                          appointmentId: 'ag_${DateTime.now().millisecondsSinceEpoch}',
                          title: 'Atendimento Padrão',
                          customerName: 'Cliente Teste',
                          startAt: DateTime.now().add(const Duration(hours: 2)),
                          endAt: DateTime.now().add(const Duration(hours: 2, minutes: 30)),
                        ),
                      );
                      setState(() {
                        _statusNote = slot != null
                            ? 'Agendamento criado sem conflito.'
                            : 'Horário já ocupado!';
                      });
                    },
                    icon: const Icon(Icons.calendar_month_rounded, size: 15),
                    label: const Text('Agendar Slot'),
                  ),
                  ElevatedButton.icon(
                    onPressed: () async {
                      final rows = widget.service.inventory
                          .map((i) => {
                                'sku': i.sku,
                                'nome': i.name,
                                'saldo': i.quantityOnHand,
                                'custo': i.unitCost,
                              })
                          .toList();
                      final dir = await widget.service.saveExportBundle('relatorio_matriz', rows);
                      setState(() {
                        _statusNote = dir != null
                            ? 'Pacote CSV + XLSX + PDF salvo em $dir'
                            : 'CSV/XLSX/PDF gerados em memória (${rows.length} linhas).';
                      });
                    },
                    icon: const Icon(Icons.file_download_rounded, size: 15),
                    label: const Text('Exportar CSV/XLSX/PDF'),
                  ),
                ],
              ),
              if (_statusNote.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  _statusNote,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: OmniTheme.monoStyle(fontSize: 10.5, color: accent),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
