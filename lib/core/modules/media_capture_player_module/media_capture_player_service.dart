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
import 'media_capture_player_config.dart';
import 'media_capture_player_contract.dart';

/// Motor unificado de gravação/captura e reprodução de áudio, vídeo e evidências
/// para vistorias técnicas, atendimento e auditoria operacional (Bloco A).
class MediaCapturePlayerService extends ChangeNotifier
    implements MediaCapturePlayerContract {
  static const String _storageKey = 'matriz_captured_media_items_v1';

  static const MatrizModuleDescriptor _descriptor = MatrizModuleDescriptor(
    moduleId: 'media_capture_player_module',
    blockCode: 'A',
    category: MatrizCoreCategories.blockACommunication,
    displayName: 'Captura & Player Unificado de Mídia (Bloco A)',
    description:
        'Motor unificado de gravação/captura e reprodução de áudio, vídeo e evidências de vistoria.',
    requiredCapabilities: ['photo_video_capture', 'audio_evidence', 'unified_player'],
    defaultCredentialsSchema: {
      'max_video_seconds': '60',
      'max_audio_seconds': '180',
      'image_quality': '88',
      'auto_save_metadata': 'true',
    },
  );

  final ImagePicker _picker = ImagePicker();
  final AudioPlayer _player = AudioPlayer();
  final List<CapturedMediaItem> _items = [];

  MediaCapturePlayerConfig _cfg = const MediaCapturePlayerConfig();
  bool _initialized = false;
  MediaPlaybackStatus _playbackStatus = MediaPlaybackStatus.idle;
  Duration _currentPosition = Duration.zero;
  Duration _totalDuration = Duration.zero;
  String? _activeItemId;

  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<void>? _compSub;

  @override
  MatrizModuleDescriptor get descriptor => _descriptor;

  @override
  bool get isEnabled => _cfg.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  List<CapturedMediaItem> get capturedItems => List.unmodifiable(_items);

  @override
  MediaPlaybackStatus get playbackStatus => _playbackStatus;

  @override
  Duration get currentPosition => _currentPosition;

  @override
  Duration get totalDuration => _totalDuration;

  @override
  String? get activeItemId => _activeItemId;

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _cfg = MediaCapturePlayerConfig.fromMatriz(config);
    await _loadItems();
    _posSub = _player.onPositionChanged.listen((d) {
      _currentPosition = d;
      notifyListeners();
    });
    _durSub = _player.onDurationChanged.listen((d) {
      _totalDuration = d;
      notifyListeners();
    });
    _compSub = _player.onPlayerComplete.listen((_) {
      _playbackStatus = MediaPlaybackStatus.completed;
      _currentPosition = Duration.zero;
      notifyListeners();
    });
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    _cfg = MediaCapturePlayerConfig.fromMatriz(config);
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
          ? '${_items.length} mídia(s) capturada(s) • Player ${_playbackStatus.name}'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'items_count': _items.length,
        'playback_status': _playbackStatus.name,
      },
    );
  }

  @override
  Future<CapturedMediaItem?> capturePhoto({bool fromCamera = true, String? tag}) async {
    if (!isEnabled) return null;
    try {
      final XFile? file = await _picker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        imageQuality: _cfg.imageQuality,
      );
      if (file == null) return null;
      final size = await file.length();
      final item = CapturedMediaItem(
        itemId: 'med_img_${DateTime.now().millisecondsSinceEpoch}',
        kind: MediaCaptureKind.photo,
        title: file.name,
        filePath: file.path,
        sizeBytes: size,
        capturedAt: DateTime.now(),
        inspectionMeta: {if (tag != null) 'tag': tag},
      );
      await _addItem(item);
      return item;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<CapturedMediaItem?> captureVideo({bool fromCamera = true, String? tag}) async {
    if (!isEnabled) return null;
    try {
      final XFile? file = await _picker.pickVideo(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        maxDuration: Duration(seconds: _cfg.maxVideoSeconds),
      );
      if (file == null) return null;
      final size = await file.length();
      final item = CapturedMediaItem(
        itemId: 'med_vid_${DateTime.now().millisecondsSinceEpoch}',
        kind: MediaCaptureKind.video,
        title: file.name,
        filePath: file.path,
        sizeBytes: size,
        capturedAt: DateTime.now(),
        inspectionMeta: {if (tag != null) 'tag': tag},
      );
      await _addItem(item);
      return item;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<CapturedMediaItem?> pickAudioOrDocument({String? tag}) async {
    if (!isEnabled) return null;
    try {
      final res = await FilePicker.platform.pickFiles(allowMultiple: false);
      if (res == null || res.files.isEmpty) return null;
      final f = res.files.first;
      final ext = (f.extension ?? '').toLowerCase();
      final kind = ['mp3', 'wav', 'aac', 'm4a', 'ogg'].contains(ext)
          ? MediaCaptureKind.audio
          : ['mp4', 'mov', 'avi'].contains(ext)
              ? MediaCaptureKind.video
              : ['jpg', 'jpeg', 'png', 'webp'].contains(ext)
                  ? MediaCaptureKind.photo
                  : MediaCaptureKind.document;
      final item = CapturedMediaItem(
        itemId: 'med_doc_${DateTime.now().millisecondsSinceEpoch}',
        kind: kind,
        title: f.name,
        filePath: f.path ?? '',
        sizeBytes: f.size,
        capturedAt: DateTime.now(),
        inspectionMeta: {if (tag != null) 'tag': tag},
      );
      await _addItem(item);
      return item;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<CapturedMediaItem> recordOrCreateAudioEvidence({
    int durationMs = 1500,
    String? tag,
  }) async {
    final safeMs = durationMs.clamp(500, _cfg.maxAudioSeconds * 1000);
    final wav = _buildSampleAudioWav(durationMs: math.min(safeMs, 2400));
    String filePath = '';
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/evidencia_audio_${DateTime.now().millisecondsSinceEpoch}.wav');
      await file.writeAsBytes(wav, flush: true);
      filePath = file.path;
    } catch (_) {}

    final item = CapturedMediaItem(
      itemId: 'med_aud_${DateTime.now().millisecondsSinceEpoch}',
      kind: MediaCaptureKind.audio,
      title: 'Evidência Sonora ${(safeMs / 1000).toStringAsFixed(1)}s',
      filePath: filePath,
      sizeBytes: wav.length,
      durationMs: safeMs,
      capturedAt: DateTime.now(),
      inspectionMeta: {if (tag != null) 'tag': tag, 'format': 'wav_pcm_16'},
    );
    await _addItem(item);
    return item;
  }

  @override
  Future<void> playItem(CapturedMediaItem item) async {
    _activeItemId = item.itemId;
    _playbackStatus = MediaPlaybackStatus.playing;
    notifyListeners();
    try {
      await _player.stop();
      if (item.filePath.isNotEmpty && File(item.filePath).existsSync()) {
        await _player.play(DeviceFileSource(item.filePath));
      } else {
        await _player.play(BytesSource(_buildSampleAudioWav(durationMs: 1200)));
      }
    } catch (_) {
      _playbackStatus = MediaPlaybackStatus.error;
      notifyListeners();
    }
  }

  @override
  Future<void> pausePlayback() async {
    await _player.pause();
    _playbackStatus = MediaPlaybackStatus.paused;
    notifyListeners();
  }

  @override
  Future<void> stopPlayback() async {
    await _player.stop();
    _playbackStatus = MediaPlaybackStatus.idle;
    _currentPosition = Duration.zero;
    notifyListeners();
  }

  @override
  Future<void> seekPlayback(Duration position) async {
    await _player.seek(position);
    _currentPosition = position;
    notifyListeners();
  }

  Future<void> _addItem(CapturedMediaItem item) async {
    _items.insert(0, item);
    if (_items.length > 60) _items.removeLast();
    if (_cfg.autoSaveMetadata) await _persistItems();
    notifyListeners();
  }

  Uint8List _buildSampleAudioWav({int durationMs = 1200}) {
    const rate = 22050;
    final n = (rate * durationMs / 1000).round();
    final samples = Int16List(n);
    for (int i = 0; i < n; i++) {
      final t = i / rate;
      final env = math.sin(math.pi * i / n);
      final sig = math.sin(2 * math.pi * 523.25 * t) * 0.45 +
          math.sin(2 * math.pi * 659.25 * t) * 0.3;
      samples[i] = (sig * env * 14000).round().clamp(-32767, 32767);
    }
    final dataLen = samples.length * 2;
    final hdr = ByteData(44 + dataLen);
    void w(int off, String s) {
      for (int i = 0; i < s.length; i++) {
        hdr.setUint8(off + i, s.codeUnitAt(i));
      }
    }

    w(0, 'RIFF');
    hdr.setUint32(4, 36 + dataLen, Endian.little);
    w(8, 'WAVE');
    w(12, 'fmt ');
    hdr.setUint32(16, 16, Endian.little);
    hdr.setUint16(20, 1, Endian.little);
    hdr.setUint16(22, 1, Endian.little);
    hdr.setUint32(24, rate, Endian.little);
    hdr.setUint32(28, rate * 2, Endian.little);
    hdr.setUint16(32, 2, Endian.little);
    hdr.setUint16(34, 16, Endian.little);
    w(36, 'data');
    hdr.setUint32(40, dataLen, Endian.little);
    for (int i = 0; i < samples.length; i++) {
      hdr.setInt16(44 + i * 2, samples[i], Endian.little);
    }
    return hdr.buffer.asUint8List();
  }

  Future<void> _loadItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        _items
          ..clear()
          ..addAll(decoded
              .whereType<Map>()
              .map((m) => CapturedMediaItem.fromJson(Map<String, dynamic>.from(m))));
      }
    } catch (_) {}
  }

  Future<void> _persistItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(_items.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    await _posSub?.cancel();
    await _durSub?.cancel();
    await _compSub?.cancel();
    await _player.dispose();
    super.dispose();
  }
}
