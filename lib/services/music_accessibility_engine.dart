import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/music_accessibility_contracts.dart';
import 'driver_notification_service.dart';
import 'music_accessibility_native_bridge.dart';
import 'music_accessibility_providers.dart';

/// Motor plugável de reconhecimento musical e acessibilidade (Libras + TTS + FCM).
/// Iniciado junto com o ciclo de vida do aplicativo (respeitando precedência dono ∩ usuário).
class MusicAccessibilityEngine extends ChangeNotifier {
  static const String _ownerConfigPrefsKey = 'music_access_owner_cfg_v1';
  static const String _userPrefsKey = 'music_access_user_prefs_v1';
  static const String _panelUrlPrefsKey = 'music_access_php_panel_url_v1';
  static const String _secureKeyPrefix = 'music_access_key_';
  static const String _secureSecretPrefix = 'music_access_sec_';
  static const String _appId = 'nexus_classificados';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final MusicAccessibilityNativeBridge _bridge =
      MusicAccessibilityNativeBridge();
  final NativeFlutterTtsProvider _nativeTtsFallback =
      NativeFlutterTtsProvider();

  DriverNotificationService? _notificationService;
  StreamSubscription<Map<String, dynamic>>? _bridgeSub;

  MusicAccessibilityPayload _ownerPayload =
      MusicAccessibilityPayload.defaults(_appId);
  UserOutputPreferences _userPreferences = const UserOutputPreferences();
  String _phpPanelUrl = '';
  String _ownerSessionToken = '';
  bool _initialized = false;
  bool _serviceRunning = false;
  bool _isProcessingSample = false;
  String _lastStatusMessage = 'Aguardando configuração do dono e do usuário.';
  MusicMatchResult? _lastMatch;
  LibrasTranslationPayload? _lastLibrasPayload;
  final Map<String, DateTime> _dedupCache = {};
  final List<String> _recentLogs = [];

  MusicRecognitionProvider? _activeMusicProvider;
  LibrasProvider? _activeLibrasProvider;
  TtsProvider? _activeTtsProvider;

  bool get initialized => _initialized;
  bool get serviceRunning => _serviceRunning;
  bool get isProcessingSample => _isProcessingSample;
  String get phpPanelUrl => _phpPanelUrl;
  String get lastStatusMessage => _lastStatusMessage;
  MusicAccessibilityPayload get ownerPayload => _ownerPayload;
  AppOutputConfig get ownerOutputs => _ownerPayload.outputs;
  ProviderRegistryConfig get providerRegistry => _ownerPayload.providers;
  UserOutputPreferences get userPreferences => _userPreferences;
  EffectiveOutputFlags get effectiveFlags =>
      EffectiveOutputFlags.resolve(_ownerPayload.outputs, _userPreferences);
  MusicMatchResult? get lastMatch => _lastMatch;
  LibrasTranslationPayload? get lastLibrasPayload => _lastLibrasPayload;
  List<String> get recentLogs => List.unmodifiable(_recentLogs);
  bool get hasOwnerPhpSession => _ownerSessionToken.trim().isNotEmpty;

  Future<void> initialize({
    DriverNotificationService? notificationService,
    String? initialPhpPanelUrl,
  }) async {
    _notificationService = notificationService ?? _notificationService;
    if (_initialized) return;

    await _loadLocalState(initialPhpPanelUrl: initialPhpPanelUrl);
    await _rebuildActiveProviders();
    _attachNativeBridgeListener();
    _initialized = true;

    if (_phpPanelUrl.trim().isNotEmpty) {
      unawaited(syncPublicConfigFromPhp());
    }
    await reconcileCaptureServiceWithFlags();
    notifyListeners();
  }

  Future<void> _loadLocalState({String? initialPhpPanelUrl}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = (prefs.getString(_panelUrlPrefsKey) ?? '').trim();
      if (savedUrl.isNotEmpty) {
        _phpPanelUrl = savedUrl;
      } else if ((initialPhpPanelUrl ?? '').trim().isNotEmpty) {
        _phpPanelUrl = initialPhpPanelUrl!.trim();
      }

      final rawOwner = prefs.getString(_ownerConfigPrefsKey);
      if (rawOwner != null && rawOwner.trim().isNotEmpty) {
        final decoded = jsonDecode(rawOwner);
        if (decoded is Map) {
          _ownerPayload = MusicAccessibilityPayload.fromJson(
            Map<String, dynamic>.from(decoded),
            fallbackAppId: _appId,
          );
        }
      }

      final rawUser = prefs.getString(_userPrefsKey);
      if (rawUser != null && rawUser.trim().isNotEmpty) {
        final decoded = jsonDecode(rawUser);
        if (decoded is Map) {
          _userPreferences = UserOutputPreferences.fromJson(
            Map<String, dynamic>.from(decoded),
          );
        }
      }
    } catch (e) {
      _appendLog('Erro ao carregar cache local: $e');
    }
  }

  Future<void> _persistOwnerLocally() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _ownerConfigPrefsKey,
        jsonEncode(_ownerPayload.toJson()),
      );
      if (_phpPanelUrl.trim().isNotEmpty) {
        await prefs.setString(_panelUrlPrefsKey, _phpPanelUrl.trim());
      }
    } catch (_) {}
  }

  Future<void> _persistUserLocally() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _userPrefsKey,
        jsonEncode(_userPreferences.toJson()),
      );
    } catch (_) {}
  }

  void _attachNativeBridgeListener() {
    _bridgeSub?.cancel();
    _bridgeSub = _bridge.events.listen((event) {
      final type = (event['type'] ?? '').toString();
      if (type == 'audio_sample') {
        final b64 = (event['audioBase64'] ?? '').toString();
        final src = AudioCaptureSourceKind.fromWire(event['source']?.toString());
        if (b64.isNotEmpty) {
          unawaited(
            processAudioSample(
              AudioRecognitionInput(
                audioBase64: b64,
                durationSeconds: (event['durationSeconds'] is num)
                    ? (event['durationSeconds'] as num).toInt()
                    : _ownerPayload.outputs.listenDurationSeconds,
                source: src,
              ),
            ),
          );
        }
      } else if (type == 'drm_blocked') {
        _setStatus(
          'Captura interna bloqueada por DRM ou política do app em reprodução. Use microfone ambiente.',
        );
      } else if (type == 'permission_denied') {
        _setStatus(
          'Permissão negada (${event['permission'] ?? 'áudio'}). Captura pausada com segurança.',
        );
        _serviceRunning = false;
        notifyListeners();
      } else if (type == 'state') {
        _serviceRunning = event['running'] == true;
        notifyListeners();
      }
    });
  }

  Future<void> _rebuildActiveProviders() async {
    final reg = _ownerPayload.providers;
    final useProxy = _ownerPayload.outputs.useServerProxyForPaid &&
        _phpPanelUrl.trim().isNotEmpty;

    final musicCfg = reg.activeMusic;
    if (musicCfg == null || !musicCfg.enabled) {
      _activeMusicProvider = null;
    } else if (useProxy &&
        (musicCfg.providerId == 'audd' ||
            musicCfg.providerId == 'acrcloud' ||
            musicCfg.providerId == 'acoustid')) {
      _activeMusicProvider = ServerProxyMusicRecognitionProvider(
        providerId: musicCfg.providerId,
        proxyEndpoint: _buildPanelUri('proxy_recognize'),
        timeoutMs: musicCfg.timeoutMs,
      );
    } else {
      final localKey = await _readSecret(_secureKeyPrefix, musicCfg.providerId);
      final localSec =
          await _readSecret(_secureSecretPrefix, musicCfg.providerId);
      switch (musicCfg.providerId) {
        case 'audd':
          _activeMusicProvider = AudDMusicRecognitionProvider(
            endpointUrl: musicCfg.endpointUrl,
            apiToken: localKey,
            timeoutMs: musicCfg.timeoutMs,
          );
          break;
        case 'acrcloud':
          _activeMusicProvider = AcrCloudMusicRecognitionProvider(
            endpointUrl: musicCfg.endpointUrl,
            accessKey: localKey,
            accessSecret: localSec,
            timeoutMs: musicCfg.timeoutMs,
          );
          break;
        case 'acoustid':
          _activeMusicProvider = AcoustIdMusicRecognitionProvider(
            endpointUrl: musicCfg.endpointUrl,
            clientKey: localKey,
            timeoutMs: musicCfg.timeoutMs,
          );
          break;
        default:
          _activeMusicProvider = CustomHttpMusicRecognitionProvider(
            providerId: musicCfg.providerId,
            endpointUrl: musicCfg.endpointUrl,
            authToken: localKey,
            timeoutMs: musicCfg.timeoutMs,
          );
      }
    }

    final librasCfg = reg.activeLibras;
    if (librasCfg == null || !librasCfg.enabled) {
      _activeLibrasProvider = const NativeCaptionDatilologiaLibrasProvider();
    } else if (librasCfg.providerId == 'vlibras_webview') {
      _activeLibrasProvider = VLibrasWebViewProvider(
        scriptUrl: librasCfg.endpointUrl.isNotEmpty
            ? librasCfg.endpointUrl
            : 'https://vlibras.gov.br/app/vlibras-plugin.js',
        avatar: librasCfg.voiceId.isNotEmpty ? librasCfg.voiceId : 'icaro',
      );
    } else if (librasCfg.providerId == 'native_caption_datilologia') {
      _activeLibrasProvider = NativeCaptionDatilologiaLibrasProvider(
        avatarSlotId:
            librasCfg.voiceId.isNotEmpty ? librasCfg.voiceId : 'local_avatar',
      );
    } else {
      final tok = await _readSecret(_secureKeyPrefix, librasCfg.providerId);
      _activeLibrasProvider = CustomLibrasProvider(
        providerId: librasCfg.providerId,
        endpointUrl: librasCfg.endpointUrl,
        authToken: tok,
        timeoutMs: librasCfg.timeoutMs,
      );
    }

    final ttsCfg = reg.activeTts;
    if (ttsCfg == null ||
        !ttsCfg.enabled ||
        ttsCfg.providerId == 'native_flutter_tts') {
      _activeTtsProvider = _nativeTtsFallback;
    } else if (useProxy &&
        (ttsCfg.providerId == 'google_cloud_tts' ||
            ttsCfg.providerId == 'elevenlabs' ||
            ttsCfg.providerId == 'azure_speech_tts')) {
      _activeTtsProvider = ServerProxyTtsProvider(
        providerId: ttsCfg.providerId,
        proxyEndpoint: _buildPanelUri('proxy_tts'),
        fallback: _nativeTtsFallback,
        timeoutMs: ttsCfg.timeoutMs,
      );
    } else {
      final localKey = await _readSecret(_secureKeyPrefix, ttsCfg.providerId);
      switch (ttsCfg.providerId) {
        case 'google_cloud_tts':
          _activeTtsProvider = GoogleCloudTtsProvider(
            endpointUrl: ttsCfg.endpointUrl.isNotEmpty
                ? ttsCfg.endpointUrl
                : 'https://texttospeech.googleapis.com/v1/text:synthesize',
            apiKey: localKey,
            fallback: _nativeTtsFallback,
            timeoutMs: ttsCfg.timeoutMs,
          );
          break;
        case 'elevenlabs':
          _activeTtsProvider = ElevenLabsTtsProvider(
            endpointTemplate: ttsCfg.endpointUrl.isNotEmpty
                ? ttsCfg.endpointUrl
                : 'https://api.elevenlabs.io/v1/text-to-speech/{voice_id}',
            apiKey: localKey,
            defaultVoiceId: ttsCfg.voiceId.isNotEmpty
                ? ttsCfg.voiceId
                : '21m00Tcm4TlvDq8ikWAM',
            fallback: _nativeTtsFallback,
            timeoutMs: ttsCfg.timeoutMs,
          );
          break;
        case 'azure_speech_tts':
          _activeTtsProvider = AzureSpeechTtsProvider(
            endpointUrl: ttsCfg.endpointUrl,
            region: ttsCfg.region,
            subscriptionKey: localKey,
            defaultVoiceId: ttsCfg.voiceId.isNotEmpty
                ? ttsCfg.voiceId
                : 'pt-BR-FranciscaNeural',
            fallback: _nativeTtsFallback,
            timeoutMs: ttsCfg.timeoutMs,
          );
          break;
        default:
          _activeTtsProvider = CustomHttpTtsProvider(
            endpointUrl: ttsCfg.endpointUrl,
            authToken: localKey,
            fallback: _nativeTtsFallback,
            timeoutMs: ttsCfg.timeoutMs,
          );
      }
    }
  }

  Uri _buildPanelUri(String action) {
    final base = _phpPanelUrl.trim();
    final sep = base.contains('?') ? '&' : '?';
    return Uri.parse('$base${sep}action=$action');
  }

  Future<String> _readSecret(String prefix, String providerId) async {
    try {
      return (await _secureStorage.read(key: '$prefix$providerId')) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> setPhpPanelUrl(String url) async {
    _phpPanelUrl = url.trim();
    await _persistOwnerLocally();
    await _rebuildActiveProviders();
    notifyListeners();
  }

  Future<bool> syncPublicConfigFromPhp() async {
    if (_phpPanelUrl.trim().isEmpty) return false;
    try {
      final resp = await http
          .get(_buildPanelUri('public_config'))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        _setStatus('Falha ao ler configuração PHP (HTTP ${resp.statusCode}).');
        return false;
      }
      final json = jsonDecode(resp.body);
      if (json is Map && json['success'] == true && json['data'] is Map) {
        _ownerPayload = MusicAccessibilityPayload.fromJson(
          Map<String, dynamic>.from(json['data'] as Map),
          fallbackAppId: _appId,
        );
        await _persistOwnerLocally();
        await _rebuildActiveProviders();
        await reconcileCaptureServiceWithFlags();
        _setStatus('Configuração pública sincronizada com o painel PHP.');
        return true;
      }
    } catch (e) {
      _setStatus('Painel PHP inacessível (usando cache local): $e');
    }
    return false;
  }

  Future<bool> loginOwnerOnPhpPanel({
    required String username,
    required String password,
  }) async {
    if (_phpPanelUrl.trim().isEmpty) {
      _setStatus('Informe a URL do painel PHP isolado antes de autenticar.');
      return false;
    }
    try {
      final resp = await http
          .post(
            _buildPanelUri('api_login'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'username': username.trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 10));
      final json = jsonDecode(resp.body);
      if (resp.statusCode >= 200 &&
          resp.statusCode < 300 &&
          json is Map &&
          json['success'] == true &&
          (json['session_token'] ?? '').toString().isNotEmpty) {
        _ownerSessionToken = json['session_token'].toString();
        _setStatus('Sessão WP Admin validada no painel PHP isolado.');
        await syncPublicConfigFromPhp();
        notifyListeners();
        return true;
      }
      _setStatus(
        (json is Map ? json['error'] : 'Falha ao autenticar no painel PHP.')
            .toString(),
      );
      return false;
    } catch (e) {
      _setStatus('Erro de rede ao autenticar no painel PHP: $e');
      return false;
    }
  }

  Future<bool> saveOwnerConfig({
    required AppOutputConfig outputs,
    required ProviderRegistryConfig providers,
    Map<String, String> apiKeyOverrides = const {},
    Map<String, String> apiSecretOverrides = const {},
    Set<String> clearCredentialIds = const {},
  }) async {
    for (final entry in apiKeyOverrides.entries) {
      if (entry.value.trim().isNotEmpty) {
        try {
          await _secureStorage.write(
            key: '$_secureKeyPrefix${entry.key}',
            value: entry.value.trim(),
          );
        } catch (_) {}
      }
    }
    for (final entry in apiSecretOverrides.entries) {
      if (entry.value.trim().isNotEmpty) {
        try {
          await _secureStorage.write(
            key: '$_secureSecretPrefix${entry.key}',
            value: entry.value.trim(),
          );
        } catch (_) {}
      }
    }
    for (final pid in clearCredentialIds) {
      try {
        await _secureStorage.delete(key: '$_secureKeyPrefix$pid');
        await _secureStorage.delete(key: '$_secureSecretPrefix$pid');
      } catch (_) {}
    }

    _ownerPayload = MusicAccessibilityPayload(
      schemaVersion: 1,
      appId: _appId,
      updatedAtIso: DateTime.now().toUtc().toIso8601String(),
      outputs: outputs,
      providers: providers,
    );
    await _persistOwnerLocally();
    await _rebuildActiveProviders();
    await reconcileCaptureServiceWithFlags();

    var syncedRemote = false;
    if (_phpPanelUrl.trim().isNotEmpty && _ownerSessionToken.trim().isNotEmpty) {
      try {
        final resp = await http
            .post(
              _buildPanelUri('owner_save'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $_ownerSessionToken',
              },
              body: jsonEncode(
                _ownerPayload.toJson(
                  apiKeyOverrides: apiKeyOverrides,
                  apiSecretOverrides: apiSecretOverrides,
                  clearCredentialIds: clearCredentialIds,
                ),
              ),
            )
            .timeout(const Duration(seconds: 10));
        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          final json = jsonDecode(resp.body);
          if (json is Map && json['success'] == true && json['data'] is Map) {
            _ownerPayload = MusicAccessibilityPayload.fromJson(
              Map<String, dynamic>.from(json['data'] as Map),
              fallbackAppId: _appId,
            );
            await _persistOwnerLocally();
            await _rebuildActiveProviders();
            syncedRemote = true;
          }
        }
      } catch (e) {
        _appendLog('Falha ao enviar owner_save ao PHP: $e');
      }
    }

    _setStatus(
      syncedRemote
          ? 'Configurações salvas localmente e sincronizadas no painel PHP isolado.'
          : 'Configurações salvas localmente. Autentique no painel PHP para sincronizar no servidor.',
    );
    notifyListeners();
    return true;
  }

  Future<void> updateUserPreferences(UserOutputPreferences next) async {
    _userPreferences = next;
    await _persistUserLocally();
    await reconcileCaptureServiceWithFlags();
    notifyListeners();
  }

  Future<void> handleAppLifecycleChanged(bool isForeground) async {
    if (!isForeground) {
      if (!effectiveFlags.musicRecognition && _serviceRunning) {
        await stopCaptureService();
      }
      return;
    }
    if (_phpPanelUrl.trim().isNotEmpty) {
      unawaited(syncPublicConfigFromPhp());
    }
  }

  Future<void> reconcileCaptureServiceWithFlags() async {
    final flags = effectiveFlags;
    if (!flags.musicRecognition || (!flags.micAmbient && !flags.internalAudio)) {
      if (_serviceRunning) {
        await stopCaptureService();
      }
      return;
    }
    if (_activeMusicProvider == null) {
      _setStatus(
        'Reconhecimento musical habilitado, mas nenhum provedor musical está ativo.',
      );
      return;
    }
    await startCaptureService();
  }

  Future<bool> startCaptureService() async {
    final flags = effectiveFlags;
    if (!flags.musicRecognition) return false;

    if (flags.micAmbient) {
      final micStatus = await Permission.microphone.request();
      if (!micStatus.isGranted && !flags.internalAudio) {
        _setStatus('Permissão de microfone negada pelo usuário.');
        return false;
      }
    }
    if (flags.localBanner) {
      try {
        await Permission.notification.request();
      } catch (_) {}
    }

    final ok = await _bridge.startForegroundService(
      micAmbient: flags.micAmbient,
      internalAudio: flags.internalAudio,
      listenDurationSeconds: _ownerPayload.outputs.listenDurationSeconds,
      listenPauseSeconds: _ownerPayload.outputs.listenPauseSeconds,
    );
    _serviceRunning = ok;
    _setStatus(
      ok
          ? 'Monitoramento musical em ForegroundService ativo (${_ownerPayload.outputs.listenDurationSeconds}s escuta / ${_ownerPayload.outputs.listenPauseSeconds}s pausa).'
          : 'ForegroundService nativo indisponível nesta plataforma (execute no Android).',
    );
    notifyListeners();
    return ok;
  }

  Future<void> stopCaptureService() async {
    await _bridge.stopForegroundService();
    _serviceRunning = false;
    _setStatus('Monitoramento musical pausado.');
    notifyListeners();
  }

  Future<MusicMatchResult?> processAudioSample(AudioRecognitionInput input) async {
    final flags = effectiveFlags;
    if (!flags.musicRecognition || _isProcessingSample) return null;
    final provider = _activeMusicProvider;
    if (provider == null) return null;

    _isProcessingSample = true;
    notifyListeners();
    try {
      final match = await provider.recognize(input);
      if (match != null) {
        await dispatchMatch(match);
      }
      return match;
    } catch (e) {
      _appendLog('Erro reconhecimento (${provider.providerId}): $e');
      _setStatus('Falha ao reconhecer áudio: $e');
      return null;
    } finally {
      _isProcessingSample = false;
      notifyListeners();
    }
  }

  Future<bool> dispatchMatch(MusicMatchResult match) async {
    final flags = effectiveFlags;
    if (!flags.musicRecognition) return false;

    final now = DateTime.now().toUtc();
    final window =
        Duration(seconds: _ownerPayload.outputs.dedupWindowSeconds.clamp(10, 600));
    _dedupCache.removeWhere((_, ts) => now.difference(ts) > window);
    final prev = _dedupCache[match.dedupSignature];
    if (prev != null && now.difference(prev) <= window) {
      _appendLog('Match deduplicado: ${match.title} — ${match.artist}');
      return false;
    }
    _dedupCache[match.dedupSignature] = now;
    _lastMatch = match;

    final message = match.spokenAnnouncement;

    if (flags.libras && _activeLibrasProvider != null) {
      try {
        _lastLibrasPayload = await _activeLibrasProvider!.translate(message);
      } catch (e) {
        _appendLog('Erro Libras: $e');
        _lastLibrasPayload = await const NativeCaptionDatilologiaLibrasProvider()
            .translate(message);
      }
    }

    if (flags.localBanner && _notificationService != null) {
      try {
        await _notificationService!.showHeadsUpLocalNotification(
          title: '🎵 Música reconhecida',
          body: '${match.title} — ${match.artist}',
          promoStyle: 'meta_relampago',
          data: {
            'event_type': 'music_recognized',
            'match_id': match.matchId,
            'title': match.title,
            'artist': match.artist,
          },
        );
      } catch (e) {
        _appendLog('Erro banner local: $e');
      }
    }

    if (flags.fcmPush && _notificationService != null) {
      unawaited(
        _notificationService!.sendRemoteFcmPush(
          title: '🎵 Música reconhecida',
          body: message,
          targetFcmToken: _notificationService!.fcmToken,
          data: {
            'event_type': 'music_recognized',
            'match_id': match.matchId,
            'title': match.title,
            'artist': match.artist,
          },
        ),
      );
    }

    if (flags.tts && _activeTtsProvider != null) {
      final ttsCfg = _ownerPayload.providers.activeTts;
      unawaited(
        _activeTtsProvider!
            .speak(
              message,
              voiceId: ttsCfg?.voiceId,
              languageCode: ttsCfg?.languageCode ?? 'pt-BR',
            )
            .catchError((Object e) {
          _appendLog('Fallback TTS nativo: $e');
          return _nativeTtsFallback.speak(message, languageCode: 'pt-BR');
        }),
      );
    }

    if (flags.webhookOrLog) {
      _appendLog('Match: ${match.title} — ${match.artist} (${match.providerId})');
      final wh = _ownerPayload.outputs.webhookUrl.trim();
      if (wh.isNotEmpty) {
        unawaited(
          http
              .post(
                Uri.parse(wh),
                headers: const {'Content-Type': 'application/json'},
                body: jsonEncode(match.toJson()),
              )
              .timeout(const Duration(seconds: 6))
              .catchError((Object e) {
            _appendLog('Webhook erro: $e');
            return http.Response('', 500);
          }),
        );
      }
    }

    _setStatus('Reconhecida: ${match.title} — ${match.artist}');
    notifyListeners();
    return true;
  }

  Future<void> testTtsAndLibrasPreview() async {
    const sample = 'Foi reconhecida a música de teste do artista de demonstração';
    if (effectiveFlags.libras || _ownerPayload.outputs.outputLibras) {
      final prov =
          _activeLibrasProvider ?? const NativeCaptionDatilologiaLibrasProvider();
      _lastLibrasPayload = await prov.translate(sample);
    }
    if (effectiveFlags.tts || _ownerPayload.outputs.outputTts) {
      final ttsCfg = _ownerPayload.providers.activeTts;
      final prov = _activeTtsProvider ?? _nativeTtsFallback;
      await prov.speak(
        sample,
        voiceId: ttsCfg?.voiceId,
        languageCode: ttsCfg?.languageCode ?? 'pt-BR',
      );
    }
    notifyListeners();
  }

  Future<void> stopTts() async {
    await (_activeTtsProvider ?? _nativeTtsFallback).stop();
  }

  void _setStatus(String msg) {
    _lastStatusMessage = msg;
    _appendLog(msg);
  }

  void _appendLog(String line) {
    final ts = DateTime.now().toIso8601String().substring(11, 19);
    _recentLogs.insert(0, '[$ts] $line');
    if (_recentLogs.length > 40) {
      _recentLogs.removeRange(40, _recentLogs.length);
    }
  }

  @override
  void dispose() {
    _bridgeSub?.cancel();
    super.dispose();
  }
}
