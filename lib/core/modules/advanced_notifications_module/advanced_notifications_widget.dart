import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'advanced_notifications_contract.dart';
import 'advanced_notifications_service.dart';

/// Painel visual Neon Luxuoso para Notificações Interativas & Perfis Sonoros (Bloco A).
class AdvancedNotificationsControlCard extends StatelessWidget {
  final AdvancedNotificationsService service;

  const AdvancedNotificationsControlCard({super.key, required this.service});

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
                Icon(Icons.notifications_off_rounded, color: muted, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Notificações Interativas & Perfis Sonoros (Bloco A) desplugado.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }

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
                  Icon(Icons.notifications_active_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bloco A • Notificações com Ações Diretas',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  OmniPillBadge(
                    text: service.activeSoundProfile.name.toUpperCase(),
                    color: accent,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: NotificationCategoryProfile.values.map((prof) {
                  return ChoiceChip(
                    label: Text(prof.name, style: const TextStyle(fontSize: 11)),
                    selected: service.activeSoundProfile == prof,
                    onSelected: (_) => service.playCategorySoundProfile(prof),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => service.dispatchInteractiveHeadsUp(
                      title: 'Nova Demanda Prioritária',
                      body: 'Toque em Aceitar ou Recusar diretamente na notificação.',
                      profile: service.activeSoundProfile,
                    ),
                    icon: const Icon(Icons.touch_app_rounded, size: 15),
                    label: const Text('Disparar Heads-Up (Aceitar/Recusar)'),
                  ),
                  OutlinedButton(
                    onPressed: () => service.simulateOrHandleActionTap(
                      'preview',
                      'accept',
                    ),
                    child: const Text('Simular Aceite'),
                  ),
                ],
              ),
              if (service.actionHistory.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Última ação: ${service.actionHistory.first.actionId} às ${service.actionHistory.first.triggeredAt.toIso8601String().substring(11, 19)}',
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
