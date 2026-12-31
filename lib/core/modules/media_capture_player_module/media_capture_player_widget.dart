import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'media_capture_player_contract.dart';
import 'media_capture_player_service.dart';

/// Painel visual Neon Luxuoso para Captura & Player Unificado de Mídia (Bloco A).
class MediaCapturePlayerControlCard extends StatelessWidget {
  final MediaCapturePlayerService service;

  const MediaCapturePlayerControlCard({super.key, required this.service});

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
                Icon(Icons.perm_media_rounded, color: muted, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Captura & Player de Mídia (Bloco A) desplugado.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }

        final isPlaying = service.playbackStatus == MediaPlaybackStatus.playing;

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
                  Icon(Icons.perm_media_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bloco A • Captura & Player de Mídia',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  OmniPillBadge(
                    text: '${service.capturedItems.length} EVIDÊNCIAS',
                    color: accent,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => service.capturePhoto(fromCamera: true, tag: 'vistoria'),
                    icon: const Icon(Icons.photo_camera_rounded, size: 15),
                    label: const Text('Foto'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => service.captureVideo(fromCamera: true, tag: 'vistoria'),
                    icon: const Icon(Icons.videocam_rounded, size: 15),
                    label: const Text('Vídeo'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => service.recordOrCreateAudioEvidence(tag: 'audio_vistoria'),
                    icon: const Icon(Icons.graphic_eq_rounded, size: 15),
                    label: const Text('Áudio Evidência'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => service.pickAudioOrDocument(tag: 'arquivo'),
                    icon: const Icon(Icons.folder_open_rounded, size: 15),
                    label: const Text('Arquivo'),
                  ),
                ],
              ),
              if (service.capturedItems.isNotEmpty) ...[
                const SizedBox(height: 8),
                ...service.capturedItems.take(3).map(
                      (item) => Row(
                        children: [
                          Icon(
                            item.kind == MediaCaptureKind.video
                                ? Icons.movie_rounded
                                : item.kind == MediaCaptureKind.audio
                                    ? Icons.audiotrack_rounded
                                    : Icons.image_rounded,
                            size: 16,
                            color: accent,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                          if (item.kind == MediaCaptureKind.audio)
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: Icon(
                                (isPlaying && service.activeItemId == item.itemId)
                                    ? Icons.stop_circle_rounded
                                    : Icons.play_circle_rounded,
                                size: 18,
                                color: OmniTheme.neonEmerald,
                              ),
                              onPressed: () {
                                if (isPlaying && service.activeItemId == item.itemId) {
                                  service.stopPlayback();
                                } else {
                                  service.playItem(item);
                                }
                              },
                            ),
                        ],
                      ),
                    ),
              ],
            ],
          ),
        );
      },
    );
  }
}
