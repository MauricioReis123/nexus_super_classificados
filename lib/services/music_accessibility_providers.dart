import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../config/music_accessibility_contracts.dart';

// ---------------------------------------------------------------------------
// RECONHECIMENTO MUSICAL (PROVEDORES REAIS + PROXY PHP + CUSTOM)
// ---------------------------------------------------------------------------

class ServerProxyMusicRecognitionProvider implements MusicRecognitionProvider {
  @override
  final String providerId;
  final Uri proxyEndpoint;
  final int timeoutMs;

  const ServerProxyMusicRecognitionProvider({
    required this.providerId,
    required this.proxyEndpoint,
    this.timeoutMs = 10000,
  });

  @override
  Future<MusicMatchResult?> recognize(AudioRecognitionInput input) async {
    final b64 = input.audioBase64 ??
        (input.wavBytes != null ? base64Encode(input.wavBytes!) : '');
    if (b64.isEmpty && (input.chromaprintFingerprint ?? '').isEmpty) {
      return null;
    }
    final resp = await http
        .post(
          proxyEndpoint,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'audioBase64': b64,
            'source': input.source.wireName,
            if ((input.chromaprintFingerprint ?? '').isNotEmpty)
              'fingerprint': input.chromaprintFingerprint,
            if (input.durationSeconds > 0)
              'durationSeconds': input.durationSeconds,
          }),
        )
        .timeout(Duration(milliseconds: timeoutMs.clamp(2000, 30000)));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException(
        'Proxy musical retornou HTTP ${resp.statusCode}: ${resp.body}',
      );
    }
    final decoded = jsonDecode(resp.body);
    if (decoded is Map && decoded['match'] is Map) {
      return MusicMatchResult.fromJson(
        Map<String, dynamic>.from(decoded['match'] as Map),
      );
    }
    return null;
  }
}

class AudDMusicRecognitionProvider implements MusicRecognitionProvider {
  @override
  final String providerId;
  final String endpointUrl;
  final String apiToken;
  final int timeoutMs;

  const AudDMusicRecognitionProvider({
    this.providerId = 'audd',
    this.endpointUrl = 'https://api.audd.io/',
    required this.apiToken,
    this.timeoutMs = 8000,
  });

  @override
  Future<MusicMatchResult?> recognize(AudioRecognitionInput input) async {
    if (apiToken.trim().isEmpty) {
      throw StateError('api_token AudD não configurado.');
    }
    final uri = Uri.parse(
      endpointUrl.trim().isNotEmpty ? endpointUrl.trim() : 'https://api.audd.io/',
    );
    final body = <String, String>{
      'api_token': apiToken.trim(),
      'return': 'apple_music,spotify,deezer',
    };
    if ((input.audioUrl ?? '').trim().isNotEmpty) {
      body['url'] = input.audioUrl!.trim();
    } else if ((input.audioBase64 ?? '').isNotEmpty) {
      body['audio'] = input.audioBase64!;
    } else if (input.wavBytes != null && input.wavBytes!.isNotEmpty) {
      body['audio'] = base64Encode(input.wavBytes!);
    } else {
      return null;
    }

    final resp = await http
        .post(uri, body: body)
        .timeout(Duration(milliseconds: timeoutMs.clamp(2000, 30000)));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException('AudD HTTP ${resp.statusCode}');
    }
    final parsed = jsonDecode(resp.body);
    if (parsed is! Map || parsed['status'] != 'success') {
      throw StateError('Resposta inválida AudD: ${parsed is Map ? parsed['error'] : resp.body}');
    }
    final res = parsed['result'];
    if (res is! Map || (res['title'] ?? '').toString().trim().isEmpty) {
      return null;
    }
    final title = res['title'].toString().trim();
    final artist = (res['artist'] ?? 'Artista desconhecido').toString().trim();
    return MusicMatchResult(
      matchId: _stableMatchId('$title|$artist'),
      title: title,
      artist: artist,
      confidence: 0.90,
      source: input.source,
      detectedAt: DateTime.now().toUtc(),
      providerId: providerId,
    );
  }
}

class AcrCloudMusicRecognitionProvider implements MusicRecognitionProvider {
  @override
  final String providerId;
  final String endpointUrl;
  final String accessKey;
  final String accessSecret;
  final int timeoutMs;

  const AcrCloudMusicRecognitionProvider({
    this.providerId = 'acrcloud',
    required this.endpointUrl,
    required this.accessKey,
    required this.accessSecret,
    this.timeoutMs = 8000,
  });

  @override
  Future<MusicMatchResult?> recognize(AudioRecognitionInput input) async {
    if (endpointUrl.trim().isEmpty ||
        accessKey.trim().isEmpty ||
        accessSecret.trim().isEmpty) {
      throw StateError(
        'ACRCloud requer endpoint regional, access_key e access_secret configurados.',
      );
    }
    final bytes = input.wavBytes ??
        ((input.audioBase64 ?? '').isNotEmpty
            ? base64Decode(input.audioBase64!)
            : null);
    if (bytes == null || bytes.isEmpty) return null;

    final timestamp =
        (DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000).toString();
    final stringToSign =
        'POST\n/v1/identify\n${accessKey.trim()}\naudio\n1\n$timestamp';
    final signature = base64Encode(
      _hmacSha1(utf8.encode(accessSecret.trim()), utf8.encode(stringToSign)),
    );

    final req = http.MultipartRequest('POST', Uri.parse(endpointUrl.trim()))
      ..fields['sample_bytes'] = bytes.length.toString()
      ..fields['access_key'] = accessKey.trim()
      ..fields['data_type'] = 'audio'
      ..fields['signature_version'] = '1'
      ..fields['signature'] = signature
      ..fields['timestamp'] = timestamp
      ..files.add(
        http.MultipartFile.fromBytes(
          'sample',
          bytes,
          filename: 'sample.wav',
        ),
      );

    final streamed = await req
        .send()
        .timeout(Duration(milliseconds: timeoutMs.clamp(2000, 30000)));
    final resp = await http.Response.fromStream(streamed);
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException('ACRCloud HTTP ${resp.statusCode}');
    }
    final json = jsonDecode(resp.body);
    if (json is! Map) return null;
    final meta = json['metadata'];
    if (meta is! Map) return null;
    final list = meta['music'];
    if (list is! List || list.isEmpty || list.first is! Map) return null;
    final top = Map<String, dynamic>.from(list.first as Map);
    final title = (top['title'] ?? '').toString().trim();
    if (title.isEmpty) return null;
    String artist = 'Artista desconhecido';
    final artists = top['artists'];
    if (artists is List && artists.isNotEmpty && artists.first is Map) {
      artist = (artists.first['name'] ?? artist).toString().trim();
    }
    final scoreRaw = top['score'];
    final conf = scoreRaw is num
        ? (scoreRaw.toDouble() / 100.0).clamp(0.0, 1.0)
        : 0.85;
    return MusicMatchResult(
      matchId: (top['acrid'] ?? _stableMatchId('$title|$artist')).toString(),
      title: title,
      artist: artist,
      confidence: conf,
      source: input.source,
      detectedAt: DateTime.now().toUtc(),
      providerId: providerId,
    );
  }
}

class AcoustIdMusicRecognitionProvider implements MusicRecognitionProvider {
  @override
  final String providerId;
  final String endpointUrl;
  final String clientKey;
  final int timeoutMs;

  const AcoustIdMusicRecognitionProvider({
    this.providerId = 'acoustid',
    this.endpointUrl = 'https://api.acoustid.org/v2/lookup',
    required this.clientKey,
    this.timeoutMs = 8000,
  });

  @override
  Future<MusicMatchResult?> recognize(AudioRecognitionInput input) async {
    final fp = (input.chromaprintFingerprint ?? '').trim();
    if (clientKey.trim().isEmpty || fp.isEmpty || input.durationSeconds <= 0) {
      throw StateError(
        'AcoustID requer client key, fingerprint Chromaprint e durationSeconds > 0.',
      );
    }
    final uri = Uri.parse(
      endpointUrl.trim().isNotEmpty
          ? endpointUrl.trim()
          : 'https://api.acoustid.org/v2/lookup',
    );
    final resp = await http.post(uri, body: {
      'client': clientKey.trim(),
      'duration': input.durationSeconds.toString(),
      'fingerprint': fp,
      'meta': 'recordings releasegroups',
      'format': 'json',
    }).timeout(Duration(milliseconds: timeoutMs.clamp(2000, 30000)));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException('AcoustID HTTP ${resp.statusCode}');
    }
    final json = jsonDecode(resp.body);
    if (json is! Map || json['results'] is! List) return null;
    final results = json['results'] as List;
    if (results.isEmpty || results.first is! Map) return null;
    final top = Map<String, dynamic>.from(results.first as Map);
    final recs = top['recordings'];
    if (recs is! List || recs.isEmpty || recs.first is! Map) return null;
    final rec = Map<String, dynamic>.from(recs.first as Map);
    final title = (rec['title'] ?? '').toString().trim();
    if (title.isEmpty) return null;
    String artist = 'Artista desconhecido';
    if (rec['artists'] is List && (rec['artists'] as List).isNotEmpty) {
      final a0 = (rec['artists'] as List).first;
      if (a0 is Map) artist = (a0['name'] ?? artist).toString().trim();
    }
    final score = top['score'] is num
        ? (top['score'] as num).toDouble().clamp(0.0, 1.0)
        : 0.8;
    return MusicMatchResult(
      matchId: (rec['id'] ?? top['id'] ?? _stableMatchId('$title|$artist'))
          .toString(),
      title: title,
      artist: artist,
      confidence: score,
      source: input.source,
      detectedAt: DateTime.now().toUtc(),
      providerId: providerId,
    );
  }
}

class CustomHttpMusicRecognitionProvider implements MusicRecognitionProvider {
  @override
  final String providerId;
  final String endpointUrl;
  final String authToken;
  final int timeoutMs;

  const CustomHttpMusicRecognitionProvider({
    this.providerId = 'custom_music',
    required this.endpointUrl,
    this.authToken = '',
    this.timeoutMs = 8000,
  });

  @override
  Future<MusicMatchResult?> recognize(AudioRecognitionInput input) async {
    if (endpointUrl.trim().isEmpty) {
      throw StateError('Endpoint customizado de música ainda não configurado.');
    }
    final b64 = input.audioBase64 ??
        (input.wavBytes != null ? base64Encode(input.wavBytes!) : '');
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (authToken.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${authToken.trim()}';
    }
    final resp = await http
        .post(
          Uri.parse(endpointUrl.trim()),
          headers: headers,
          body: jsonEncode({
            'audioBase64': b64,
            'source': input.source.wireName,
          }),
        )
        .timeout(Duration(milliseconds: timeoutMs.clamp(2000, 30000)));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw HttpException('Provedor customizado HTTP ${resp.statusCode}');
    }
    final json = jsonDecode(resp.body);
    if (json is Map) {
      final candidate = json['match'] is Map ? json['match'] : json;
      if (candidate is Map && (candidate['title'] ?? '').toString().isNotEmpty) {
        return MusicMatchResult.fromJson({
          ...Map<String, dynamic>.from(candidate),
          'source': input.source.wireName,
          'providerId': providerId,
        });
      }
    }
    return null;
  }
}

// ---------------------------------------------------------------------------
// LIBRAS (VLibras Oficial HTML/WebView + Legenda/Datilologia Nativa Offline)
// ---------------------------------------------------------------------------

class NativeCaptionDatilologiaLibrasProvider implements LibrasProvider {
  @override
  final String providerId;
  final String avatarSlotId;

  const NativeCaptionDatilologiaLibrasProvider({
    this.providerId = 'native_caption_datilologia',
    this.avatarSlotId = 'local_avatar',
  });

  @override
  Future<LibrasTranslationPayload> translate(String text) async {
    final clean = text.trim();
    return LibrasTranslationPayload(
      providerId: providerId,
      captionText: clean,
      fingerspellingTokens: buildFingerspellingTokens(clean),
      avatarSlotId: avatarSlotId,
      usedFallback: false,
      generatedAt: DateTime.now().toUtc(),
    );
  }
}

class VLibrasWebViewProvider implements LibrasProvider {
  @override
  final String providerId;
  final String scriptUrl;
  final String avatar;

  const VLibrasWebViewProvider({
    this.providerId = 'vlibras_webview',
    this.scriptUrl = 'https://vlibras.gov.br/app/vlibras-plugin.js',
    this.avatar = 'icaro',
  });

  @override
  Future<LibrasTranslationPayload> translate(String text) async {
    final clean = text.trim();
    final safeText = _escapeHtml(clean);
    final safeAvatar =
        const {'icaro', 'hosana', 'guga', 'random'}.contains(avatar)
            ? avatar
            : 'icaro';
    final rootPath = 'https://vlibras.gov.br/app';
    final html = '''
<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>VLibras</title>
</head>
<body style="margin:0;padding:12px;background:#070b14;color:#f8fafc;font-family:sans-serif">
<p style="font-size:15px;line-height:1.4">$safeText</p>
<div vw class="enabled">
  <div vw-access-button class="active"></div>
  <div vw-plugin-wrapper><div class="vw-plugin-top-wrapper"></div></div>
</div>
<script src="$scriptUrl"></script>
<script>
if (window.VLibras && window.VLibras.Widget) {
  new window.VLibras.Widget({ rootPath: '$rootPath', avatar: '$safeAvatar', position: 'R' });
}
</script>
</body>
</html>
''';
    return LibrasTranslationPayload(
      providerId: providerId,
      captionText: clean,
      fingerspellingTokens: buildFingerspellingTokens(clean),
      avatarSlotId: safeAvatar,
      webViewHtml: html,
      usedFallback: true,
      generatedAt: DateTime.now().toUtc(),
    );
  }
}

class CustomLibrasProvider implements LibrasProvider {
  @override
  final String providerId;
  final String endpointUrl;
  final String authToken;
  final int timeoutMs;

  const CustomLibrasProvider({
    this.providerId = 'custom_libras',
    required this.endpointUrl,
    this.authToken = '',
    this.timeoutMs = 8000,
  });

  @override
  Future<LibrasTranslationPayload> translate(String text) async {
    final clean = text.trim();
    if (endpointUrl.trim().isEmpty) {
      return LibrasTranslationPayload(
        providerId: providerId,
        captionText: clean,
        fingerspellingTokens: buildFingerspellingTokens(clean),
        avatarSlotId: 'local_avatar',
        usedFallback: true,
        generatedAt: DateTime.now().toUtc(),
      );
    }
    try {
      final headers = <String, String>{'Content-Type': 'application/json'};
      if (authToken.trim().isNotEmpty) {
        headers['Authorization'] = 'Bearer ${authToken.trim()}';
      }
      final resp = await http
          .post(
            Uri.parse(endpointUrl.trim()),
            headers: headers,
            body: jsonEncode({'text': clean, 'language': 'pt-BR'}),
          )
          .timeout(Duration(milliseconds: timeoutMs.clamp(1500, 20000)));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final json = jsonDecode(resp.body);
        if (json is Map) {
          final glosa = (json['gloss'] ?? json['caption'] ?? clean).toString();
          return LibrasTranslationPayload(
            providerId: providerId,
            captionText: glosa,
            fingerspellingTokens: buildFingerspellingTokens(clean),
            avatarSlotId: (json['avatarId'] ?? 'custom_avatar').toString(),
            webViewHtml: json['html']?.toString(),
            usedFallback: false,
            generatedAt: DateTime.now().toUtc(),
          );
        }
      }
    } catch (e) {
      debugPrint('[Libras Custom Fallback] $e');
    }
    return LibrasTranslationPayload(
      providerId: providerId,
      captionText: clean,
      fingerspellingTokens: buildFingerspellingTokens(clean),
      avatarSlotId: 'local_avatar',
      usedFallback: true,
      generatedAt: DateTime.now().toUtc(),
    );
  }
}

List<String> buildFingerspellingTokens(String text) {
  final tokens = <String>[];
  for (final rune in text.toUpperCase().runes) {
    final ch = String.fromCharCode(rune);
    if (ch == ' ') {
      if (tokens.isNotEmpty && tokens.last != '␣') tokens.add('␣');
    } else if (RegExp(r'[A-ZÁÀÂÃÉÊÍÓÔÕÚÇ0-9]').hasMatch(ch)) {
      tokens.add(ch);
    }
    if (tokens.length >= 64) break;
  }
  return tokens;
}

// ---------------------------------------------------------------------------
// TTS / SÍNTESE DE VOZ (Nativo flutter_tts + Proxy PHP + APIs Oficiais)
// ---------------------------------------------------------------------------

class NativeFlutterTtsProvider implements TtsProvider {
  @override
  final String providerId = 'native_flutter_tts';
  final FlutterTts _tts = FlutterTts();
  bool _ready = false;

  Future<void> _ensureReady(String lang) async {
    if (_ready) return;
    await _tts.setLanguage(lang.isNotEmpty ? lang : 'pt-BR');
    await _tts.awaitSpeakCompletion(true);
    _ready = true;
  }

  @override
  Future<void> speak(
    String text, {
    String? voiceId,
    String? languageCode,
    double rate = 0.5,
    double pitch = 1.0,
  }) async {
    final lang = (languageCode ?? 'pt-BR').trim();
    await _ensureReady(lang);
    await _tts.setLanguage(lang.isNotEmpty ? lang : 'pt-BR');
    await _tts.setSpeechRate(rate.clamp(0.3, 0.9));
    await _tts.setPitch(pitch.clamp(0.7, 1.3));
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

abstract class _HttpAudioTtsBase implements TtsProvider {
  final AudioPlayer player = AudioPlayer();
  final TtsProvider fallback;
  final int timeoutMs;

  _HttpAudioTtsBase({
    required this.fallback,
    this.timeoutMs = 8000,
  });

  Future<Uint8List?> synthesizeBytes(
    String text, {
    String? voiceId,
    String? languageCode,
  });

  @override
  Future<void> speak(
    String text, {
    String? voiceId,
    String? languageCode,
    double rate = 0.5,
    double pitch = 1.0,
  }) async {
    try {
      final bytes = await synthesizeBytes(
        text,
        voiceId: voiceId,
        languageCode: languageCode,
      ).timeout(Duration(milliseconds: timeoutMs.clamp(2000, 25000)));
      if (bytes == null || bytes.isEmpty) {
        await fallback.speak(
          text,
          voiceId: voiceId,
          languageCode: languageCode,
          rate: rate,
          pitch: pitch,
        );
        return;
      }
      final dir = await getTemporaryDirectory();
      final tmp = File(
        '${dir.path}/music_access_tts_${DateTime.now().millisecondsSinceEpoch}.mp3',
      );
      await tmp.writeAsBytes(bytes, flush: true);
      final done = Completer<void>();
      late final StreamSubscription<void> sub;
      sub = player.onPlayerComplete.listen((_) {
        if (!done.isCompleted) done.complete();
      });
      await player.stop();
      await player.play(DeviceFileSource(tmp.path));
      await done.future.timeout(const Duration(seconds: 20), onTimeout: () {});
      await sub.cancel();
      if (await tmp.exists()) {
        await tmp.delete();
      }
    } catch (e) {
      debugPrint('[TTS Paid Fallback -> Native] $providerId: $e');
      await fallback.speak(
        text,
        voiceId: voiceId,
        languageCode: languageCode,
        rate: rate,
        pitch: pitch,
      );
    }
  }

  @override
  Future<void> stop() async {
    try {
      await player.stop();
    } catch (_) {}
    await fallback.stop();
  }
}

class ServerProxyTtsProvider extends _HttpAudioTtsBase {
  @override
  final String providerId;
  final Uri proxyEndpoint;

  ServerProxyTtsProvider({
    required this.providerId,
    required this.proxyEndpoint,
    required super.fallback,
    super.timeoutMs = 10000,
  });

  @override
  Future<Uint8List?> synthesizeBytes(
    String text, {
    String? voiceId,
    String? languageCode,
  }) async {
    final resp = await http.post(
      proxyEndpoint,
      headers: const {'Content-Type': 'application/json'},
      body: jsonEncode({
        'text': text,
        if ((voiceId ?? '').isNotEmpty) 'voiceId': voiceId,
        if ((languageCode ?? '').isNotEmpty) 'languageCode': languageCode,
      }),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
    final json = jsonDecode(resp.body);
    if (json is Map && json['success'] == true && json['audioBase64'] != null) {
      return base64Decode(json['audioBase64'].toString());
    }
    return null;
  }
}

class GoogleCloudTtsProvider extends _HttpAudioTtsBase {
  @override
  final String providerId = 'google_cloud_tts';
  final String endpointUrl;
  final String apiKey;

  GoogleCloudTtsProvider({
    this.endpointUrl =
        'https://texttospeech.googleapis.com/v1/text:synthesize',
    required this.apiKey,
    required super.fallback,
    super.timeoutMs = 8000,
  });

  @override
  Future<Uint8List?> synthesizeBytes(
    String text, {
    String? voiceId,
    String? languageCode,
  }) async {
    if (apiKey.trim().isEmpty) return null;
    final resp = await http.post(
      Uri.parse(endpointUrl),
      headers: {
        'Content-Type': 'application/json',
        'X-Goog-Api-Key': apiKey.trim(),
      },
      body: jsonEncode({
        'input': {'text': text},
        'voice': {
          'languageCode': (languageCode ?? 'pt-BR').trim(),
          'name': (voiceId ?? '').trim().isNotEmpty
              ? voiceId!.trim()
              : 'pt-BR-Neural2-C',
        },
        'audioConfig': {'audioEncoding': 'MP3'},
      }),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
    final json = jsonDecode(resp.body);
    if (json is Map && json['audioContent'] != null) {
      return base64Decode(json['audioContent'].toString());
    }
    return null;
  }
}

class ElevenLabsTtsProvider extends _HttpAudioTtsBase {
  @override
  final String providerId = 'elevenlabs';
  final String endpointTemplate;
  final String apiKey;
  final String defaultVoiceId;

  ElevenLabsTtsProvider({
    this.endpointTemplate =
        'https://api.elevenlabs.io/v1/text-to-speech/{voice_id}',
    required this.apiKey,
    this.defaultVoiceId = '21m00Tcm4TlvDq8ikWAM',
    required super.fallback,
    super.timeoutMs = 10000,
  });

  @override
  Future<Uint8List?> synthesizeBytes(
    String text, {
    String? voiceId,
    String? languageCode,
  }) async {
    if (apiKey.trim().isEmpty) return null;
    final vid =
        (voiceId ?? '').trim().isNotEmpty ? voiceId!.trim() : defaultVoiceId;
    final url = endpointTemplate.replaceAll(
      '{voice_id}',
      Uri.encodeComponent(vid),
    );
    final resp = await http.post(
      Uri.parse(url),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'audio/mpeg',
        'xi-api-key': apiKey.trim(),
      },
      body: jsonEncode({
        'text': text,
        'model_id': 'eleven_multilingual_v2',
      }),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
    return resp.bodyBytes;
  }
}

class AzureSpeechTtsProvider extends _HttpAudioTtsBase {
  @override
  final String providerId = 'azure_speech_tts';
  final String endpointUrl;
  final String region;
  final String subscriptionKey;
  final String defaultVoiceId;

  AzureSpeechTtsProvider({
    this.endpointUrl = '',
    this.region = '',
    required this.subscriptionKey,
    this.defaultVoiceId = 'pt-BR-FranciscaNeural',
    required super.fallback,
    super.timeoutMs = 8000,
  });

  @override
  Future<Uint8List?> synthesizeBytes(
    String text, {
    String? voiceId,
    String? languageCode,
  }) async {
    final resolvedUrl = endpointUrl.trim().isNotEmpty
        ? endpointUrl.trim()
        : (region.trim().isNotEmpty
            ? 'https://${region.trim()}.tts.speech.microsoft.com/cognitiveservices/v1'
            : '');
    if (resolvedUrl.isEmpty || subscriptionKey.trim().isEmpty) return null;
    final lang = (languageCode ?? 'pt-BR').trim();
    final voice =
        (voiceId ?? '').trim().isNotEmpty ? voiceId!.trim() : defaultVoiceId;
    final ssml =
        '<speak version="1.0" xml:lang="${_escapeHtml(lang)}"><voice name="${_escapeHtml(voice)}">${_escapeHtml(text)}</voice></speak>';
    final resp = await http.post(
      Uri.parse(resolvedUrl),
      headers: {
        'Ocp-Apim-Subscription-Key': subscriptionKey.trim(),
        'Content-Type': 'application/ssml+xml',
        'X-Microsoft-OutputFormat': 'audio-24khz-160kbitrate-mono-mp3',
        'User-Agent': 'NexusClassificadosMusicAccessibility/1.0',
      },
      body: ssml,
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
    return resp.bodyBytes;
  }
}

class CustomHttpTtsProvider extends _HttpAudioTtsBase {
  @override
  final String providerId = 'custom_tts';
  final String endpointUrl;
  final String authToken;

  CustomHttpTtsProvider({
    required this.endpointUrl,
    this.authToken = '',
    required super.fallback,
    super.timeoutMs = 8000,
  });

  @override
  Future<Uint8List?> synthesizeBytes(
    String text, {
    String? voiceId,
    String? languageCode,
  }) async {
    if (endpointUrl.trim().isEmpty) return null;
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (authToken.trim().isNotEmpty) {
      headers['Authorization'] = 'Bearer ${authToken.trim()}';
    }
    final resp = await http.post(
      Uri.parse(endpointUrl.trim()),
      headers: headers,
      body: jsonEncode({
        'text': text,
        'voiceId': voiceId ?? '',
        'languageCode': languageCode ?? 'pt-BR',
      }),
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) return null;
    final cType = (resp.headers['content-type'] ?? '').toLowerCase();
    if (cType.contains('audio/')) return resp.bodyBytes;
    final json = jsonDecode(resp.body);
    if (json is Map && json['audioBase64'] != null) {
      return base64Decode(json['audioBase64'].toString());
    }
    return null;
  }
}

// ---------------------------------------------------------------------------
// UTILITÁRIOS PUROS (HMAC-SHA1 RFC 2104 sem dependência externa no pubspec)
// ---------------------------------------------------------------------------

String _escapeHtml(String raw) => raw
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

String _stableMatchId(String input) {
  final digest = _sha1(utf8.encode(input.toLowerCase()));
  final sb = StringBuffer();
  for (final b in digest) {
    sb.write(b.toRadixString(16).padLeft(2, '0'));
  }
  return sb.toString();
}

Uint8List _hmacSha1(List<int> key, List<int> message) {
  const blockSize = 64;
  var k = Uint8List.fromList(key);
  if (k.length > blockSize) {
    k = _sha1(k);
  }
  final padded = Uint8List(blockSize);
  padded.setRange(0, k.length, k);
  final oKeyPad = Uint8List(blockSize);
  final iKeyPad = Uint8List(blockSize);
  for (var i = 0; i < blockSize; i++) {
    oKeyPad[i] = padded[i] ^ 0x5c;
    iKeyPad[i] = padded[i] ^ 0x36;
  }
  final inner = Uint8List(blockSize + message.length);
  inner.setRange(0, blockSize, iKeyPad);
  inner.setRange(blockSize, inner.length, message);
  final innerHash = _sha1(inner);

  final outer = Uint8List(blockSize + innerHash.length);
  outer.setRange(0, blockSize, oKeyPad);
  outer.setRange(blockSize, outer.length, innerHash);
  return _sha1(outer);
}

Uint8List _sha1(List<int> input) {
  int h0 = 0x67452301;
  int h1 = 0xEFCDAB89;
  int h2 = 0x98BADCFE;
  int h3 = 0x10325476;
  int h4 = 0xC3D2E1F0;

  final bitLen = input.length * 8;
  final msg = List<int>.from(input)..add(0x80);
  while ((msg.length % 64) != 56) {
    msg.add(0);
  }
  for (var i = 7; i >= 0; i--) {
    msg.add((bitLen >> (i * 8)) & 0xff);
  }

  final w = List<int>.filled(80, 0);
  for (var chunk = 0; chunk < msg.length; chunk += 64) {
    for (var i = 0; i < 16; i++) {
      final j = chunk + i * 4;
      w[i] = (msg[j] << 24) |
          (msg[j + 1] << 16) |
          (msg[j + 2] << 8) |
          msg[j + 3];
    }
    for (var i = 16; i < 80; i++) {
      final n = w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16];
      w[i] = ((n << 1) | ((n & 0xffffffff) >> 31)) & 0xffffffff;
    }

    int a = h0, b = h1, c = h2, d = h3, e = h4;
    for (var i = 0; i < 80; i++) {
      int f, k;
      if (i < 20) {
        f = (b & c) | ((~b & 0xffffffff) & d);
        k = 0x5A827999;
      } else if (i < 40) {
        f = b ^ c ^ d;
        k = 0x6ED9EBA1;
      } else if (i < 60) {
        f = (b & c) | (b & d) | (c & d);
        k = 0x8F1BBCDC;
      } else {
        f = b ^ c ^ d;
        k = 0xCA62C1D6;
      }
      final temp = ((((a << 5) | ((a & 0xffffffff) >> 27)) & 0xffffffff) +
              f +
              e +
              k +
              w[i]) &
          0xffffffff;
      e = d;
      d = c;
      c = ((b << 30) | ((b & 0xffffffff) >> 2)) & 0xffffffff;
      b = a;
      a = temp;
    }

    h0 = (h0 + a) & 0xffffffff;
    h1 = (h1 + b) & 0xffffffff;
    h2 = (h2 + c) & 0xffffffff;
    h3 = (h3 + d) & 0xffffffff;
    h4 = (h4 + e) & 0xffffffff;
  }

  final out = Uint8List(20);
  final bd = ByteData.sublistView(out);
  bd.setUint32(0, h0);
  bd.setUint32(4, h1);
  bd.setUint32(8, h2);
  bd.setUint32(12, h3);
  bd.setUint32(16, h4);
  return out;
}
