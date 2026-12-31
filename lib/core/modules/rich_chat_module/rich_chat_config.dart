import '../../../config/matriz_plugavel_config.dart';

class RichChatConfig {
  final bool enabled;
  final String rtdbChatNode;
  final int maxAudioDurationSeconds;
  final int maxAttachmentMb;
  final bool enableReadReceipts;
  final bool autoFlushOffline;
  final String uploadEndpointUrl;

  const RichChatConfig({
    this.enabled = true,
    this.rtdbChatNode = 'chat_rooms',
    this.maxAudioDurationSeconds = 120,
    this.maxAttachmentMb = 25,
    this.enableReadReceipts = true,
    this.autoFlushOffline = true,
    this.uploadEndpointUrl = '',
  });

  factory RichChatConfig.fromMatriz(MatrizPlugavelConfig config) {
    final mod = config.modules['rich_chat_module'];
    final baseChat = config.modules['comm_realtime_chat'];
    final enabled = mod?.enabled ?? (baseChat?.enabled ?? true);

    String cred(String key, [String def = '']) {
      final v = (mod?.credentials[key] ?? '').trim();
      if (v.isNotEmpty) return v;
      final b = (baseChat?.credentials[key] ?? '').trim();
      return b.isEmpty ? def : b;
    }

    return RichChatConfig(
      enabled: enabled,
      rtdbChatNode: cred('rtdb_chat_node', 'chat_rooms'),
      maxAudioDurationSeconds:
          (int.tryParse(cred('max_audio_duration_seconds', '120')) ?? 120).clamp(10, 600),
      maxAttachmentMb: (int.tryParse(cred('max_attachment_mb', '25')) ?? 25).clamp(1, 200),
      enableReadReceipts: cred('enable_read_receipts', 'true').toLowerCase() != 'false',
      autoFlushOffline: cred('auto_flush_offline', 'true').toLowerCase() != 'false',
      uploadEndpointUrl: cred('upload_endpoint_url'),
    );
  }
}
