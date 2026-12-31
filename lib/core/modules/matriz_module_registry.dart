import 'package:flutter/foundation.dart';
import '../../config/matriz_plugavel_config.dart';
import 'matriz_module_contract.dart';

/// Gerenciador Central de Módulos Plugáveis da Matriz (`Projeto Genérico Matriz`).
/// Mantém o registro único de todos os módulos em `lib/core/modules/`, coordena inicialização,
/// reconfiguração dinâmica via `/matriz_plugavel.json` e verificação de integridade.
class MatrizModuleRegistry extends ChangeNotifier {
  final Map<String, MatrizCoreModuleContract> _modules = {};
  final Map<String, MatrizModuleHealth> _healthSnapshots = {};
  MatrizPlugavelConfig _activeConfig = MatrizPlugavelConfig.defaultNeutral();
  bool _isInitializing = false;

  MatrizPlugavelConfig get activeConfig => _activeConfig;
  bool get isInitializing => _isInitializing;

  List<MatrizCoreModuleContract> get registeredModules =>
      List.unmodifiable(_modules.values);

  List<MatrizCoreModuleContract> get enabledModules =>
      _modules.values.where((m) => m.isEnabled).toList(growable: false);

  Map<String, MatrizModuleHealth> get healthSnapshots =>
      Map.unmodifiable(_healthSnapshots);

  void registerModule(MatrizCoreModuleContract module) {
    _modules[module.descriptor.moduleId] = module;
    notifyListeners();
  }

  void registerAll(Iterable<MatrizCoreModuleContract> modules) {
    for (final m in modules) {
      _modules[m.descriptor.moduleId] = m;
    }
    notifyListeners();
  }

  T? getModule<T extends MatrizCoreModuleContract>(String moduleId) {
    final found = _modules[moduleId];
    if (found is T) return found;
    return null;
  }

  bool isModuleEnabled(String moduleId) {
    final mod = _modules[moduleId];
    if (mod != null) return mod.isEnabled;
    return _activeConfig.isEnabled(moduleId);
  }

  Future<void> initializeAll(MatrizPlugavelConfig config) async {
    _isInitializing = true;
    _activeConfig = config;
    notifyListeners();

    for (final module in _modules.values) {
      try {
        await module.initialize(config);
        _healthSnapshots[module.descriptor.moduleId] =
            await module.checkHealth();
      } catch (e) {
        _healthSnapshots[module.descriptor.moduleId] = MatrizModuleHealth(
          moduleId: module.descriptor.moduleId,
          enabled: module.isEnabled,
          initialized: false,
          status: 'error',
          message: 'Falha ao inicializar módulo: $e',
          checkedAt: DateTime.now(),
        );
      }
    }

    _isInitializing = false;
    notifyListeners();
  }

  Future<void> reconfigureAll(MatrizPlugavelConfig config) async {
    _activeConfig = config;
    for (final module in _modules.values) {
      try {
        await module.reconfigure(config);
        _healthSnapshots[module.descriptor.moduleId] =
            await module.checkHealth();
      } catch (e) {
        _healthSnapshots[module.descriptor.moduleId] = MatrizModuleHealth(
          moduleId: module.descriptor.moduleId,
          enabled: module.isEnabled,
          initialized: false,
          status: 'error',
          message: 'Erro ao reconfigurar módulo: $e',
          checkedAt: DateTime.now(),
        );
      }
    }
    notifyListeners();
  }

  Future<Map<String, MatrizModuleHealth>> refreshAllHealth() async {
    for (final module in _modules.values) {
      _healthSnapshots[module.descriptor.moduleId] = await module.checkHealth();
    }
    notifyListeners();
    return healthSnapshots;
  }

  static const List<String> canonicalCoreModuleIds = [
    'realtime_socket_mqtt_module',
    'rich_chat_module',
    'advanced_notifications_module',
    'media_capture_player_module',
    'ai_orchestrator_module',
    'multimedia_music_studio_module',
    'device_hardware_module',
    'cash_register_module',
    'payment_split_module',
    'fiscal_printer_module',
    'geo_logistics_module',
    'offline_sync_module',
    'rbac_audit_module',
    'scanner_signature_module',
    'business_engines_module',
    'i18n_global_localization_module',
    'aerospace_space_module',
  ];

  Map<String, dynamic> verifyCatalogParity(MatrizPlugavelConfig config) {
    final missingInRegistry = canonicalCoreModuleIds
        .where((id) => !_modules.containsKey(id))
        .toList(growable: false);
    final missingInConfig = canonicalCoreModuleIds
        .where((id) => !config.modules.containsKey(id))
        .toList(growable: false);
    return {
      'canonical_core_count': canonicalCoreModuleIds.length,
      'registered_core_count': _modules.length,
      'catalog_total_count': config.modules.length,
      'missing_in_registry': missingInRegistry,
      'missing_in_config': missingInConfig,
      'parity_ok': missingInRegistry.isEmpty && missingInConfig.isEmpty,
    };
  }

  Map<String, Map<String, dynamic>> exportModulesCatalogSnapshot() {
    final out = <String, Map<String, dynamic>>{};
    for (final entry in _modules.entries) {
      out[entry.key] = entry.value.descriptor.toPlugavelModuleJson(
        enabled: entry.value.isEnabled,
      );
    }
    return out;
  }

  Future<void> disposeAll() async {
    for (final module in _modules.values) {
      await module.dispose();
    }
  }
}
