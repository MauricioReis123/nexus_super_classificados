import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/matriz_plugavel_config.dart';
import '../config/omni_integration_contracts.dart';
import '../tools/i18n.dart';

/// ============================================================================
/// BLOCO 1 — BANCO DE DADOS, ARMAZENAMENTO, CACHE OFFLINE E MULTI-TENANT
/// ============================================================================

class MatrizStorageService {
  final MatrizPlugavelConfig config;
  const MatrizStorageService(this.config);

  bool get isEnabled => config.isEnabled('storage_media', fallback: true);

  Future<Map<String, dynamic>> uploadPayload({
    required String pathKey,
    required Uint8List bytes,
    required String mimeType,
    String? phpAjaxUrl,
  }) async {
    if (!isEnabled) {
      return {'success': false, 'message': 'Módulo storage_media desplugado.'};
    }

    final provider = config.credential(
      'storage_media',
      'provider',
      fallback: 'firebase_storage',
    );
    final bucket = config.credential(
      'storage_media',
      'firebase_storage_bucket',
      fallback: OmniRtdbConfig.storageBucket,
    );

    if (provider == 'firebase_storage' && bucket.isNotEmpty) {
      final encodedPath = Uri.encodeComponent(pathKey);
      final url =
          'https://firebasestorage.googleapis.com/v0/b/$bucket/o?uploadType=media&name=$encodedPath';
      try {
        final res = await http.post(
          Uri.parse(url),
          headers: {'Content-Type': mimeType},
          body: bytes,
        );
        if (res.statusCode >= 200 && res.statusCode < 300) {
          return {
            'success': true,
            'provider': 'firebase_storage',
            'path': pathKey,
            'response': jsonDecode(res.body),
          };
        }
      } catch (_) {}
    }

    // Fallback seguro para endpoint PHP multipart/JSON
    if (phpAjaxUrl != null && phpAjaxUrl.isNotEmpty) {
      final res = await http.post(
        Uri.parse(phpAjaxUrl),
        body: {
          'action': OmniRouterConfig.routerAction,
          'method': MatrizBackendMethods.matrizUpsertEntity,
          'entity_type': 'media_asset',
          'entity_id': pathKey,
          'payload_json': jsonEncode({
            'mime_type': mimeType,
            'base64': base64Encode(bytes),
          }),
        },
      );
      return {
        'success': res.statusCode == 200,
        'provider': 'php_backend',
        'body': res.body,
      };
    }

    return {
      'success': false,
      'message': 'Configure s3_endpoint ou endpoint PHP para upload.',
    };
  }
}

class MatrizFirestoreService {
  final MatrizPlugavelConfig config;
  const MatrizFirestoreService(this.config);

  bool get isEnabled => config.isEnabled('db_cloud_firestore');

  Future<Map<String, dynamic>?> getDocument({
    required String collection,
    required String documentId,
    String? bearerToken,
  }) async {
    if (!isEnabled) return null;
    final projectId = config.credential(
      'db_cloud_firestore',
      'project_id',
      fallback: OmniRtdbConfig.projectId,
    );
    final dbId = config.credential(
      'db_cloud_firestore',
      'database_id',
      fallback: '(default)',
    );
    final url =
        'https://firestore.googleapis.com/v1/projects/$projectId/databases/$dbId/documents/$collection/$documentId';
    final res = await http.get(
      Uri.parse(url),
      headers: {
        if (bearerToken != null && bearerToken.isNotEmpty)
          'Authorization': 'Bearer $bearerToken',
      },
    );
    if (res.statusCode == 200) {
      return Map<String, dynamic>.from(jsonDecode(res.body) as Map);
    }
    return null;
  }
}

class MatrizLocalCacheService {
  static const String _outboxKey = 'omni_matriz_generic_outbox_v1';
  final MatrizPlugavelConfig config;
  const MatrizLocalCacheService(this.config);

  bool get isEnabled => config.isEnabled('cache_offline_sync', fallback: true);

  Future<void> enqueueOperation(Map<String, dynamic> operation) async {
    if (!isEnabled) return;
    final prefs = await SharedPreferences.getInstance();
    final existing = await listPendingOperations();
    existing.add({
      ...operation,
      'queued_at': DateTime.now().toIso8601String(),
    });
    await prefs.setString(_outboxKey, jsonEncode(existing));
  }

  Future<List<Map<String, dynamic>>> listPendingOperations() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_outboxKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return [];
  }

  Future<void> clearOutbox() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_outboxKey);
  }
}

class MatrizMultiTenantContext {
  String tenantId;
  String unitId;
  String role;
  List<String> permissions;

  MatrizMultiTenantContext({
    this.tenantId = '',
    this.unitId = '',
    this.role = MatrizRoles.admin,
    this.permissions = const ['*'],
  });

  bool hasPermission(String permissionKey) {
    if (permissions.contains('*')) return true;
    return permissions.contains(permissionKey);
  }

  Map<String, String> buildHeaders(MatrizPlugavelConfig config) {
    if (!config.isEnabled('multi_tenant') &&
        !config.segmentProfile.multiTenantEnabled) {
      return const {};
    }
    final headerName = config.credential(
      'multi_tenant',
      'tenant_header',
      fallback: 'X-Tenant-Id',
    );
    return {
      if (tenantId.isNotEmpty) headerName: tenantId,
      if (unitId.isNotEmpty) 'X-Unit-Id': unitId,
      'X-Role': role,
    };
  }
}

/// ============================================================================
/// BLOCO 2 — AUTENTICAÇÃO ESTENDIDA, BIOMETRIA NATIVA E RECUPERAÇÃO DE SENHA
/// ============================================================================

class MatrizAuthExtendedService {
  final MatrizPlugavelConfig config;
  final LocalAuthentication _localAuth = LocalAuthentication();

  MatrizAuthExtendedService(this.config);

  Future<bool> authenticateWithNativeBiometrics({
    String reason = 'Confirme sua identidade para continuar',
  }) async {
    if (!config.isEnabled('auth_biometrics_native', fallback: true)) {
      return false;
    }
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (!supported && !canCheck) return false;
      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> _postRouterWithNonce({
    required String phpAjaxUrl,
    required String targetMethod,
    required Map<String, dynamic> arguments,
  }) async {
    try {
      final sep = phpAjaxUrl.contains('?') ? '&' : '?';
      final nonceResp = await http
          .get(
            Uri.parse('$phpAjaxUrl${sep}action=${OmniRouterConfig.nonceAction}'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 10));
      final rawCookie = nonceResp.headers['set-cookie'];
      final cookie = (rawCookie != null && rawCookie.trim().isNotEmpty)
          ? rawCookie
              .split(RegExp(r',(?=\s*[^;=,\s]+=)'))
              .map((s) => s.split(';').first.trim())
              .where((p) => p.contains('='))
              .join('; ')
          : '';
      String nonce = '';
      if (nonceResp.body.trim().isNotEmpty) {
        final decodedNonce = jsonDecode(nonceResp.body);
        if (decodedNonce is Map) {
          final data = decodedNonce['data'];
          nonce = (decodedNonce['nonce'] ??
                  (data is Map ? data['nonce'] : '') ??
                  '')
              .toString();
        }
      }
      if (nonce.isEmpty) {
        return {
          'success': false,
          'message': 'Não foi possível obter nonce do servidor PHP.',
        };
      }
      final routerArgs = arguments.containsKey('dados')
          ? <String, dynamic>{'dados': arguments}
          : arguments;
      final res = await http
          .post(
            Uri.parse(phpAjaxUrl),
            headers: {
              'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
              'Accept': 'application/json',
              if (cookie.isNotEmpty) 'Cookie': cookie,
            },
            body: {
              'action': OmniRouterConfig.routerAction,
              'nonce': nonce,
              'payload': jsonEncode({
                'backend_file': OmniRouterConfig.backendFile,
                'class_name': OmniRouterConfig.className,
                'target_method': targetMethod,
                'args': routerArgs,
              }),
            },
          )
          .timeout(const Duration(seconds: 25));
      if (res.body.trim().isNotEmpty) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      }
      return {'success': false, 'status_code': res.statusCode};
    } catch (e) {
      return {'success': false, 'message': 'Falha na comunicação: $e'};
    }
  }

  Future<Map<String, dynamic>> requestPasswordReset({
    required String phpAjaxUrl,
    required String email,
  }) async {
    if (!config.isEnabled('auth_password_recovery', fallback: true)) {
      return {'success': false, 'message': 'Recuperação de senha desplugada.'};
    }
    return _postRouterWithNonce(
      phpAjaxUrl: phpAjaxUrl,
      targetMethod: MatrizBackendMethods.matrizPasswordRecoveryRequest,
      arguments: {'email': email.trim()},
    );
  }

  Future<Map<String, dynamic>> confirmPasswordReset({
    required String phpAjaxUrl,
    required String email,
    required String token,
    required String newPassword,
  }) async {
    if (!config.isEnabled('auth_password_recovery', fallback: true)) {
      return {'success': false, 'message': 'Recuperação de senha desplugada.'};
    }
    return _postRouterWithNonce(
      phpAjaxUrl: phpAjaxUrl,
      targetMethod: MatrizBackendMethods.matrizPasswordRecoveryConfirm,
      arguments: {
        'email': email.trim(),
        'token': token.trim(),
        'new_password': newPassword,
      },
    );
  }

  Future<Map<String, dynamic>> requestSmsOtp({
    required String phoneNumber,
  }) async {
    if (!config.isEnabled('auth_phone_sms_otp')) {
      return {'success': false, 'message': 'Módulo auth_phone_sms_otp desplugado.'};
    }
    final provider = config.credential('auth_phone_sms_otp', 'provider');
    return {
      'success': false,
      'configured': provider.isNotEmpty,
      'phone': phoneNumber,
      'message': provider.isEmpty
          ? 'Preencha provider/account_sid/auth_token em matriz_plugavel.json.'
          : 'Provedor $provider pronto para disparo OTP.',
    };
  }
}

/// ============================================================================
/// BLOCO 3 — FINANCEIRO GENÉRICO (COMISSÕES, CUPONS, IMPOSTOS E EXPORTAÇÃO)
/// ============================================================================

class MatrizFinanceService {
  final MatrizPlugavelConfig config;
  const MatrizFinanceService(this.config);

  Map<String, double> calculateSplitAndTax({
    required double grossAmount,
    double discountPercent = 0,
  }) {
    final discounted = grossAmount * (1 - (discountPercent.clamp(0, 100) / 100));
    final commissionPct = double.tryParse(
          config.credential(
            'finance_splits_coupons_tax',
            'default_commission_percent',
            fallback: '0',
          ),
        ) ??
        0.0;
    final taxPct = double.tryParse(
          config.credential(
            'finance_splits_coupons_tax',
            'default_tax_rate_percent',
            fallback: '0',
          ),
        ) ??
        0.0;

    final commissionValue = discounted * (commissionPct / 100);
    final taxValue = discounted * (taxPct / 100);
    final netValue = discounted - commissionValue - taxValue;

    return {
      'gross': grossAmount,
      'discounted': discounted,
      'commission': commissionValue,
      'tax': taxValue,
      'net': netValue,
    };
  }

  String exportLedgerCsv(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) return 'id,tipo,valor,status,criado_em\n';
    final buffer = StringBuffer('id,tipo,valor,status,criado_em\n');
    for (final r in rows) {
      buffer.writeln(
        '${r['id'] ?? ''},${r['type'] ?? ''},${r['amount'] ?? 0},${r['status'] ?? ''},${r['created_at'] ?? ''}',
      );
    }
    return buffer.toString();
  }
}

/// ============================================================================
/// BLOCO 4 — E-MAIL TRANSACIONAL, SMS E WHATSAPP PLUGÁVEIS
/// ============================================================================

class MatrizMessagingService {
  final MatrizPlugavelConfig config;
  const MatrizMessagingService(this.config);

  Future<bool> sendWhatsAppMessage({
    required String phoneE164,
    required String message,
  }) async {
    if (!config.isEnabled('comm_email_sms_whatsapp')) return false;
    final apiUrl =
        config.credential('comm_email_sms_whatsapp', 'whatsapp_api_url');
    final token =
        config.credential('comm_email_sms_whatsapp', 'whatsapp_api_token');
    if (apiUrl.isEmpty) return false;
    final res = await http.post(
      Uri.parse(apiUrl),
      headers: {
        'Content-Type': 'application/json',
        if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'to': phoneE164, 'message': message}),
    );
    return res.statusCode >= 200 && res.statusCode < 300;
  }
}

/// ============================================================================
/// BLOCO 5 — AUTOCOMPLETE DE ENDEREÇOS & GEOFENCING GENÉRICO
/// ============================================================================

class MatrizGeofenceService {
  final MatrizPlugavelConfig config;
  const MatrizGeofenceService(this.config);

  double distanceMeters({
    required double lat1,
    required double lng1,
    required double lat2,
    required double lng2,
  }) {
    const earthRadius = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLng = (lng2 - lng1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * earthRadius * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  bool isInsideGeofence({
    required double pointLat,
    required double pointLng,
    required double centerLat,
    required double centerLng,
    double? radiusMeters,
  }) {
    final defaultRadius = double.tryParse(
          config.credential(
            'geo_autocomplete_geofence',
            'default_geofence_radius_meters',
            fallback: '250',
          ),
        ) ??
        250.0;
    final effectiveRadius = radiusMeters ?? defaultRadius;
    return distanceMeters(
          lat1: pointLat,
          lng1: pointLng,
          lat2: centerLat,
          lng2: centerLng,
        ) <=
        effectiveRadius;
  }

  Future<List<Map<String, dynamic>>> autocompleteAddress(String query) async {
    final clean = query.trim();
    if (clean.length < 3) return [];
    final uri = Uri.parse(
      'https://photon.komoot.io/api/?q=${Uri.encodeQueryComponent(clean)}&limit=5',
    );
    try {
      final res = await http.get(uri).timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return [];
      final decoded = jsonDecode(res.body);
      final features = decoded['features'];
      if (features is! List) return [];
      return features.whereType<Map>().map((f) {
        final props = (f['properties'] as Map?) ?? {};
        final coords = ((f['geometry'] as Map?)?['coordinates'] as List?) ?? [];
        return {
          'label':
              '${props['name'] ?? ''} ${props['street'] ?? ''} ${props['city'] ?? ''}'
                  .trim(),
          'lat': coords.length >= 2 ? (coords[1] as num).toDouble() : 0.0,
          'lng': coords.length >= 2 ? (coords[0] as num).toDouble() : 0.0,
        };
      }).toList();
    } catch (_) {
      return [];
    }
  }
}

/// ============================================================================
/// BLOCO 6 — HARDWARE NATIVO DO CELULAR EM DART (MODULAR / PLUGÁVEL)
/// ============================================================================

class MatrizDeviceHardwareService {
  static const MethodChannel _hardwareChannel =
      MethodChannel('nexus.classificados/hardware');

  final MatrizPlugavelConfig config;
  const MatrizDeviceHardwareService(this.config);

  Future<bool> setTorchEnabled(bool enabled) async {
    if (!config.isEnabled('hw_device_sensors_utilities')) return false;
    try {
      final res = await _hardwareChannel.invokeMethod<bool>(
        'setTorch',
        {'enabled': enabled},
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> scanQrOrBarcode() async {
    if (!config.isEnabled('hw_qr_barcode_scanner')) return null;
    try {
      return await _hardwareChannel.invokeMethod<String>('scanBarcode');
    } catch (_) {
      return null;
    }
  }

  Future<int?> getBatteryLevelPercent() async {
    if (!config.isEnabled('hw_device_sensors_utilities')) return null;
    try {
      return await _hardwareChannel.invokeMethod<int>('getBatteryLevel');
    } catch (_) {
      return null;
    }
  }

  Future<bool> shareContent({required String text, String subject = ''}) async {
    try {
      final res = await _hardwareChannel.invokeMethod<bool>(
        'share',
        {'text': text, 'subject': subject},
      );
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openDeepLink(String pathAndQuery) async {
    final scheme = config.credential(
      'hw_device_sensors_utilities',
      'deep_link_scheme',
      fallback: 'nexusclassificados',
    );
    final uri = Uri.parse('$scheme://$pathAndQuery');
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// ============================================================================
/// BLOCO 7 — TRADUÇÃO / i18n, ENTIDADES GENÉRICAS, WORKFLOW E WEBHOOKS
/// ============================================================================

class MatrizTranslationService {
  final MatrizPlugavelConfig config;
  const MatrizTranslationService(this.config);

  bool get isEnabled => config.isEnabled('ops_translation_i18n', fallback: true);

  Future<String> translate({
    required String text,
    required String targetLocale,
    String sourceLocale = 'auto',
    String? phpAjaxUrl,
  }) async {
    if (!isEnabled || text.trim().isEmpty) return text;

    final catProvider = config.credential('ops_translation_i18n', 'provider');
    final apiUrl = config.credential('ops_translation_i18n', 'api_url');
    final apiKey = config.credential('ops_translation_i18n', 'api_key');

    final basePreset = TranslationProviderConfig.presetFor(
      TranslationProviderType.fromId(
        catProvider.isEmpty || catProvider == 'libretranslate_or_google'
            ? 'spinozza'
            : catProvider,
      ),
    );
    final resolvedCfg = basePreset.copyWith(
      endpointUrl: apiUrl.isNotEmpty ? apiUrl : basePreset.endpointUrl,
      apiKey: apiKey.isNotEmpty ? apiKey : basePreset.apiKey,
    );

    final direct = await I18nTranslationOrchestrator.translate(
      text: text,
      targetLocale: targetLocale,
      sourceLocale: sourceLocale == 'auto' ? 'pt_BR' : sourceLocale,
      config: resolvedCfg,
    );
    if (direct.translatedText.trim().isNotEmpty &&
        direct.translatedText.trim() != text.trim()) {
      return direct.translatedText;
    }

    if (phpAjaxUrl != null && phpAjaxUrl.isNotEmpty) {
      try {
        final res = await http.post(
          Uri.parse(phpAjaxUrl),
          body: {
            'action': OmniRouterConfig.routerAction,
            'method': MatrizBackendMethods.matrizTranslateText,
            'text': text,
            'source_locale': sourceLocale,
            'target_locale': targetLocale,
          },
        );
        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body);
          if (decoded is Map && decoded['translated_text'] != null) {
            return decoded['translated_text'].toString();
          }
        }
      } catch (_) {}
    }

    return direct.translatedText;
  }
}

class MatrizOperationsWorkflowService {
  final MatrizPlugavelConfig config;
  const MatrizOperationsWorkflowService(this.config);

  Future<Map<String, dynamic>> upsertGenericEntity({
    required String phpAjaxUrl,
    required String entityType,
    required String entityId,
    required Map<String, dynamic> data,
    String tenantId = '',
  }) async {
    final enriched = await MatrizExtensionRegistry.runHook(
      'before_entity_save',
      {'entity_type': entityType, 'entity_id': entityId, 'data': data},
    );

    final res = await http.post(
      Uri.parse(phpAjaxUrl),
      body: {
        'action': OmniRouterConfig.routerAction,
        'method': MatrizBackendMethods.matrizUpsertEntity,
        'entity_type': entityType,
        'entity_id': entityId,
        'tenant_id': tenantId,
        'payload_json': jsonEncode(enriched['data'] ?? data),
      },
    );

    if (res.statusCode == 200) {
      return Map<String, dynamic>.from(jsonDecode(res.body) as Map);
    }
    return {'success': false, 'status_code': res.statusCode};
  }

  Future<Map<String, dynamic>> transitionWorkflow({
    required String phpAjaxUrl,
    required String workflowId,
    required String targetState,
    Map<String, dynamic> metadata = const {},
  }) async {
    final res = await http.post(
      Uri.parse(phpAjaxUrl),
      body: {
        'action': OmniRouterConfig.routerAction,
        'method': MatrizBackendMethods.matrizWorkflowTransition,
        'workflow_id': workflowId,
        'target_state': targetState,
        'metadata_json': jsonEncode(metadata),
      },
    );
    if (res.statusCode == 200) {
      return Map<String, dynamic>.from(jsonDecode(res.body) as Map);
    }
    return {'success': false, 'status_code': res.statusCode};
  }
}
