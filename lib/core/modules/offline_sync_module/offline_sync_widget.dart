import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'offline_sync_service.dart';

/// Painel visual reutilizável (Tema Neon Luxuoso) do Bloco E — Persistência Offline-First & Fila Background.
class OfflineSyncControlCard extends StatefulWidget {
  final OfflineSyncService service;

  const OfflineSyncControlCard({
    super.key,
    required this.service,
  });

  @override
  State<OfflineSyncControlCard> createState() => _OfflineSyncControlCardState();
}

class _OfflineSyncControlCardState extends State<OfflineSyncControlCard> {
  String _feedback = '';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? OmniTheme.bgCard : Colors.white;
    final borderCol = isDark
        ? OmniTheme.alpha(OmniTheme.neonCyan, 0.25)
        : const Color(0xFFE2E8F0);
    final accent = isDark ? OmniTheme.neonCyan : OmniTheme.neonTeal;
    final muted = isDark ? OmniTheme.slate400 : OmniTheme.slate500;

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
              Icon(Icons.storage_rounded, color: accent, size: 19),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Bloco E • Offline-First & Fila BG',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
              ),
              OmniPillBadge(
                text: '${widget.service.dirtyRecordsCount} PENDENTES',
                color: widget.service.dirtyRecordsCount > 0
                    ? OmniTheme.neonAmber
                    : OmniTheme.neonEmerald,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Registros Locais: ${widget.service.totalCachedRecordsCount} • '
            'Tarefas BG: ${widget.service.queuedTasksCount} • '
            'Conflito: ${widget.service.config.conflictStrategy.name}',
            style: TextStyle(fontSize: 11.5, color: muted),
          ),
          if (_feedback.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _feedback,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: OmniTheme.neonEmerald,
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
                        await widget.service.putRecord(
                          collection: 'diagnostic_items',
                          recordId: 'item_${DateTime.now().millisecondsSinceEpoch}',
                          data: {'status': 'offline_saved'},
                        );
                        await widget.service.enqueueBackgroundTask(
                          taskType: 'sync_outbox',
                        );
                        if (!mounted) return;
                        setState(() {
                          _feedback = 'Registro offline e tarefa BG enfileirados.';
                        });
                      },
                icon: const Icon(Icons.save_alt_rounded, size: 15),
                label: const Text('Gravar Offline + Task'),
              ),
              OutlinedButton.icon(
                onPressed: !widget.service.isEnabled
                    ? null
                    : () async {
                        final done = await widget.service.runPendingTasks();
                        if (!mounted) return;
                        setState(() {
                          _feedback = '$done tarefa(s) background executadas.';
                        });
                      },
                icon: const Icon(Icons.play_arrow_rounded, size: 15),
                label: const Text('Executar Fila BG'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
