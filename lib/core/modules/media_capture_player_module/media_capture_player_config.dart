import '../../../config/matriz_plugavel_config.dart';

class MediaCapturePlayerConfig {
  final bool enabled;
  final int maxVideoSeconds;
  final int maxAudioSeconds;
  final int imageQuality;
  final bool autoSaveMetadata;

  const MediaCapturePlayerConfig({
    this.enabled = true,
    this.maxVideoSeconds = 60,
    this.maxAudioSeconds = 180,
    this.imageQuality = 88,
    this.autoSaveMetadata = true,
  });

  factory MediaCapturePlayerConfig.fromMatriz(MatrizPlugavelConfig config) {
    final mod = config.modules['media_capture_player_module'];
    final hw = config.modules['hw_camera_gallery_audio'];
    final enabled = mod?.enabled ?? (hw?.enabled ?? true);

    String cred(String key, [String def = '']) {
      final v = (mod?.credentials[key] ?? '').trim();
      return v.isEmpty ? def : v;
    }

    return MediaCapturePlayerConfig(
      enabled: enabled,
      maxVideoSeconds: (int.tryParse(cred('max_video_seconds', '60')) ?? 60).clamp(5, 600),
      maxAudioSeconds: (int.tryParse(cred('max_audio_seconds', '180')) ?? 180).clamp(5, 900),
      imageQuality: (int.tryParse(cred('image_quality', '88')) ?? 88).clamp(20, 100),
      autoSaveMetadata: cred('auto_save_metadata', 'true').toLowerCase() != 'false',
    );
  }
}
