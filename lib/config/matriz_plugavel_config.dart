import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'omni_integration_contracts.dart';

/// Espelho 1:1 de `/matriz_plugavel.json` e `/src/config/matrizCatalog.ts`
/// Responsável por carregar, cachear e consultar módulos ativos/inativos,
/// credenciais configuráveis e extensões modulares de nicho no app Dart/Flutter.
class MatrizModuleEntry {
  final bool enabled;
  final String category;
  final String label;
  final String status;
  final Map<String, String> credentials;

  const MatrizModuleEntry({
    required this.enabled,
    required this.category,
    required this.label,
    required this.status,
    required this.credentials,
  });

  factory MatrizModuleEntry.fromJson(Map<String, dynamic> json) {
    final rawCreds = json['credentials'];
    final creds = <String, String>{};
    if (rawCreds is Map) {
      rawCreds.forEach((key, value) {
        creds[key.toString()] = value?.toString() ?? '';
      });
    }
    return MatrizModuleEntry(
      enabled: json['enabled'] == true,
      category: (json['category'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      status: (json['status'] ?? 'configurable_blank').toString(),
      credentials: creds,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'category': category,
        'label': label,
        'status': status,
        'credentials': credentials,
      };
}

class MatrizCustomExtension {
  final String id;
  final String name;
  final String description;
  final bool enabled;
  final String hookPoint;
  final String configJson;

  const MatrizCustomExtension({
    required this.id,
    required this.name,
    required this.description,
    required this.enabled,
    required this.hookPoint,
    required this.configJson,
  });

  factory MatrizCustomExtension.fromJson(Map<String, dynamic> json) {
    return MatrizCustomExtension(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      enabled: json['enabled'] != false,
      hookPoint: (json['hook_point'] ?? 'after_entity_save').toString(),
      configJson: (json['config_json'] ?? '{}').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'enabled': enabled,
        'hook_point': hookPoint,
        'config_json': configJson,
      };
}

class MatrizSegmentProfile {
  final String segmentId;
  final String segmentName;
  final String businessModelType;
  final String segmentDescription;
  final bool multiTenantEnabled;
  final String defaultLocale;
  final List<String> supportedLocales;

  const MatrizSegmentProfile({
    this.segmentId = 'nexus_classificados',
    this.segmentName = 'Nexus Super Classificados',
    this.businessModelType = 'marketplace_liberal',
    this.segmentDescription =
        'Super App de Classificados Completo: produtos, serviços, veículos, imóveis, vagas, vitrines PRO, negociação em tempo real, chamadas WebRTC e inteligência logística/climática.',
    this.multiTenantEnabled = true,
    this.defaultLocale = 'pt_BR',
    this.supportedLocales = const ['pt_BR', 'en_US', 'es_ES'],
  });

  factory MatrizSegmentProfile.fromJson(Map<String, dynamic> json) {
    final rawLocales = json['supported_locales'];
    return MatrizSegmentProfile(
      segmentId: (json['segment_id'] ?? '').toString(),
      segmentName: (json['segment_name'] ?? '').toString(),
      businessModelType:
          (json['business_model_type'] ?? 'saas_nicho_planos').toString(),
      segmentDescription: (json['segment_description'] ?? '').toString(),
      multiTenantEnabled: json['multi_tenant_enabled'] == true,
      defaultLocale: (json['default_locale'] ?? 'pt_BR').toString(),
      supportedLocales: rawLocales is List
          ? rawLocales.map((e) => e.toString()).toList()
          : const ['pt_BR', 'en_US', 'es_ES'],
    );
  }

  Map<String, dynamic> toJson() => {
        'segment_id': segmentId,
        'segment_name': segmentName,
        'business_model_type': businessModelType,
        'segment_description': segmentDescription,
        'multi_tenant_enabled': multiTenantEnabled,
        'default_locale': defaultLocale,
        'supported_locales': supportedLocales,
      };
}

class MatrizPlugavelConfig {
  static const String _cacheKey = 'omni_matriz_plugavel_config_v2';

  final String schemaVersion;
  final String matrixName;
  final String projectSlug;
  final String mode;
  final String defaultThemeMode;
  final bool allowLightThemeToggle;
  final MatrizSegmentProfile segmentProfile;
  final Map<String, MatrizModuleEntry> modules;
  final List<MatrizCustomExtension> customExtensions;
  final String updatedAt;

  const MatrizPlugavelConfig({
    this.schemaVersion = '2.0.0',
    this.matrixName = 'Nexus Super Classificados',
    this.projectSlug = 'nexus_super_classificados',
    this.mode = 'classifieds_marketplace_pro',
    this.defaultThemeMode = 'dark',
    this.allowLightThemeToggle = true,
    this.segmentProfile = const MatrizSegmentProfile(),
    this.modules = const {},
    this.customExtensions = const [],
    this.updatedAt = '',
  });

  bool isEnabled(String moduleId, {bool fallback = false}) {
    final entry = modules[moduleId];
    if (entry == null) return fallback;
    return entry.enabled;
  }

  String credential(
    String moduleId,
    String key, {
    String fallback = '',
  }) {
    final entry = modules[moduleId];
    if (entry == null) return fallback;
    final val = entry.credentials[key];
    if (val == null || val.trim().isEmpty) return fallback;
    return val.trim();
  }

  List<MatrizCustomExtension> activeExtensionsForHook(String hookPoint) {
    return customExtensions
        .where((e) => e.enabled && e.hookPoint == hookPoint)
        .toList();
  }

  factory MatrizPlugavelConfig.fromJson(Map<String, dynamic> json) {
    final rawModules = json['modules'];
    final parsedModules = <String, MatrizModuleEntry>{};
    if (rawModules is Map) {
      rawModules.forEach((key, value) {
        if (value is Map) {
          parsedModules[key.toString()] = MatrizModuleEntry.fromJson(
            Map<String, dynamic>.from(value),
          );
        }
      });
    }

    final rawExts = json['custom_extensions'];
    final parsedExts = <MatrizCustomExtension>[];
    if (rawExts is List) {
      for (final item in rawExts) {
        if (item is Map) {
          parsedExts.add(
            MatrizCustomExtension.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final visual = json['visual_identity'] is Map
        ? Map<String, dynamic>.from(json['visual_identity'] as Map)
        : const <String, dynamic>{};

    final seg = json['segment_profile'] is Map
        ? Map<String, dynamic>.from(json['segment_profile'] as Map)
        : const <String, dynamic>{};

    return MatrizPlugavelConfig(
      schemaVersion: (json['schema_version'] ?? '2.0.0').toString(),
      matrixName:
          (json['matrix_name'] ?? 'Nexus Super Classificados').toString(),
      projectSlug:
          (json['project_slug'] ?? 'nexus_super_classificados').toString(),
      mode: (json['mode'] ?? 'classifieds_marketplace_pro').toString(),
      defaultThemeMode: (visual['default_theme_mode'] ?? 'dark').toString(),
      allowLightThemeToggle: visual['allow_light_theme_toggle'] != false,
      segmentProfile: MatrizSegmentProfile.fromJson(seg),
      modules: parsedModules,
      customExtensions: parsedExts,
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'schema_version': schemaVersion,
        'matrix_name': matrixName,
        'project_slug': projectSlug,
        'mode': mode,
        'segment_profile': segmentProfile.toJson(),
        'visual_identity': {
          'theme_preset': 'neon_luxuoso',
          'preserve_existing_visuals': true,
          'default_theme_mode': defaultThemeMode,
          'allow_light_theme_toggle': allowLightThemeToggle,
        },
        'modules': modules.map((k, v) => MapEntry(k, v.toJson())),
        'custom_extensions': customExtensions.map((e) => e.toJson()).toList(),
        'updated_at': updatedAt,
      };

  static MatrizPlugavelConfig defaultNeutral() {
    return MatrizPlugavelConfig(
      modules: {
        // 1. Banco de Dados & Armazenamento
        'db_realtime_database': const MatrizModuleEntry(
          enabled: true,
          category: 'banco_dados_armazenamento',
          label: 'Firebase Realtime Database',
          status: 'preserved_ready',
          credentials: {
            'database_url': OmniRtdbConfig.databaseUrl,
            'auth_secret': '',
          },
        ),
        'db_mysql_php': const MatrizModuleEntry(
          enabled: true,
          category: 'banco_dados_armazenamento',
          label: 'MySQL / PDO (Backend Seguro PHP)',
          status: 'preserved_ready',
          credentials: {'driver': 'mysql', 'uses_wp_config': 'true'},
        ),
        'db_cloud_firestore': const MatrizModuleEntry(
          enabled: false,
          category: 'banco_dados_armazenamento',
          label: 'Cloud Firestore',
          status: 'configurable_blank',
          credentials: {
            'project_id': '',
            'database_id': '(default)',
            'root_collection': 'omni_entities',
          },
        ),
        'storage_media': const MatrizModuleEntry(
          enabled: true,
          category: 'banco_dados_armazenamento',
          label: 'Armazenamento de Arquivos e Mídia (Storage / S3 / PHP Upload)',
          status: 'configurable_blank',
          credentials: {
            'provider': 'firebase_storage',
            'firebase_storage_bucket': 'catalogo-dropshipping-b9546.firebasestorage.app',
            's3_endpoint': '',
            's3_bucket': '',
            's3_access_key': '',
            's3_secret_key': '',
          },
        ),
        'cache_offline_sync': const MatrizModuleEntry(
          enabled: true,
          category: 'banco_dados_armazenamento',
          label: 'Cache Local / Offline e Fila de Sincronização (SQLite / Hive / SharedPreferences)',
          status: 'preserved_ready',
          credentials: {
            'engine': 'shared_preferences_and_outbox',
            'sqlite_db_name': 'omni_matriz_offline.db',
            'hive_box_name': 'omni_matriz_cache',
          },
        ),
        'multi_tenant': const MatrizModuleEntry(
          enabled: false,
          category: 'banco_dados_armazenamento',
          label: 'Estrutura Multi-Unidade / Multi-Empresa (Multi-Tenant)',
          status: 'configurable_blank',
          credentials: {
            'tenant_header': 'X-Tenant-Id',
            'default_tenant_id': '',
            'isolation_mode': 'logical_tenant_id',
          },
        ),
        // 2. Autenticação & Segurança
        'auth_email_password': const MatrizModuleEntry(
          enabled: true,
          category: 'autenticacao_seguranca',
          label: 'Login e Cadastro E-mail / Senha + Sessão Segura',
          status: 'preserved_ready',
          credentials: {},
        ),
        'auth_phone_sms_otp': const MatrizModuleEntry(
          enabled: false,
          category: 'autenticacao_seguranca',
          label: 'Login por Telefone / SMS / OTP',
          status: 'configurable_blank',
          credentials: {
            'provider': '',
            'account_sid': '',
            'auth_token': '',
            'sender_id': '',
          },
        ),
        'auth_google': const MatrizModuleEntry(
          enabled: true,
          category: 'autenticacao_seguranca',
          label: 'Login Social Google',
          status: 'preserved_ready',
          credentials: {'web_client_id': ''},
        ),
        'auth_apple': const MatrizModuleEntry(
          enabled: false,
          category: 'autenticacao_seguranca',
          label: 'Login Social Apple',
          status: 'configurable_blank',
          credentials: {
            'service_id': '',
            'team_id': '',
            'key_id': '',
            'redirect_uri': '',
          },
        ),
        'auth_biometrics_native': const MatrizModuleEntry(
          enabled: true,
          category: 'autenticacao_seguranca',
          label: 'Biometria Nativa (Impressão Digital / FaceID) & Facial',
          status: 'preserved_ready',
          credentials: {},
        ),
        'auth_password_recovery': const MatrizModuleEntry(
          enabled: true,
          category: 'autenticacao_seguranca',
          label: 'Recuperação de Senha',
          status: 'configurable_blank',
          credentials: {'reset_token_ttl_minutes': '30'},
        ),
        'auth_rbac_permissions': const MatrizModuleEntry(
          enabled: true,
          category: 'autenticacao_seguranca',
          label: 'Papéis, Perfis e Permissões Granulares (RBAC)',
          status: 'generalized_ready',
          credentials: {'roles': 'admin,operator,partner,customer'},
        ),
        'security_php_audit': const MatrizModuleEntry(
          enabled: true,
          category: 'autenticacao_seguranca',
          label: 'Auditoria de Sessão, Antifraude e Proteção Backend PHP',
          status: 'preserved_ready',
          credentials: {},
        ),
        // 3. Pagamentos & Financeiro
        'pay_mercadopago_pix': const MatrizModuleEntry(
          enabled: true,
          category: 'pagamentos_financeiro',
          label: 'Mercado Pago (Pix, QR Code, Checkout, Links e Webhooks)',
          status: 'preserved_ready',
          credentials: {
            'managed_in_php': 'backend_php/class-omni-classificados-backend-pro.php',
            'webhook_url': '',
          },
        ),
        'pay_other_gateways': const MatrizModuleEntry(
          enabled: false,
          category: 'pagamentos_financeiro',
          label: 'Outros Gateways / Carteiras Digitais (Stripe / PayPal)',
          status: 'preserved_ready',
          credentials: {'stripe_publishable_key': '', 'paypal_client_id': ''},
        ),
        'finance_wallet_ledger': const MatrizModuleEntry(
          enabled: true,
          category: 'pagamentos_financeiro',
          label: 'Carteira Digital, Saldo, Extrato, Entradas e Saídas',
          status: 'generalized_ready',
          credentials: {'default_currency': 'BRL'},
        ),
        'finance_splits_coupons_tax': const MatrizModuleEntry(
          enabled: true,
          category: 'pagamentos_financeiro',
          label: 'Repasses/Comissões de Anúncios, Impulsionamento, Cupons e Regras Fiscais',
          status: 'generalized_ready',
          credentials: {
            'default_commission_percent': '6.5',
            'default_tax_regime': 'simplesNacional',
            'default_tax_rate_percent': '6.0',
            'invoice_issuer_name': 'NEXUS SUPER CLASSIFICADOS',
          },
        ),
        // 4. Notificações & Comunicação
        'comm_fcm_push': const MatrizModuleEntry(
          enabled: true,
          category: 'notificacoes_comunicacao',
          label: 'Firebase Cloud Messaging (Foreground, Background e App Fechado)',
          status: 'preserved_ready',
          credentials: {
            'android_channel_id': 'omni_matriz_high_channel',
            'service_account_managed_in_php': 'true',
          },
        ),
        'comm_webrtc_voice_call': const MatrizModuleEntry(
          enabled: true,
          category: 'notificacoes_comunicacao',
          label: 'Chamada de Voz P2P em Tempo Real (Firebase RTDB + WebRTC)',
          status: 'generalized_ready',
          credentials: {
            'rtdb_node': MatrizRtdbPaths.voiceCallsRoot,
            'stun_server': 'stun:stun.l.google.com:19302',
            'turn_server_url': '',
            'turn_username': '',
            'turn_credential': '',
          },
        ),
        'comm_alerts_local_tts': const MatrizModuleEntry(
          enabled: true,
          category: 'notificacoes_comunicacao',
          label: 'Alertas Sonoros/Visuais, Notificações Agendadas e Síntese de Voz (TTS)',
          status: 'preserved_ready',
          credentials: {'paid_tts_provider': '', 'paid_tts_api_key': ''},
        ),
        'comm_realtime_chat': const MatrizModuleEntry(
          enabled: true,
          category: 'notificacoes_comunicacao',
          label: 'Chat em Tempo Real e Central de Mensagens/Avisos',
          status: 'generalized_ready',
          credentials: {'rtdb_chat_node': 'chat_rooms'},
        ),
        'comm_email_sms_whatsapp': const MatrizModuleEntry(
          enabled: false,
          category: 'notificacoes_comunicacao',
          label: 'E-mail Transacional, SMS e WhatsApp (API / Webhook)',
          status: 'configurable_blank',
          credentials: {
            'smtp_host': '',
            'smtp_port': '587',
            'smtp_user': '',
            'smtp_pass': '',
            'whatsapp_api_url': '',
            'whatsapp_api_token': '',
            'sms_webhook_url': '',
          },
        ),
        // 5. Localização & Mapas
        'geo_gps_tracking': const MatrizModuleEntry(
          enabled: true,
          category: 'localizacao_mapas',
          label: 'GPS em Tempo Real (Uso e Segundo Plano) + Filtro Kalman',
          status: 'preserved_ready',
          credentials: {},
        ),
        'geo_interactive_maps': const MatrizModuleEntry(
          enabled: true,
          category: 'localizacao_mapas',
          label: 'Mapas Interativos, Geocodificação e Rotas/Distância (OSM / OSRM)',
          status: 'preserved_ready',
          credentials: {'google_maps_api_key': ''},
        ),
        'geo_autocomplete_geofence': const MatrizModuleEntry(
          enabled: false,
          category: 'localizacao_mapas',
          label: 'Autocompletar de Endereços e Cercas Virtuais (Geofencing)',
          status: 'configurable_blank',
          credentials: {
            'default_geofence_radius_meters': '250',
            'autocomplete_provider': 'nominatim_photon',
          },
        ),
        // 6. Recursos Nativos do Celular
        'hw_camera_gallery_audio': const MatrizModuleEntry(
          enabled: true,
          category: 'recursos_nativos_celular',
          label: 'Câmera (Foto/Vídeo), Galeria/Arquivos, Microfone/Áudio e Vibração',
          status: 'preserved_ready',
          credentials: {},
        ),
        'hw_qr_barcode_scanner': const MatrizModuleEntry(
          enabled: true,
          category: 'recursos_nativos_celular',
          label: 'Leitura de QR Code de Anúncios, Placas e Código de Barras',
          status: 'generalized_ready',
          credentials: {'supported_formats': 'qr,ean13,ean8,code128'},
        ),
        'hw_device_sensors_utilities': const MatrizModuleEntry(
          enabled: true,
          category: 'recursos_nativos_celular',
          label: 'Lanterna/Flash, Acelerômetro, Conectividade/Rede, Bateria, Share, Deep Links e PDF',
          status: 'generalized_ready',
          credentials: {
            'deep_link_scheme': 'nexusclassificados',
            'deep_link_host': 'anuncio',
          },
        ),
        // 7. Operações, Cadastros & Utilitários
        'ops_generic_entities': const MatrizModuleEntry(
          enabled: true,
          category: 'operacoes_cadastros_utilitarios',
          label: 'Cadastros de Anúncios, Lojas/Vitrines, Negociações, Visitas e Avaliações',
          status: 'generalized_ready',
          credentials: {},
        ),
        'ops_catalog_inventory_workflow': const MatrizModuleEntry(
          enabled: true,
          category: 'operacoes_cadastros_utilitarios',
          label: 'Catálogo Multi-Categoria, Lotes/Estoque de Lojistas e Agenda de Visitas/Test-Drives',
          status: 'generalized_ready',
          credentials: {
            'workflow_states': 'rascunho,ativo,em_negociacao,reservado,vendido,expirado',
          },
        ),
        'ops_translation_i18n': const MatrizModuleEntry(
          enabled: true,
          category: 'operacoes_cadastros_utilitarios',
          label: 'APIs de Tradução e Internacionalização (i18n / Múltiplos Idiomas)',
          status: 'preserved_ready',
          credentials: {
            'provider': 'spinozza',
            'api_url': 'https://api.spinozza.ai/v1/translate',
            'api_key': '',
          },
        ),
        'ops_cep_document_lookup': const MatrizModuleEntry(
          enabled: true,
          category: 'operacoes_cadastros_utilitarios',
          label: 'Consulta de CEP/Endereço (ViaCEP) e Validação CPF/CNPJ/Documentos',
          status: 'preserved_ready',
          credentials: {'cnpj_lookup_api_url': '', 'cnpj_lookup_api_key': ''},
        ),
        'ops_webhooks_reports_export': const MatrizModuleEntry(
          enabled: true,
          category: 'operacoes_cadastros_utilitarios',
          label: 'Webhooks Entrada/Saída, Relatórios/Dashboards, Busca Avançada e Exportação CSV/JSON/PDF',
          status: 'generalized_ready',
          credentials: {'outbound_webhook_url': '', 'outbound_webhook_secret': ''},
        ),
        // Blocos A–H (Motores Core Plugáveis)
        'device_hardware_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_c_hardware_mobile',
          label: 'Hardware Nativo Mobile Completo (Bloco C)',
          status: 'generalized_ready',
          credentials: {
            'critical_battery_threshold_percent': '15',
            'shake_threshold_g': '2.4',
            'enable_accelerometer': 'true',
            'enable_gyroscope': 'true',
            'enable_magnetometer': 'true',
            'enable_proximity': 'true',
            'default_audio_route': 'speaker',
            'deep_link_scheme': 'nexusclassificados',
            'deep_link_host': 'anuncio',
          },
        ),
        'geo_logistics_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_e_logistica_offline_rbac',
          label: 'Geolocalização Avançada, Cercas Virtuais Poligonais & Frete Dinâmico (Bloco E)',
          status: 'configurable_blank',
          credentials: {
            'default_geofence_radius_meters': '250',
            'base_freight_fee': '6.0',
            'per_km_rate': '2.2',
            'per_kg_rate': '0.5',
            'peak_hours_multiplier': '1.25',
            'peak_hours': '11,12,18,19,20',
            'tracking_interval_seconds': '15',
          },
        ),
        'offline_sync_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_e_logistica_offline_rbac',
          label: 'Persistência Offline-First Estruturada & Fila Background Workmanager (Bloco E)',
          status: 'configurable_blank',
          credentials: {
            'engine': 'indexed_local_store',
            'sqlite_db_name': 'projeto_generico_offline.db',
            'conflict_strategy': 'latestTimestampWins',
            'workmanager_interval_minutes': '15',
            'cache_ttl_hours': '72',
            'max_retry_attempts': '5',
          },
        ),
        'rbac_audit_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_e_logistica_offline_rbac',
          label: 'RBAC Multi-Cargo, Biometria Crítica & Auditoria Imutável SHA-256 (Bloco E)',
          status: 'configurable_blank',
          credentials: {
            'roles': 'admin,manager,operator,production,partner,customer',
            'require_biometric_critical_ops': 'true',
            'max_local_audit_entries': '500',
            'critical_operations':
                'cancel_record,apply_discount,close_cash_register,approve_payout,delete_entity,change_permissions',
          },
        ),
        'realtime_socket_mqtt_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_a_comunicacao_avancada',
          label: 'WebSocket Bidirecional & Broker MQTT 3.1.1 (Bloco A)',
          status: 'configurable_blank',
          credentials: {
            'ws_url': '',
            'mqtt_broker_host': '',
            'mqtt_broker_port': '1883',
            'mqtt_ws_url': '',
            'mqtt_client_id': 'matriz_core_client',
            'mqtt_username': '',
            'mqtt_password': '',
            'heartbeat_seconds': '20',
            'reconnect_delay_ms': '3000',
            'default_topics': 'matriz/events/#,kds/orders/+,iot/telemetry/+',
          },
        ),
        'rich_chat_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_a_comunicacao_avancada',
          label: 'Chat Rico (Áudio na Hora, Foto/Vídeo/Doc, Recibos & Fila Offline) (Bloco A)',
          status: 'configurable_blank',
          credentials: {
            'rtdb_chat_node': 'chat_rooms',
            'max_audio_duration_seconds': '120',
            'max_attachment_mb': '25',
            'enable_read_receipts': 'true',
            'auto_flush_offline': 'true',
            'upload_endpoint_url': '',
          },
        ),
        'advanced_notifications_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_a_comunicacao_avancada',
          label: 'Notificações Interativas (Botões Aceitar/Recusar) & Perfis Sonoros (Bloco A)',
          status: 'configurable_blank',
          credentials: {
            'default_channel_id': 'omni_matriz_high_channel',
            'action_accept_label': 'Aceitar',
            'action_decline_label': 'Recusar',
            'enable_action_buttons': 'true',
            'sound_profile': 'dispatchBell',
          },
        ),
        'media_capture_player_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_a_comunicacao_avancada',
          label: 'Captura & Player Unificado de Mídia e Evidências (Bloco A)',
          status: 'configurable_blank',
          credentials: {
            'max_video_seconds': '60',
            'max_audio_seconds': '180',
            'image_quality': '88',
            'auto_save_metadata': 'true',
          },
        ),
        'ai_orchestrator_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_b_multimidia_ia',
          label: 'Orquestrador Plugável de IAs Gratuitas & Pagas (Gemini, Groq, OpenAI, Claude, Proxy PHP) (Bloco B)',
          status: 'configurable_blank',
          credentials: {
            'active_provider': 'gemini',
            'fallback_providers':
                'groq,huggingface,openai,anthropic,custom_php,local_heuristic',
            'gemini_api_key': '',
            'openai_api_key': '',
            'anthropic_api_key': '',
            'groq_api_key': '',
            'huggingface_api_key': '',
            'stability_api_key': '',
            'elevenlabs_api_key': '',
            'custom_php_proxy_url': '',
            'default_temperature': '0.4',
            'max_tokens': '1024',
            'prefer_free_first': 'true',
          },
        ),
        'multimedia_music_studio_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_b_multimidia_ia',
          label: 'Estúdio Multimídia, Composição WAV Multitrack & Partituras MIDI/MusicXML/ABC (Bloco B)',
          status: 'configurable_blank',
          credentials: {
            'default_bpm': '112',
            'default_time_signature': '4/4',
            'default_sample_rate': '22050',
            'default_key_signature': 'C',
            'max_tracks': '16',
            'ai_music_endpoint': '',
          },
        ),
        'aerospace_space_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_h_espaco_astronomia',
          label: 'Espaço Sideral, NASA Open APIs, Satélites TLE/ISS, Mapa Celeste & Clima Solar (Bloco H)',
          status: 'configurable_blank',
          credentials: {
            'nasa_api_key': 'DEMO_KEY',
            'celestrak_group': 'stations',
            'open_notify_iss_url': 'http://api.open-notify.org/iss-now.json',
            'noaa_swpc_kp_url':
                'https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json',
            'observer_lat': '-23.5505',
            'observer_lng': '-46.6333',
            'observer_alt_m': '760.0',
          },
        ),
        'cash_register_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_d_financeiro_fiscal',
          label: 'Caixa Avançado, Fluxo, Contas Pagar/Receber & DRE (Bloco D)',
          status: 'configurable_blank',
          credentials: {
            'default_currency': 'BRL',
            'require_blind_close': 'true',
            'max_bleeding_alert_amount': '1000.0',
            'default_tax_rate_pct': '6.0',
          },
        ),
        'payment_split_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_d_financeiro_fiscal',
          label: 'Split Multi-Recebedor, PIX EMV & Conciliação (Bloco D)',
          status: 'configurable_blank',
          credentials: {
            'default_platform_fee_pct': '8.0',
            'default_partner_pct': '12.0',
            'pix_fee_pct': '0.99',
            'credit_card_base_pct': '3.49',
            'debit_card_pct': '1.69',
            'default_pix_key': '',
            'merchant_name': 'NEXUS CLASSIFICADOS',
            'merchant_city': 'SAO PAULO',
          },
        ),
        'fiscal_printer_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_d_financeiro_fiscal',
          label: 'PDF Recibos, Etiquetas de Envio/Placa QR, Ponte Fiscal NFC-e/NF-e/NFS-e & ESC/POS (Bloco D)',
          status: 'generalized_ready',
          credentials: {
            'tax_regime': 'simplesNacional',
            'default_icms_pct': '4.0',
            'default_iss_pct': '3.0',
            'default_pis_cofins_pct': '1.65',
            'paper_width_mm': '80',
            'printer_ip': '',
            'printer_port': '9100',
            'fiscal_bridge_url': '',
            'issuer_name': 'NEXUS SUPER CLASSIFICADOS',
            'issuer_cnpj': '00.000.000/0001-00',
          },
        ),
        'scanner_signature_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_f_leitura_negocio',
          label: 'Scanner QR/Barras, OCR Documental & Assinatura Digital SHA-256 (Bloco F)',
          status: 'configurable_blank',
          credentials: {
            'supported_formats': 'qr,ean13,ean8,code128,pix,nfe',
            'require_signer_name': 'true',
            'auto_save_proof_files': 'true',
          },
        ),
        'business_engines_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_f_leitura_negocio',
          label: 'Agenda, Estoque/BOM, Fidelidade, BI & Exportação (.xlsx/.csv/.pdf) (Bloco F)',
          status: 'configurable_blank',
          credentials: {
            'default_slot_minutes': '30',
            'cashback_percent': '5.0',
            'points_per_currency': '1.0',
            'low_stock_alert_enabled': 'true',
            'brand_primary_hex': '#00FFCC',
          },
        ),
        'i18n_global_localization_module': const MatrizModuleEntry(
          enabled: true,
          category: 'bloco_g_internacionalizacao',
          label: 'i18n Global (ARB/RTL), Multi-Moeda, Unidades & CountryPolicyProfile (Bloco G)',
          status: 'configurable_blank',
          credentials: {
            'default_locale': 'pt_BR',
            'default_currency': 'BRL',
            'default_country_code': 'BR',
            'unit_system': 'metric',
            'fx_api_url': 'https://api.frankfurter.app/latest?from=USD',
          },
        ),
      },
    );
  }

  static Future<MatrizPlugavelConfig> loadWithSync({
    String? backendAjaxUrl,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    // 1. Tenta sincronizar com o Backend PHP (`matriz_get_plugavel_config`)
    if (backendAjaxUrl != null && backendAjaxUrl.trim().isNotEmpty) {
      try {
        final uri = Uri.parse(backendAjaxUrl.trim());
        final res = await http
            .post(
              uri,
              body: {
                'action': OmniRouterConfig.routerAction,
                'method': MatrizBackendMethods.matrizGetPlugavelConfig,
              },
            )
            .timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body);
          if (decoded is Map && decoded['config'] is Map) {
            final cfg = MatrizPlugavelConfig.fromJson(
              Map<String, dynamic>.from(decoded['config'] as Map),
            );
            await prefs.setString(_cacheKey, jsonEncode(cfg.toJson()));
            return cfg;
          }
        }
      } catch (_) {}
    }

    // 2. Fallback para nó sincronizado no Firebase RTDB (`/matriz_plugavel.json`)
    try {
      final rtdbRes = await http
          .get(
            Uri.parse(
              '${OmniRtdbConfig.databaseUrl}/${MatrizRtdbPaths.matrizPlugavel}.json',
            ),
          )
          .timeout(const Duration(seconds: 4));
      if (rtdbRes.statusCode == 200 && rtdbRes.body.trim() != 'null') {
        final decoded = jsonDecode(rtdbRes.body);
        if (decoded is Map) {
          final cfg = MatrizPlugavelConfig.fromJson(
            Map<String, dynamic>.from(decoded),
          );
          await prefs.setString(_cacheKey, jsonEncode(cfg.toJson()));
          return cfg;
        }
      }
    } catch (_) {}

    // 3. Fallback offline via cache local
    final cached = prefs.getString(_cacheKey);
    if (cached != null && cached.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(cached);
        if (decoded is Map) {
          return MatrizPlugavelConfig.fromJson(
            Map<String, dynamic>.from(decoded),
          );
        }
      } catch (_) {}
    }

    return MatrizPlugavelConfig.defaultNeutral();
  }
}

typedef MatrizHookCallback = Future<Map<String, dynamic>> Function(
  Map<String, dynamic> payload,
);

/// Ponto de extensão livre para registrar plugins/módulos específicos de nichos futuros
class MatrizExtensionRegistry {
  static final Map<String, List<MatrizHookCallback>> _hooks = {};

  static void register(String hookPoint, MatrizHookCallback callback) {
    _hooks.putIfAbsent(hookPoint, () => []).add(callback);
  }

  static void clear() {
    _hooks.clear();
  }

  static Future<Map<String, dynamic>> runHook(
    String hookPoint,
    Map<String, dynamic> initialPayload,
  ) async {
    var current = Map<String, dynamic>.from(initialPayload);
    final callbacks = _hooks[hookPoint] ?? const [];
    for (final fn in callbacks) {
      current = await fn(current);
    }
    return current;
  }
}
