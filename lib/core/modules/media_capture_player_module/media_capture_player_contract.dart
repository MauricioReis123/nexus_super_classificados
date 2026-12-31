import '../matriz_module_contract.dart';

enum MediaCaptureKind {
  photo,
  video,
  audio,
  document,
}

enum MediaPlaybackStatus {
  idle,
  playing,
  paused,
  completed,
  error,
}

class CapturedMediaItem {
  final String itemId;
  final MediaCaptureKind kind;
  final String title;
  final String filePath;
  final int sizeBytes;
  final int durationMs;
  final DateTime capturedAt;
  final Map<String, dynamic> inspectionMeta;

  const CapturedMediaItem({
    required this.itemId,
    required this.kind,
    required this.title,
    required this.filePath,
    this.sizeBytes = 0,
    this.durationMs = 0,
    required this.capturedAt,
    this.inspectionMeta = const {},
  });

  Map<String, dynamic> toJson() => {
        'item_id': itemId,
        'kind': kind.name,
        'title': title,
        'file_path': filePath,
        'size_bytes': sizeBytes,
        'duration_ms': durationMs,
        'captured_at': capturedAt.toIso8601String(),
        'inspection_meta': inspectionMeta,
      };

  factory CapturedMediaItem.fromJson(Map<String, dynamic> json) =>
      CapturedMediaItem(
        itemId: (json['item_id'] ?? '').toString(),
        kind: MediaCaptureKind.values.firstWhere(
          (e) => e.name == (json['kind'] ?? 'photo').toString(),
          orElse: () => MediaCaptureKind.photo,
        ),
        title: (json['title'] ?? 'evidencia').toString(),
        filePath: (json['file_path'] ?? '').toString(),
        sizeBytes: (json['size_bytes'] is num) ? (json['size_bytes'] as num).toInt() : 0,
        durationMs: (json['duration_ms'] is num) ? (json['duration_ms'] as num).toInt() : 0,
        capturedAt: DateTime.tryParse((json['captured_at'] ?? '').toString()) ?? DateTime.now(),
        inspectionMeta: (json['inspection_meta'] is Map)
            ? Map<String, dynamic>.from(json['inspection_meta'] as Map)
            : const {},
      );
}

abstract class MediaCapturePlayerContract extends MatrizCoreModuleContract {
  List<CapturedMediaItem> get capturedItems;
  MediaPlaybackStatus get playbackStatus;
  Duration get currentPosition;
  Duration get totalDuration;
  String? get activeItemId;

  Future<CapturedMediaItem?> capturePhoto({bool fromCamera = true, String? tag});
  Future<CapturedMediaItem?> captureVideo({bool fromCamera = true, String? tag});
  Future<CapturedMediaItem?> pickAudioOrDocument({String? tag});
  Future<CapturedMediaItem> recordOrCreateAudioEvidence({int durationMs = 1500, String? tag});
  Future<void> playItem(CapturedMediaItem item);
  Future<void> pausePlayback();
  Future<void> stopPlayback();
  Future<void> seekPlayback(Duration position);
}
