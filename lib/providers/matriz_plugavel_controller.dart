import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/matriz_plugavel_config.dart';
import '../config/omni_integration_contracts.dart';
import '../core/modules/advanced_notifications_module/advanced_notifications_service.dart';
import '../core/modules/aerospace_space_module/aerospace_space_service.dart';
import '../core/modules/ai_orchestrator_module/ai_orchestrator_service.dart';
import '../core/modules/business_engines_module/business_engines_service.dart';
import '../core/modules/cash_register_module/cash_register_service.dart';
import '../core/modules/device_hardware_module/device_hardware_service.dart';
import '../core/modules/fiscal_printer_module/fiscal_printer_service.dart';
import '../core/modules/geo_logistics_module/geo_logistics_service.dart';
import '../core/modules/i18n_global_localization_module/i18n_global_localization_service.dart';
import '../core/modules/matriz_module_registry.dart';
import '../core/modules/media_capture_player_module/media_capture_player_service.dart';
import '../core/modules/multimedia_music_studio_module/multimedia_music_studio_service.dart';
import '../core/modules/offline_sync_module/offline_sync_service.dart';
import '../core/modules/payment_split_module/payment_split_service.dart';
import '../core/modules/rbac_audit_module/rbac_audit_service.dart';
import '../core/modules/realtime_socket_mqtt_module/realtime_socket_mqtt_service.dart';
import '../core/modules/rich_chat_module/rich_chat_service.dart';
import '../core/modules/scanner_signature_module/scanner_signature_service.dart';
import '../services/backend_service.dart';
import '../services/matriz_universal_services.dart';

/// Controlador reativo global da Matriz Universal Plugável no app Flutter.
/// Sincroniza `/matriz_plugavel.json` (via PHP `omni_global_router` + Firebase RTDB + Cache Local),
/// controla tema Claro/Escuro, idioma i18n, contexto Multi-Tenant e diagnósticos dos 7 blocos.
class MatrizPlugavelController extends ChangeNotifier {
  static const String _configCacheKey = 'omni_matriz_plugavel_config_v2';
  static const String _themePrefKey = 'omni_matriz_theme_override_v1';
  static const String _localePrefKey = 'omni_matriz_locale_override_v1';
  static const String _tenantPrefKey = 'omni_matriz_tenant_override_v1';

  MatrizPlugavelConfig _config = MatrizPlugavelConfig.defaultNeutral();
  String _themeMode = 'dark';
  String _activeLocale = 'pt_BR';
  final MatrizMultiTenantContext _tenantContext = MatrizMultiTenantContext();

  bool _initialized = false;
  bool _isSyncing = false;
  String _syncSource = 'neutral_default';
  String? _lastSyncedAt;
  String? _lastError;
  int _pendingGenericOutboxCount = 0;
  List<Map<String, dynamic>> _recentEntities = const [];

  final MatrizModuleRegistry _moduleRegistry = MatrizModuleRegistry();
  final DeviceHardwareService _deviceHardware = DeviceHardwareService();
  final GeoLogisticsService _geoLogistics = GeoLogisticsService();
  final OfflineSyncService _offlineSync = OfflineSyncService();
  final RbacAuditService _rbacAudit = RbacAuditService();
  final RealtimeSocketMqttService _realtimeSocketMqtt = RealtimeSocketMqttService();
  final RichChatService _richChat = RichChatService();
  final AdvancedNotificationsService _advancedNotifications = AdvancedNotificationsService();
  final MediaCapturePlayerService _mediaCapturePlayer = MediaCapturePlayerService();
  final AiOrchestratorService _aiOrchestrator = AiOrchestratorService();
  final MultimediaMusicStudioService _multimediaMusicStudio = MultimediaMusicStudioService();
  final AerospaceSpaceService _aerospaceSpace = AerospaceSpaceService();
  final CashRegisterService _cashRegister = CashRegisterService();
  final PaymentSplitService _paymentSplit = PaymentSplitService();
  final FiscalPrinterService _fiscalPrinter = FiscalPrinterService();
  final ScannerSignatureService _scannerSignature = ScannerSignatureService();
  final BusinessEnginesService _businessEngines = BusinessEnginesService();
  final I18nGlobalLocalizationService _i18nGlobal =
      I18nGlobalLocalizationService();
  bool _coreModulesRegistered = false;

  MatrizPlugavelConfig get config => _config;
  MatrizModuleRegistry get moduleRegistry => _moduleRegistry;
  DeviceHardwareService get deviceHardware => _deviceHardware;
  GeoLogisticsService get geoLogistics => _geoLogistics;
  OfflineSyncService get offlineSync => _offlineSync;
  RbacAuditService get rbacAudit => _rbacAudit;
  RealtimeSocketMqttService get realtimeSocketMqtt => _realtimeSocketMqtt;
  RichChatService get richChat => _richChat;
  AdvancedNotificationsService get advancedNotifications => _advancedNotifications;
  MediaCapturePlayerService get mediaCapturePlayer => _mediaCapturePlayer;
  AiOrchestratorService get aiOrchestrator => _aiOrchestrator;
  MultimediaMusicStudioService get multimediaMusicStudio => _multimediaMusicStudio;
  AerospaceSpaceService get aerospaceSpace => _aerospaceSpace;
  CashRegisterService get cashRegister => _cashRegister;
  PaymentSplitService get paymentSplit => _paymentSplit;
  FiscalPrinterService get fiscalPrinter => _fiscalPrinter;
  ScannerSignatureService get scannerSignature => _scannerSignature;
  BusinessEnginesService get businessEngines => _businessEngines;
  I18nGlobalLocalizationService get i18nGlobal => _i18nGlobal;

  String get themeMode => _themeMode;
  bool get isDarkMode => _themeMode != 'light';
  String get activeLocale => _activeLocale;
  MatrizMultiTenantContext get tenantContext => _tenantContext;
  bool get initialized => _initialized;
  bool get isSyncing => _isSyncing;
  String get syncSource => _syncSource;
  String? get lastSyncedAt => _lastSyncedAt;
  String? get lastError => _lastError;
  int get pendingGenericOutboxCount => _pendingGenericOutboxCount;
  List<Map<String, dynamic>> get recentEntities => _recentEntities;

  int get totalModulesCount => _config.modules.length;
  int get enabledModulesCount =>
      _config.modules.values.where((m) => m.enabled).length;

  void _ensureCoreModulesRegistered() {
    if (_coreModulesRegistered) return;
    _moduleRegistry.registerAll([
      _deviceHardware,
      _geoLogistics,
      _offlineSync,
      _rbacAudit,
      _realtimeSocketMqtt,
      _richChat,
      _advancedNotifications,
      _mediaCapturePlayer,
      _aiOrchestrator,
      _multimediaMusicStudio,
      _aerospaceSpace,
      _cashRegister,
      _paymentSplit,
      _fiscalPrinter,
      _scannerSignature,
      _businessEngines,
      _i18nGlobal,
    ]);
    _coreModulesRegistered = true;
  }

  String get appDisplayTitle {
    final segName = _config.segmentProfile.segmentName.trim();
    if (segName.isNotEmpty) return segName;
    return _config.matrixName;
  }

  bool isModuleEnabled(String moduleId, {bool fallback = false}) =>
      _config.isEnabled(moduleId, fallback: fallback);

  String credential(String moduleId, String key, {String fallback = ''}) =>
      _config.credential(moduleId, key, fallback: fallback);

  /// Inicializa rapidamente a partir do cache local e dispara sincronização remota sem travar o boot.
  Future<void> initialize(OmniBackendService backend) async {
    if (_initialized) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedRaw = prefs.getString(_configCacheKey);
      if (cachedRaw != null && cachedRaw.trim().isNotEmpty) {
        final decoded = jsonDecode(cachedRaw);
        if (decoded is Map) {
          _config = MatrizPlugavelConfig.fromJson(
            Map<String, dynamic>.from(decoded),
          );
          _syncSource = 'local_cache';
        }
      }

      final savedTheme = prefs.getString(_themePrefKey);
      if (savedTheme == 'light' || savedTheme == 'dark') {
        _themeMode = savedTheme!;
      } else {
        _themeMode = _config.defaultThemeMode == 'light' ? 'light' : 'dark';
      }

      final savedLocale = prefs.getString(_localePrefKey);
      if (savedLocale != null && savedLocale.trim().isNotEmpty) {
        _activeLocale = savedLocale.trim();
      } else if (_config.segmentProfile.defaultLocale.trim().isNotEmpty) {
        _activeLocale = _config.segmentProfile.defaultLocale.trim();
      }

      final savedTenant = prefs.getString(_tenantPrefKey);
      if (savedTenant != null) {
        _tenantContext.tenantId = savedTenant;
      }

      await refreshOutboxCount();
    } catch (_) {}

    _ensureCoreModulesRegistered();
    await _moduleRegistry.initializeAll(_config);
    _rbacAudit.remoteSink = (entry) async {
      await backend.upsertGenericEntity(
        entityType: 'audit_trail',
        entityId: entry.entryId,
        tenantId: _tenantContext.tenantId,
        payload: entry.toJson(),
      );
    };
    _richChat.remotePublisher = (msg) async {
      final res = await backend.upsertGenericEntity(
        entityType: 'rich_chat_message',
        entityId: msg.messageId,
        tenantId: _tenantContext.tenantId,
        payload: msg.toJson(),
      );
      return res['success'] == true;
    };

    _initialized = true;
    notifyListeners();

    // Sincronização assíncrona com PHP / Firebase RTDB
    Future<void>.delayed(const Duration(milliseconds: 250), () {
      syncWithBackend(backend);
    });
  }

  Future<void> refreshOutboxCount() async {
    final pending = await MatrizLocalCacheService(_config).listPendingOperations();
    _pendingGenericOutboxCount = pending.length;
    notifyListeners();
  }

  Future<bool> syncWithBackend(OmniBackendService backend) async {
    if (_isSyncing) return false;
    _isSyncing = true;
    _lastError = null;
    notifyListeners();

    try {
      final res = await backend.fetchMatrizPlugavelConfig();
      final data = res['data'];
      if (res['success'] == true &&
          data is Map &&
          data['config'] is Map &&
          (data['config'] as Map)['modules'] is Map) {
        final cfgMap = Map<String, dynamic>.from(data['config'] as Map);
        _config = MatrizPlugavelConfig.fromJson(cfgMap);
        _syncSource = data['local_fallback'] == true ? 'firebase_rtdb' : 'php_sql';
        _lastSyncedAt = DateTime.now().toIso8601String();

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_configCacheKey, jsonEncode(_config.toJson()));
        if (!prefs.containsKey(_themePrefKey)) {
          _themeMode = _config.defaultThemeMode == 'light' ? 'light' : 'dark';
        }
        if (!prefs.containsKey(_localePrefKey) &&
            _config.segmentProfile.defaultLocale.trim().isNotEmpty) {
          _activeLocale = _config.segmentProfile.defaultLocale.trim();
        }
        await refreshOutboxCount();
        await _moduleRegistry.reconfigureAll(_config);
        _isSyncing = false;
        notifyListeners();
        return true;
      }

      // Fallback direto RTDB/cache pelo utilitário da matriz
      final fallbackCfg = await MatrizPlugavelConfig.loadWithSync();
      if (fallbackCfg.modules.isNotEmpty) {
        _config = fallbackCfg;
        _syncSource = 'rtdb_or_default';
        _lastSyncedAt = DateTime.now().toIso8601String();
        await _moduleRegistry.reconfigureAll(_config);
      }
      await refreshOutboxCount();
      _isSyncing = false;
      notifyListeners();
      return true;
    } catch (e) {
      _lastError = e.toString();
      _isSyncing = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> setThemeMode(String mode) async {
    final normalized = mode.trim().toLowerCase() == 'light' ? 'light' : 'dark';
    _themeMode = normalized;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themePrefKey, normalized);
    } catch (_) {}
  }

  Future<void> toggleThemeMode() async {
    await setThemeMode(isDarkMode ? 'light' : 'dark');
  }

  Future<void> setLocale(String locale) async {
    final clean = locale.trim();
    if (clean.isEmpty) return;
    _activeLocale = clean;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_localePrefKey, clean);
    } catch (_) {}
  }

  Future<void> setTenant({
    required String tenantId,
    String unitId = '',
    String role = MatrizRoles.admin,
  }) async {
    _tenantContext.tenantId = tenantId.trim();
    _tenantContext.unitId = unitId.trim();
    _tenantContext.role = role;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tenantPrefKey, _tenantContext.tenantId);
    } catch (_) {}
  }

  Future<Map<String, dynamic>> upsertDiagnosticEntity(
    OmniBackendService backend, {
    required String entityType,
    required Map<String, dynamic> data,
    String entityId = '',
  }) async {
    final enriched = await MatrizExtensionRegistry.runHook(
      'before_entity_save',
      {'entity_type': entityType, 'entity_id': entityId, 'data': data},
    );
    final res = await backend.upsertGenericEntity(
      entityType: entityType,
      entityId: entityId,
      tenantId: _tenantContext.tenantId,
      payload: Map<String, dynamic>.from(
        (enriched['data'] as Map?) ?? data,
      ),
    );
    await refreshOutboxCount();
    await refreshEntities(backend, entityType: entityType);
    return res;
  }

  Future<void> refreshEntities(
    OmniBackendService backend, {
    String entityType = 'all',
  }) async {
    final res = await backend.listGenericEntities(
      entityType: entityType,
      tenantId: _tenantContext.tenantId,
    );
    final raw = res['data'] is Map ? (res['data'] as Map)['entities'] : null;
    if (raw is List) {
      _recentEntities = raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      notifyListeners();
    }
  }
}
