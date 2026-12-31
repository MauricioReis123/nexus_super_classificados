import '../../config/matriz_plugavel_config.dart';

/// Categorias canônicas dos módulos plugáveis da Matriz (Blocos A a H + Núcleo Base).
class MatrizCoreCategories {
  static const String blockACommunication = 'bloco_a_comunicacao_avancada';
  static const String blockBMultimediaAi = 'bloco_b_multimidia_ia';
  static const String blockCHardware = 'bloco_c_hardware_mobile';
  static const String blockDFinanceFiscal = 'bloco_d_financeiro_fiscal';
  static const String blockELogisticsSecurity = 'bloco_e_logistica_offline_rbac';
  static const String blockFBusinessOps = 'bloco_f_leitura_negocio';
  static const String blockGGlobalization = 'bloco_g_internacionalizacao';
  static const String blockHAerospace = 'bloco_h_espaco_astronomia';
}

/// Estado operacional de saúde de cada módulo plugável.
class MatrizModuleHealth {
  final String moduleId;
  final bool enabled;
  final bool initialized;
  final String status; // ready | disabled | degraded | error
  final String message;
  final DateTime checkedAt;
  final Map<String, dynamic> diagnostics;

  const MatrizModuleHealth({
    required this.moduleId,
    required this.enabled,
    required this.initialized,
    required this.status,
    required this.message,
    required this.checkedAt,
    this.diagnostics = const {},
  });

  Map<String, dynamic> toJson() => {
        'module_id': moduleId,
        'enabled': enabled,
        'initialized': initialized,
        'status': status,
        'message': message,
        'checked_at': checkedAt.toIso8601String(),
        'diagnostics': diagnostics,
      };
}

/// Metadados padronizados para exibição no painel de controle e espelhamento no JSON raiz.
class MatrizModuleDescriptor {
  final String moduleId;
  final String blockCode; // Ex.: "C", "E", "A"...
  final String category;
  final String displayName;
  final String description;
  final String version;
  final List<String> requiredCapabilities;
  final Map<String, String> defaultCredentialsSchema;

  const MatrizModuleDescriptor({
    required this.moduleId,
    required this.blockCode,
    required this.category,
    required this.displayName,
    required this.description,
    this.version = '1.0.0',
    this.requiredCapabilities = const [],
    this.defaultCredentialsSchema = const {},
  });

  Map<String, dynamic> toPlugavelModuleJson({required bool enabled}) => {
        'enabled': enabled,
        'category': category,
        'label': displayName,
        'status': 'configurable_blank',
        'block': blockCode,
        'version': version,
        'credentials': Map<String, String>.from(defaultCredentialsSchema),
      };
}

/// Contrato base obrigatório que todo módulo em `lib/core/modules/` deve implementar.
abstract class MatrizCoreModuleContract {
  MatrizModuleDescriptor get descriptor;

  bool get isEnabled;
  bool get isInitialized;

  Future<void> initialize(MatrizPlugavelConfig config);

  Future<void> reconfigure(MatrizPlugavelConfig config);

  Future<MatrizModuleHealth> checkHealth();

  Future<void> dispose();
}
