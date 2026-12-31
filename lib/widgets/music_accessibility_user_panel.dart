import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../services/music_accessibility_engine.dart';

/// Painel simples de configurações do usuário para Reconhecimento Musical,
/// Libras e TTS. Exibe checkboxes estritamente dentro do que o dono liberou.
class MusicAccessibilityUserPanel extends StatelessWidget {
  const MusicAccessibilityUserPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final engine = context.watch<MusicAccessibilityEngine>();
    final owner = engine.ownerOutputs;
    final user = engine.userPreferences;
    final librasPayload = engine.lastLibrasPayload;
    final lastMatch = engine.lastMatch;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: OmniTheme.neonCardDecoration(
        borderColor: OmniTheme.alpha(OmniTheme.neonCyan, 0.42),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.hearing_rounded, color: OmniTheme.neonCyan, size: 19),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Reconhecimento Musical & Acessibilidade',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (!owner.enableMusicRecognition)
            const Text(
              'Esta funcionalidade está temporariamente desativada pelo administrador do aplicativo.',
              style: TextStyle(fontSize: 11.5, color: OmniTheme.amber400),
            )
          else ...[
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: user.enableMusicRecognition,
              title: const Text(
                'Ativar reconhecimento musical',
                style: TextStyle(color: Colors.white, fontSize: 12.5),
              ),
              onChanged: (v) => engine.updateUserPreferences(
                user.copyWith(enableMusicRecognition: v ?? false),
              ),
            ),
            if (owner.sourceMicAmbient)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: user.sourceMicAmbient,
                title: const Text(
                  'Captar áudio pelo microfone ambiente',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
                onChanged: (v) => engine.updateUserPreferences(
                  user.copyWith(sourceMicAmbient: v ?? false),
                ),
              ),
            if (owner.sourceInternalAudio)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: user.sourceInternalAudio,
                title: const Text(
                  'Captar áudio interno (pode ser bloqueado por DRM)',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
                onChanged: (v) => engine.updateUserPreferences(
                  user.copyWith(sourceInternalAudio: v ?? false),
                ),
              ),
            if (owner.outputLibras)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: user.outputLibras,
                title: const Text(
                  'Exibir legenda e datilologia em Libras',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
                onChanged: (v) => engine.updateUserPreferences(
                  user.copyWith(outputLibras: v ?? false),
                ),
              ),
            if (owner.outputTts)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: user.outputTts,
                title: const Text(
                  'Ler título e artista em voz alta (TTS)',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
                onChanged: (v) => engine.updateUserPreferences(
                  user.copyWith(outputTts: v ?? false),
                ),
              ),
            if (owner.outputLocalBanner)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: user.outputLocalBanner,
                title: const Text(
                  'Mostrar banner de notificação local',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
                onChanged: (v) => engine.updateUserPreferences(
                  user.copyWith(outputLocalBanner: v ?? false),
                ),
              ),
            if (owner.outputFcmPush)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                value: user.outputFcmPush,
                title: const Text(
                  'Receber push FCM de músicas reconhecidas',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
                onChanged: (v) => engine.updateUserPreferences(
                  user.copyWith(outputFcmPush: v ?? false),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              engine.lastStatusMessage,
              style: const TextStyle(fontSize: 11, color: OmniTheme.slate400),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => engine.testTtsAndLibrasPreview(),
                  icon: const Icon(Icons.volume_up_rounded, size: 15),
                  label: const Text('Testar voz & Libras',
                      style: TextStyle(fontSize: 11.5)),
                ),
                OutlinedButton.icon(
                  onPressed: () => engine.stopTts(),
                  icon: const Icon(Icons.stop_circle_outlined, size: 15),
                  label: const Text('Parar áudio',
                      style: TextStyle(fontSize: 11.5)),
                ),
              ],
            ),
          ],
          if (lastMatch != null || librasPayload != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: OmniTheme.slate950,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: OmniTheme.slate800),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (lastMatch != null)
                    Text(
                      'Última música: ${lastMatch.title} — ${lastMatch.artist}',
                      style: const TextStyle(
                        color: OmniTheme.neonEmerald,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  if (librasPayload != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Legenda (Libras): ${librasPayload.captionText}',
                      style: const TextStyle(color: Colors.white, fontSize: 11.5),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: librasPayload.fingerspellingTokens
                          .take(36)
                          .map(
                            (t) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 3),
                              decoration: BoxDecoration(
                                color: OmniTheme.slate900,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                    color: OmniTheme.alpha(
                                        OmniTheme.neonCyan, 0.35)),
                              ),
                              child: Text(
                                t,
                                style: const TextStyle(
                                  color: OmniTheme.neonCyan,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
