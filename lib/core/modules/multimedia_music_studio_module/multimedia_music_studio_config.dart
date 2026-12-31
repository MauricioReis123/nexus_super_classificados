import '../../../config/matriz_plugavel_config.dart';

class MultimediaMusicStudioConfig {
  final bool enabled;
  final int defaultBpm;
  final String defaultTimeSignature;
  final int defaultSampleRate;
  final String defaultKeySignature;
  final int maxTracks;
  final String aiMusicEndpoint;

  const MultimediaMusicStudioConfig({
    this.enabled = true,
    this.defaultBpm = 112,
    this.defaultTimeSignature = '4/4',
    this.defaultSampleRate = 22050,
    this.defaultKeySignature = 'C',
    this.maxTracks = 16,
    this.aiMusicEndpoint = '',
  });

  factory MultimediaMusicStudioConfig.fromMatriz(MatrizPlugavelConfig config) {
    final mod = config.modules['multimedia_music_studio_module'];
    final enabled = mod?.enabled ?? true;

    String cred(String key, [String def = '']) {
      final v = (mod?.credentials[key] ?? '').trim();
      return v.isEmpty ? def : v;
    }

    return MultimediaMusicStudioConfig(
      enabled: enabled,
      defaultBpm: (int.tryParse(cred('default_bpm', '112')) ?? 112).clamp(40, 240),
      defaultTimeSignature: cred('default_time_signature', '4/4'),
      defaultSampleRate:
          (int.tryParse(cred('default_sample_rate', '22050')) ?? 22050).clamp(8000, 48000),
      defaultKeySignature: cred('default_key_signature', 'C'),
      maxTracks: (int.tryParse(cred('max_tracks', '16')) ?? 16).clamp(2, 64),
      aiMusicEndpoint: cred('ai_music_endpoint'),
    );
  }
}
