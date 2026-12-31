import 'package:flutter/foundation.dart';
import '../core/modules/media_capture_player_module/media_capture_player_contract.dart';
import '../core/modules/media_capture_player_module/media_capture_player_service.dart';

class MediaPlaybackMarker {
  final String id;
  final String label;
  final Duration position;

  const MediaPlaybackMarker({
    required this.id,
    required this.label,
    required this.position,
  });
}

class MediaPlaylistEntry {
  final String id;
  final String title;
  final String pathOrUrl;
  final String captionSubtitle;
  final MediaCaptureKind kind;
  final List<MediaPlaybackMarker> markers;

  const MediaPlaylistEntry({
    required this.id,
    required this.title,
    required this.pathOrUrl,
    this.captionSubtitle = '',
    this.kind = MediaCaptureKind.audio,
    this.markers = const [],
  });
}

/// Serviço 02 — Player de Mídia e Conteúdos Interativos (vídeo, áudio, streams,
/// galerias, legendas, marcadores e progresso) compondo `MediaCapturePlayerService` sem duplicação.
class MediaPlayerService extends ChangeNotifier {
  final MediaCapturePlayerService _capturePlayer;

  final List<MediaPlaylistEntry> _playlist = [];
  int _currentIndex = -1;
  bool _isLooping = false;
  double _playbackRate = 1.0;

  MediaPlayerService(this._capturePlayer);

  List<CapturedMediaItem> get capturedItems => _capturePlayer.capturedItems;
  List<MediaPlaylistEntry> get playlist => List.unmodifiable(_playlist);
  int get currentIndex => _currentIndex;
  MediaPlaylistEntry? get currentEntry =>
      (_currentIndex >= 0 && _currentIndex < _playlist.length)
          ? _playlist[_currentIndex]
          : null;
  MediaPlaybackStatus get playbackStatus => _capturePlayer.playbackStatus;
  Duration get currentPosition => _capturePlayer.currentPosition;
  Duration get totalDuration => _capturePlayer.totalDuration;
  bool get isLooping => _isLooping;
  double get playbackRate => _playbackRate;

  void setPlaylist(List<MediaPlaylistEntry> entries, {int startIndex = 0}) {
    _playlist
      ..clear()
      ..addAll(entries);
    _currentIndex = entries.isEmpty
        ? -1
        : startIndex.clamp(0, entries.length - 1);
    notifyListeners();
  }

  Future<void> playItemById(String itemId) async {
    CapturedMediaItem? target;
    for (final it in _capturePlayer.capturedItems) {
      if (it.itemId == itemId) {
        target = it;
        break;
      }
    }
    target ??= CapturedMediaItem(
      itemId: itemId,
      kind: MediaCaptureKind.audio,
      title: itemId,
      filePath: '',
      capturedAt: DateTime.now(),
    );
    await _capturePlayer.playItem(target);
    notifyListeners();
  }

  Future<void> playEntryAt(int index) async {
    if (index < 0 || index >= _playlist.length) return;
    _currentIndex = index;
    final entry = _playlist[index];
    await _capturePlayer.playItem(
      CapturedMediaItem(
        itemId: entry.id,
        kind: entry.kind,
        title: entry.title,
        filePath: entry.pathOrUrl,
        capturedAt: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  Future<void> pause() async {
    await _capturePlayer.pausePlayback();
    notifyListeners();
  }

  Future<void> stop() async {
    await _capturePlayer.stopPlayback();
    notifyListeners();
  }

  Future<void> next() async {
    if (_playlist.isEmpty) return;
    final nextIdx = _currentIndex + 1;
    if (nextIdx < _playlist.length) {
      await playEntryAt(nextIdx);
    } else if (_isLooping) {
      await playEntryAt(0);
    }
  }

  Future<void> previous() async {
    if (_playlist.isEmpty) return;
    final prevIdx = _currentIndex - 1;
    if (prevIdx >= 0) {
      await playEntryAt(prevIdx);
    }
  }

  void setLooping(bool loop) {
    _isLooping = loop;
    notifyListeners();
  }

  void setPlaybackRate(double rate) {
    _playbackRate = rate.clamp(0.5, 2.5);
    notifyListeners();
  }

  Future<CapturedMediaItem?> captureEvidencePhoto({String note = ''}) {
    return _capturePlayer.capturePhoto(tag: note);
  }

  Future<CapturedMediaItem?> captureEvidenceVideo({String note = ''}) {
    return _capturePlayer.captureVideo(tag: note);
  }
}
