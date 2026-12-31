import '../matriz_module_contract.dart';

enum RichMessageType {
  text,
  audio,
  image,
  video,
  document,
  location,
  system,
}

enum DeliveryReceiptStatus {
  queuedOffline,
  sent,
  delivered,
  read,
}

class RichAttachment {
  final String attachmentId;
  final RichMessageType kind;
  final String fileName;
  final String localPath;
  final String remoteUrl;
  final String mimeType;
  final int sizeBytes;
  final int durationMs;

  const RichAttachment({
    required this.attachmentId,
    required this.kind,
    required this.fileName,
    this.localPath = '',
    this.remoteUrl = '',
    this.mimeType = 'application/octet-stream',
    this.sizeBytes = 0,
    this.durationMs = 0,
  });

  Map<String, dynamic> toJson() => {
        'attachment_id': attachmentId,
        'kind': kind.name,
        'file_name': fileName,
        'local_path': localPath,
        'remote_url': remoteUrl,
        'mime_type': mimeType,
        'size_bytes': sizeBytes,
        'duration_ms': durationMs,
      };

  factory RichAttachment.fromJson(Map<String, dynamic> json) => RichAttachment(
        attachmentId: (json['attachment_id'] ?? '').toString(),
        kind: RichMessageType.values.firstWhere(
          (e) => e.name == (json['kind'] ?? 'document').toString(),
          orElse: () => RichMessageType.document,
        ),
        fileName: (json['file_name'] ?? 'anexo').toString(),
        localPath: (json['local_path'] ?? '').toString(),
        remoteUrl: (json['remote_url'] ?? '').toString(),
        mimeType: (json['mime_type'] ?? 'application/octet-stream').toString(),
        sizeBytes: (json['size_bytes'] is num) ? (json['size_bytes'] as num).toInt() : 0,
        durationMs: (json['duration_ms'] is num) ? (json['duration_ms'] as num).toInt() : 0,
      );
}

class RichChatMessage {
  final String messageId;
  final String roomId;
  final String senderId;
  final String senderName;
  final String senderRole;
  final RichMessageType type;
  final String text;
  final List<RichAttachment> attachments;
  final DeliveryReceiptStatus receipt;
  final DateTime createdAt;
  final DateTime? readAt;
  final Map<String, dynamic> metadata;

  const RichChatMessage({
    required this.messageId,
    required this.roomId,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.type,
    required this.text,
    this.attachments = const [],
    this.receipt = DeliveryReceiptStatus.queuedOffline,
    required this.createdAt,
    this.readAt,
    this.metadata = const {},
  });

  RichChatMessage copyWith({
    DeliveryReceiptStatus? receipt,
    DateTime? readAt,
    List<RichAttachment>? attachments,
  }) =>
      RichChatMessage(
        messageId: messageId,
        roomId: roomId,
        senderId: senderId,
        senderName: senderName,
        senderRole: senderRole,
        type: type,
        text: text,
        attachments: attachments ?? this.attachments,
        receipt: receipt ?? this.receipt,
        createdAt: createdAt,
        readAt: readAt ?? this.readAt,
        metadata: metadata,
      );

  Map<String, dynamic> toJson() => {
        'message_id': messageId,
        'room_id': roomId,
        'sender_id': senderId,
        'sender_name': senderName,
        'sender_role': senderRole,
        'type': type.name,
        'text': text,
        'attachments': attachments.map((e) => e.toJson()).toList(),
        'receipt': receipt.name,
        'created_at': createdAt.toIso8601String(),
        if (readAt != null) 'read_at': readAt!.toIso8601String(),
        'metadata': metadata,
      };

  factory RichChatMessage.fromJson(Map<String, dynamic> json) => RichChatMessage(
        messageId: (json['message_id'] ?? '').toString(),
        roomId: (json['room_id'] ?? 'global').toString(),
        senderId: (json['sender_id'] ?? '').toString(),
        senderName: (json['sender_name'] ?? 'Usuário').toString(),
        senderRole: (json['sender_role'] ?? 'operator').toString(),
        type: RichMessageType.values.firstWhere(
          (e) => e.name == (json['type'] ?? 'text').toString(),
          orElse: () => RichMessageType.text,
        ),
        text: (json['text'] ?? '').toString(),
        attachments: (json['attachments'] is List)
            ? (json['attachments'] as List)
                .whereType<Map>()
                .map((m) => RichAttachment.fromJson(Map<String, dynamic>.from(m)))
                .toList()
            : const [],
        receipt: DeliveryReceiptStatus.values.firstWhere(
          (e) => e.name == (json['receipt'] ?? 'sent').toString(),
          orElse: () => DeliveryReceiptStatus.sent,
        ),
        createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ?? DateTime.now(),
        readAt: json['read_at'] != null
            ? DateTime.tryParse(json['read_at'].toString())
            : null,
        metadata: (json['metadata'] is Map)
            ? Map<String, dynamic>.from(json['metadata'] as Map)
            : const {},
      );
}

abstract class RichChatContract extends MatrizCoreModuleContract {
  List<RichChatMessage> messagesForRoom(String roomId);
  int get offlinePendingCount;
  bool get isRecordingAudio;

  Future<RichChatMessage> sendRichMessage({
    required String roomId,
    required String senderId,
    required String senderName,
    required String senderRole,
    required RichMessageType type,
    String text = '',
    List<RichAttachment> attachments = const [],
    Map<String, dynamic> metadata = const {},
  });

  Future<RichAttachment?> pickPhotoAttachment({bool fromCamera = false});
  Future<RichAttachment?> pickDocumentOrMediaAttachment();
  Future<void> startAudioRecording();
  Future<RichAttachment?> stopAudioRecordingAndBuildAttachment();
  Future<void> updateReceipt(String messageId, DeliveryReceiptStatus receipt);
  Future<int> flushOfflineOutbox();
}
