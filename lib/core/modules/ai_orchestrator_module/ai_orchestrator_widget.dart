import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'ai_orchestrator_contract.dart';
import 'ai_orchestrator_service.dart';

/// Painel visual Neon Luxuoso para o Orquestrador Plugável de IAs (Bloco B).
class AiOrchestratorControlCard extends StatefulWidget {
  final AiOrchestratorService service;

  const AiOrchestratorControlCard({super.key, required this.service});

  @override
  State<AiOrchestratorControlCard> createState() =>
      _AiOrchestratorControlCardState();
}

class _AiOrchestratorControlCardState extends State<AiOrchestratorControlCard> {
  final TextEditingController _promptCtrl =
      TextEditingController(text: 'Resumir operação do dia em 2 tópicos');
  AiTaskMode _mode = AiTaskMode.textGeneration;
  bool _running = false;

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }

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
                Icon(Icons.psychology_alt_rounded, color: muted, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Orquestrador de IAs (Bloco B) desplugado.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }

        final latest = widget.service.recentResponses.isNotEmpty
            ? widget.service.recentResponses.first
            : null;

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
                  Icon(Icons.auto_awesome_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bloco B • Orquestrador Plugável de IAs',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  OmniPillBadge(
                    text: widget.service.activeProviderId.toUpperCase(),
                    color: accent,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: widget.service.availableProviders.map((prov) {
                  return ChoiceChip(
                    label: Text(
                      '${prov.displayName}${prov.isConfigured ? ' ✓' : ''}',
                      style: const TextStyle(fontSize: 10.5),
                    ),
                    selected: widget.service.activeProviderId == prov.providerId,
                    onSelected: (_) =>
                        widget.service.setActiveProvider(prov.providerId),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<AiTaskMode>(
                value: _mode,
                decoration: const InputDecoration(
                  isDense: true,
                  labelText: 'Modo de Tarefa IA',
                ),
                items: AiTaskMode.values
                    .map((m) => DropdownMenuItem(value: m, child: Text(m.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _mode = v);
                },
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _promptCtrl,
                      decoration: const InputDecoration(labelText: 'Prompt de Teste'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _running
                        ? null
                        : () async {
                            setState(() => _running = true);
                            await widget.service.execute(AiPromptRequest(
                              mode: _mode,
                              prompt: _promptCtrl.text,
                            ));
                            if (mounted) setState(() => _running = false);
                          },
                    child: Text(_running ? '...' : 'Executar'),
                  ),
                ],
              ),
              if (latest != null) ...[
                const SizedBox(height: 8),
                Text(
                  '[${latest.providerUsed} • ${latest.latencyMs}ms${latest.usedFallback ? ' • fallback' : ''}] ${latest.content}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: OmniTheme.monoStyle(fontSize: 10.5, color: OmniTheme.neonEmerald),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
