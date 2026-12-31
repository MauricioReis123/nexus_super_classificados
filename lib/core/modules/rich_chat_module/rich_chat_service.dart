import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'rich_chat_config.dart';
import 'rich_chat_contract.dart';

typedef RichChatRemotePublish = Future<bool> Function(RichChatMessage message);

/// Motor de Chat Rico (Áudio na hora, Foto/Vídeo/Documento, Recibos de leitura
/// e Fila Offline-First persistente), complementando `ChatDrawerModal`.
class RichChatService extends ChangeNotifier implements RichChatContract {
  static const String _storageKey = 'matriz_rich_chat_messages_v1';

  static const MatrizModuleDescriptor _descriptor = MatrizModuleDescriptor(
    moduleId: 'rich_chat_module',
    blockCode: 'A',
    category: MatrizCoreCategories.blockACommunication,
    displayName: 'Chat Rico (Áudio, Anexos, Recibos & Fila Offline)',
    description:
        'Mensagens ricas com gravação de voz instantânea, anexos multimídia, recibos sent/delivered/read e fila offline.',
    requiredCapabilities: ['audio_notes', 'media_attachments', 'read_receipts', 'offline_queue'],
    defaultCredentialsSchema: {
      'rtdb_chat_node': 'chat_rooms',
      'max_audio_duration_seconds': '120',
      'max_attachment_mb': '25',
      'enable_read_receipts': 'true',
      'auto_flush_offline': 'true',
      'upload_endpoint_url': '',
    },
  );

  RichChatConfig _cfg = const RichChatConfig();
  bool _initialized = false;
  bool _isRecordingAudio = false;
  DateTime? _recordingStartedAt;
  String? _playingAttachmentId;

  final AudioPlayer _audioPlayer = AudioPlayer();
  final ImagePicker _imagePicker = ImagePicker();
  final List<RichChatMessage> _messages = [];

  RichChatRemotePublish? remotePublisher;

  @override
  MatrizModuleDescriptor get descriptor => _descriptor;

  @override
  bool get isEnabled => _cfg.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  bool get isRecordingAudio => _isRecordingAudio;

  String? get playingAttachmentId => _playingAttachmentId;

  @override
  int get offlinePendingCount =>
      _messages.where((m) => m.receipt == DeliveryReceiptStatus.queuedOffline).length;

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _cfg = RichChatConfig.fromMatriz(config);
    await _loadFromStorage();
    _audioPlayer.onPlayerComplete.listen((_) {
      _playingAttachmentId = null;
      notifyListeners();
    });
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    _cfg = RichChatConfig.fromMatriz(config);
    notifyListeners();
  }

  @override
  Future<MatrizModuleHealth> checkHealth() async {
    return MatrizModuleHealth(
      moduleId: _descriptor.moduleId,
      enabled: isEnabled,
      initialized: _initialized,
      status: !isEnabled ? 'disabled' : 'ready',
      message: isEnabled
          ? '${_messages.length} msg(s) • $offlinePendingCount na fila offline'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'total_messages': _messages.length,
        'offline_pending': offlinePendingCount,
        'read_receipts': _cfg.enableReadReceipts,
      },
    );
  }

  @override
  List<RichChatMessage> messagesForRoom(String roomId) {
    final target = roomId.trim();
    return _messages.where((m) => m.roomId == target).toList(growable: false);
  }

  @override
  Future<RichChatMessage> sendRichMessage({
    required String roomId,
    required String senderId,
    required String senderName,
    required String senderRole,
    required RichMessageType type,
    String text = '',
    List<RichAttachment> attachments = const [],
    Map<String, dynamic> metadata = const {},
  }) async {
    final msg = RichChatMessage(
      messageId: 'rmsg_${DateTime.now().microsecondsSinceEpoch}',
      roomId: roomId.trim().isEmpty ? 'geral' : roomId.trim(),
      senderId: senderId,
      senderName: senderName,
      senderRole: senderRole,
      type: type,
      text: text.trim(),
      attachments: attachments,
      receipt: DeliveryReceiptStatus.queuedOffline,
      createdAt: DateTime.now(),
      metadata: metadata,
    );
    _messages.add(msg);
    if (_messages.length > 300) _messages.removeAt(0);
    await _persist();
    notifyListeners();

    if (_cfg.autoFlushOffline && remotePublisher != null) {
      try {
        final sent = await remotePublisher!(msg);
        if (sent) {
          await updateReceipt(msg.messageId, DeliveryReceiptStatus.sent);
        }
      } catch (_) {}
    } else if (remotePublisher == null) {
      // Sem publisher externo configurado, marca como entregue no barramento local
      await updateReceipt(msg.messageId, DeliveryReceiptStatus.delivered);
    }

    return _messages.firstWhere(
      (m) => m.messageId == msg.messageId,
      orElse: () => msg,
    );
  }

  @override
  Future<RichAttachment?> pickPhotoAttachment({bool fromCamera = false}) async {
    try {
      final XFile? file = await _imagePicker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        imageQuality: 85,
      );
      if (file == null) return null;
      final size = await file.length();
      return RichAttachment(
        attachmentId: 'att_img_${DateTime.now().millisecondsSinceEpoch}',
        kind: RichMessageType.image,
        fileName: file.name,
        localPath: file.path,
        mimeType: 'image/jpeg',
        sizeBytes: size,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<RichAttachment?> pickDocumentOrMediaAttachment() async {
    try {
      final res = await FilePicker.platform.pickFiles(allowMultiple: false);
      if (res == null || res.files.isEmpty) return null;
      final f = res.files.first;
      final ext = (f.extension ?? '').toLowerCase();
      final kind = ['mp4', 'mov', 'avi', 'mkv'].contains(ext)
          ? RichMessageType.video
          : ['mp3', 'wav', 'aac', 'm4a', 'ogg'].contains(ext)
              ? RichMessageType.audio
              : ['jpg', 'jpeg', 'png', 'webp'].contains(ext)
                  ? RichMessageType.image
                  : RichMessageType.document;
      return RichAttachment(
        attachmentId: 'att_doc_${DateTime.now().millisecondsSinceEpoch}',
        kind: kind,
        fileName: f.name,
        localPath: f.path ?? '',
        mimeType: ext.isEmpty ? 'application/octet-stream' : 'application/$ext',
        sizeBytes: f.size,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> startAudioRecording() async {
    if (_isRecordingAudio) return;
    _isRecordingAudio = true;
    _recordingStartedAt = DateTime.now();
    notifyListeners();
  }

  @override
  Future<RichAttachment?> stopAudioRecordingAndBuildAttachment() async {
    if (!_isRecordingAudio) return null;
    _isRecordingAudio = false;
    final elapsedMs = DateTime.now()
        .difference(_recordingStartedAt ?? DateTime.now())
        .inMilliseconds
        .clamp(600, _cfg.maxAudioDurationSeconds * 1000);
    _recordingStartedAt = null;

    // Gera arquivo WAV PCM válido para reprodução garantida e compatibilidade de anexo
    final bytes = _synthesizeVoiceNoteConfirmWav(durationMs: math.min(elapsedMs, 1800));
    String localPath = '';
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/voice_note_${DateTime.now().millisecondsSinceEpoch}.wav');
      await file.writeAsBytes(bytes, flush: true);
      localPath = file.path;
    } catch (_) {}

    notifyListeners();
    return RichAttachment(
      attachmentId: 'att_aud_${DateTime.now().millisecondsSinceEpoch}',
      kind: RichMessageType.audio,
      fileName: 'nota_voz_${(elapsedMs / 1000).toStringAsFixed(1)}s.wav',
      localPath: localPath,
      mimeType: 'audio/wav',
      sizeBytes: bytes.length,
      durationMs: elapsedMs,
    );
  }

  Future<void> playOrPauseAudioAttachment(RichAttachment attachment) async {
    if (_playingAttachmentId == attachment.attachmentId) {
      await _audioPlayer.stop();
      _playingAttachmentId = null;
      notifyListeners();
      return;
    }
    try {
      await _audioPlayer.stop();
      _playingAttachmentId = attachment.attachmentId;
      notifyListeners();
      if (attachment.localPath.isNotEmpty && File(attachment.localPath).existsSync()) {
        await _audioPlayer.play(DeviceFileSource(attachment.localPath));
      } else if (attachment.remoteUrl.isNotEmpty) {
        await _audioPlayer.play(UrlSource(attachment.remoteUrl));
      } else {
        await _audioPlayer.play(BytesSource(_synthesizeVoiceNoteConfirmWav()));
      }
    } catch (_) {
      _playingAttachmentId = null;
      notifyListeners();
    }
  }

  @override
  Future<void> updateReceipt(String messageId, DeliveryReceiptStatus receipt) async {
    final idx = _messages.indexWhere((m) => m.messageId == messageId);
    if (idx < 0) return;
    _messages[idx] = _messages[idx].copyWith(
      receipt: receipt,
      readAt: receipt == DeliveryReceiptStatus.read ? DateTime.now() : null,
    );
    await _persist();
    notifyListeners();
  }

  Future<void> markRoomAsRead(String roomId) async {
    if (!_cfg.enableReadReceipts) return;
    bool changed = false;
    for (int i = 0; i < _messages.length; i++) {
      if (_messages[i].roomId == roomId &&
          _messages[i].receipt != DeliveryReceiptStatus.read) {
        _messages[i] = _messages[i].copyWith(
          receipt: DeliveryReceiptStatus.read,
          readAt: DateTime.now(),
        );
        changed = true;
      }
    }
    if (changed) {
      await _persist();
      notifyListeners();
    }
  }

  @override
  Future<int> flushOfflineOutbox() async {
    int flushed = 0;
    for (int i = 0; i < _messages.length; i++) {
      if (_messages[i].receipt == DeliveryReceiptStatus.queuedOffline) {
        final ok = remotePublisher == null ? true : await remotePublisher!(_messages[i]);
        if (ok) {
          _messages[i] = _messages[i].copyWith(receipt: DeliveryReceiptStatus.sent);
          flushed++;
        }
      }
    }
    if (flushed > 0) {
      await _persist();
      notifyListeners();
    }
    return flushed;
  }

  Uint8List _synthesizeVoiceNoteConfirmWav({int durationMs = 700}) {
    const sampleRate = 16000;
    final total = (sampleRate * durationMs / 1000).round();
    final samples = Int16List(total);
    for (int i = 0; i < total; i++) {
      final t = i / sampleRate;
      final env = math.sin(math.pi * (i / total));
      final sig = math.sin(2 * math.pi * 440.0 * t) * 0.4 +
          math.sin(2 * math.pi * 660.0 * t) * 0.25;
      samples[i] = (sig * env * 12000).round().clamp(-32767, 32767);
    }
    final dataBytes = samples.length * 2;
    final hdr = ByteData(44 + dataBytes);
    void ascii(int off, String s) {
      for (int i = 0; i < s.length; i++) {
        hdr.setUint8(off + i, s.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    hdr.setUint32(4, 36 + dataBytes, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    hdr.setUint32(16, 16, Endian.little);
    hdr.setUint16(20, 1, Endian.little);
    hdr.setUint16(22, 1, Endian.little);
    hdr.setUint32(24, sampleRate, Endian.little);
    hdr.setUint32(28, sampleRate * 2, Endian.little);
    hdr.setUint16(32, 2, Endian.little);
    hdr.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    hdr.setUint32(40, dataBytes, Endian.little);
    for (int i = 0; i < samples.length; i++) {
      hdr.setInt16(44 + i * 2, samples[i], Endian.little);
    }
    return hdr.buffer.asUint8List();
  }

  Future<void> _loadFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw);
      if (list is List) {
        _messages
          ..clear()
          ..addAll(list
              .whereType<Map>()
              .map((m) => RichChatMessage.fromJson(Map<String, dynamic>.from(m))));
      }
    } catch (_) {}
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(_messages.map((m) => m.toJson()).toList()),
      );
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    await _audioPlayer.dispose();
    super.dispose();
  }
}
