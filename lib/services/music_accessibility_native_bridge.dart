import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Ponte nativa Android (Kotlin) via MethodChannel + EventChannel para
/// ForegroundService controlado por duty-cycle (microfone ambiente e
/// AudioPlaybackCapture com detecção explícita de bloqueio DRM/permissão).
class MusicAccessibilityNativeBridge {
  static const String methodChannelName =
      'br.com.nexus.classificados/music_accessibility';
  static const String eventChannelName =
      'br.com.nexus.classificados/music_audio_events';

  final MethodChannel _method = const MethodChannel(methodChannelName);
  final EventChannel _events = const EventChannel(eventChannelName);

  Stream<Map<String, dynamic>>? _cachedStream;

  Stream<Map<String, dynamic>> get events {
    _cachedStream ??= _events.receiveBroadcastStream().map((raw) {
      if (raw is Map) {
        return Map<String, dynamic>.from(
          raw.map((k, v) => MapEntry(k.toString(), v)),
        );
      }
      return <String, dynamic>{'type': 'unknown', 'raw': raw?.toString()};
    }).handleError((Object err) {
      debugPrint('[MusicBridge] EventChannel erro: $err');
    });
    return _cachedStream!;
  }

  Future<bool> startForegroundService({
    required bool micAmbient,
    required bool internalAudio,
    required int listenDurationSeconds,
    required int listenPauseSeconds,
  }) async {
    try {
      final ok = await _method.invokeMethod<bool>('startService', {
        'micAmbient': micAmbient,
        'internalAudio': internalAudio,
        'listenDurationSeconds': listenDurationSeconds.clamp(3, 30),
        'listenPauseSeconds': listenPauseSeconds.clamp(5, 600),
      });
      return ok == true;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('[MusicBridge] Falha startService: $e');
      return false;
    }
  }

  Future<bool> stopForegroundService() async {
    try {
      final ok = await _method.invokeMethod<bool>('stopService');
      return ok == true;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPlaybackCaptureConsent() async {
    try {
      final ok = await _method
          .invokeMethod<bool>('requestAudioPlaybackCapturePermission');
      return ok == true;
    } on MissingPluginException {
      return false;
    } catch (e) {
      debugPrint('[MusicBridge] AudioPlaybackCapture indisponível: $e');
      return false;
    }
  }

  Future<Map<String, dynamic>> getServiceStatus() async {
    try {
      final raw = await _method.invokeMethod<dynamic>('getStatus');
      if (raw is Map) {
        return Map<String, dynamic>.from(
          raw.map((k, v) => MapEntry(k.toString(), v)),
        );
      }
      return const {'running': false};
    } on MissingPluginException {
      return const {'running': false, 'unsupported': true};
    } catch (_) {
      return const {'running': false};
    }
  }
}
