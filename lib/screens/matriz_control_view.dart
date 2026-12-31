import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/matriz_plugavel_config.dart';
import '../config/omni_theme.dart';
import '../core/modules/advanced_notifications_module/advanced_notifications_widget.dart';
import '../core/modules/aerospace_space_module/aerospace_space_widget.dart';
import '../core/modules/ai_orchestrator_module/ai_orchestrator_widget.dart';
import '../core/modules/business_engines_module/business_engines_widget.dart';
import '../core/modules/cash_register_module/cash_register_widget.dart';
import '../core/modules/device_hardware_module/device_hardware_widget.dart';
import '../core/modules/fiscal_printer_module/fiscal_printer_widget.dart';
import '../core/modules/geo_logistics_module/geo_logistics_widget.dart';
import '../core/modules/i18n_global_localization_module/i18n_global_localization_widget.dart';
import '../core/modules/media_capture_player_module/media_capture_player_widget.dart';
import '../core/modules/multimedia_music_studio_module/multimedia_music_studio_widget.dart';
import '../core/modules/offline_sync_module/offline_sync_widget.dart';
import '../core/modules/payment_split_module/payment_split_widget.dart';
import '../core/modules/rbac_audit_module/rbac_audit_widget.dart';
import '../core/modules/realtime_socket_mqtt_module/realtime_socket_mqtt_widget.dart';
import '../core/modules/rich_chat_module/rich_chat_widget.dart';
import '../core/modules/scanner_signature_module/scanner_signature_widget.dart';
import '../providers/matriz_plugavel_controller.dart';
import '../services/backend_service.dart';
import '../services/matriz_universal_services.dart';

/// Tela executiva de Controle, Diagnóstico e Plugagem da Matriz Universal White-Label no Flutter.
class MatrizControlView extends StatefulWidget {
  const MatrizControlView({super.key});

  @override
  State<MatrizControlView> createState() => _MatrizControlViewState();
}

class _MatrizControlViewState extends State<MatrizControlView> {
  static const Map<String, String> _categoryTitles = {
    'banco_dados_armazenamento': '1. Banco de Dados & Armazenamento',
    'autenticacao_seguranca': '2. Autenticação, Perfis & Segurança',
    'pagamentos_financeiro': '3. Pagamentos, Carteira & Financeiro',
    'notificacoes_comunicacao': '4. Notificações, WebRTC & Comunicação',
    'localizacao_mapas': '5. Localização, Mapas & Geofencing',
    'recursos_nativos_celular': '6. Hardware Nativo do Dispositivo',
    'operacoes_cadastros_utilitarios': '7. Operações, Workflow & i18n',
    'bloco_a_comunicacao_avancada': 'Bloco A • Comunicação Avançada & Mídia',
    'bloco_b_multimidia_ia': 'Bloco B • Multimídia, Partituras & Orquestrador IA',
    'bloco_c_hardware_mobile': 'Bloco C • Hardware Mobile Completo',
    'bloco_d_financeiro_fiscal': 'Bloco D • Financeiro, Caixa, Split & Fiscal/ESC-POS',
    'bloco_e_logistica_offline_rbac': 'Bloco E • Logística, Offline-First & RBAC',
    'bloco_f_leitura_negocio': 'Bloco F • Scanner, Assinatura & Motores de Negócio',
    'bloco_g_internacionalizacao': 'Bloco G • Internacionalização Global & Câmbio',
    'bloco_h_espaco_astronomia': 'Bloco H • Espaço Sideral, Satélites & Astronomia',
  };

  final TextEditingController _tenantCtrl = TextEditingController();
  final TextEditingController _entityTitleCtrl =
      TextEditingController(text: 'Registro Teste White-Label');
  final TextEditingController _translateCtrl =
      TextEditingController(text: 'Sistema pronto para operação');

  String _diagnosticMessage = '';
  bool _runningOp = false;

  @override
  void initState() {
    super.initState();
    final ctrl = context.read<MatrizPlugavelController>();
    _tenantCtrl.text = ctrl.tenantContext.tenantId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ctrl.refreshEntities(context.read<OmniBackendService>());
    });
  }

  @override
  void dispose() {
    _tenantCtrl.dispose();
    _entityTitleCtrl.dispose();
    _translateCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSync() async {
    final ctrl = context.read<MatrizPlugavelController>();
    final backend = context.read<OmniBackendService>();
    final ok = await ctrl.syncWithBackend(backend);
    if (!mounted) return;
    setState(() {
      _diagnosticMessage = ok
          ? 'Matriz sincronizada (${ctrl.syncSource}) — ${ctrl.enabledModulesCount}/${ctrl.totalModulesCount} módulos ativos.'
          : 'Falha ao sincronizar: ${ctrl.lastError ?? "erro desconhecido"}';
    });
  }

  Future<void> _handleTestEntityAndWorkflow() async {
    setState(() => _runningOp = true);
    try {
      final ctrl = context.read<MatrizPlugavelController>();
      final backend = context.read<OmniBackendService>();
      final res = await ctrl.upsertDiagnosticEntity(
        backend,
        entityType: 'diagnostic_sample',
        data: {
          'titulo': _entityTitleCtrl.text.trim(),
          'locale': ctrl.activeLocale,
          'theme': ctrl.themeMode,
        },
      );
      final entId =
          ((res['data'] as Map?)?['entity_id'] ?? 'diag_sample').toString();
      await backend.transitionGenericWorkflow(
        workflowId: 'wf_$entId',
        entityType: 'diagnostic_sample',
        entityId: entId,
        tenantId: ctrl.tenantContext.tenantId,
        targetState: 'em_andamento',
      );
      if (!mounted) return;
      setState(() {
        _diagnosticMessage =
            'Entidade $entId e workflow gravados (${res['data']?['local_fallback'] == true ? "Firebase RTDB" : "PHP + SQL + RTDB"}).';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _diagnosticMessage = 'Erro no teste: $e');
    } finally {
      if (mounted) setState(() => _runningOp = false);
    }
  }

  Future<void> _handleTestTranslate() async {
    setState(() => _runningOp = true);
    try {
      final ctrl = context.read<MatrizPlugavelController>();
      final backend = context.read<OmniBackendService>();
      final svc = MatrizTranslationService(ctrl.config);
      final translated = await svc.translate(
        text: _translateCtrl.text,
        targetLocale: ctrl.activeLocale,
        phpAjaxUrl: backend.resolvedAjaxUrl,
      );
      if (!mounted) return;
      setState(() {
        _diagnosticMessage = 'Resultado i18n (${ctrl.activeLocale}): "$translated"';
      });
    } finally {
      if (mounted) setState(() => _runningOp = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<MatrizPlugavelController>();
    final backend = context.watch<OmniBackendService>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? OmniTheme.bgCard : Colors.white;
    final borderCol = isDark
        ? OmniTheme.alpha(OmniTheme.neonCyan, 0.25)
        : const Color(0xFFE2E8F0);
    final accent = isDark ? OmniTheme.neonCyan : OmniTheme.neonTeal;
    final muted = isDark ? OmniTheme.slate400 : OmniTheme.slate500;

    final grouped = <String, List<MapEntry<String, MatrizModuleEntry>>>{};
    for (final entry in ctrl.config.modules.entries) {
      grouped.putIfAbsent(entry.value.category, () => []).add(entry);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Matriz Plugável & Diagnóstico',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            tooltip: isDark ? 'Alternar para Tema Claro' : 'Alternar para Neon Escuro',
            onPressed: ctrl.toggleThemeMode,
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              color: accent,
            ),
          ),
          IconButton(
            tooltip: 'Sincronizar PHP / RTDB',
            onPressed: ctrl.isSyncing ? null : _handleSync,
            icon: ctrl.isSyncing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: accent,
                    ),
                  )
                : Icon(Icons.sync_rounded, color: accent),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Cartão Resumo White-Label
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.extension_rounded, color: accent, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        ctrl.config.segmentProfile.segmentName.trim().isNotEmpty
                            ? ctrl.config.segmentProfile.segmentName
                            : 'Gabarito Mestre White-Label (Em Branco)',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    OmniPillBadge(
                      text: '${ctrl.enabledModulesCount}/${ctrl.totalModulesCount} ATIVOS',
                      color: accent,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Modo: ${ctrl.config.mode} • Fonte: ${ctrl.syncSource} • Fila Offline: ${backend.offlineQueueCount + ctrl.pendingGenericOutboxCount}',
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
                if (ctrl.config.segmentProfile.segmentDescription.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    ctrl.config.segmentProfile.segmentDescription,
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: ctrl.isSyncing ? null : _handleSync,
                    icon: const Icon(Icons.cloud_sync_rounded, size: 17),
                    label: Text(
                      ctrl.isSyncing
                          ? 'Sincronizando...'
                          : 'Sincronizar com PHP + Firebase RTDB',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_diagnosticMessage.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: OmniTheme.alpha(OmniTheme.neonEmerald, 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: OmniTheme.alpha(OmniTheme.neonEmerald, 0.4),
                ),
              ),
              child: Text(
                _diagnosticMessage,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: OmniTheme.neonEmerald,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Preferências de Tema, Idioma & Multi-Tenant
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Aparência, Idioma (i18n) e Multi-Tenant',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: ctrl.isDarkMode,
                  onChanged: (v) => ctrl.setThemeMode(v ? 'dark' : 'light'),
                  title: const Text(
                    'Tema Escuro Oficial (Neon Luxuoso)',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    ctrl.isDarkMode
                        ? 'Ativo: #080A0F + #00FFCC'
                        : 'Ativo: Tema Claro Complementar',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Text(
                      'Idioma:',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: ['pt_BR', 'en_US', 'es_ES']
                                .contains(ctrl.activeLocale)
                            ? ctrl.activeLocale
                            : 'pt_BR',
                        decoration: const InputDecoration(isDense: true),
                        items: const [
                          DropdownMenuItem(value: 'pt_BR', child: Text('Português (pt_BR)')),
                          DropdownMenuItem(value: 'en_US', child: Text('English (en_US)')),
                          DropdownMenuItem(value: 'es_ES', child: Text('Español (es_ES)')),
                        ],
                        onChanged: (val) {
                          if (val != null) ctrl.setLocale(val);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _tenantCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Tenant ID (Opcional)',
                          hintText: 'Ex: unidade_centro',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        ctrl.setTenant(tenantId: _tenantCtrl.text);
                        setState(() {
                          _diagnosticMessage = _tenantCtrl.text.trim().isEmpty
                              ? 'Contexto Multi-Tenant limpo (padrão neutro).'
                              : 'Tenant ativo: ${_tenantCtrl.text.trim()}';
                        });
                      },
                      child: const Text('Aplicar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Bancada de Teste Rápido (Entidades Genéricas / Workflow / Tradução)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bancada de Diagnóstico White-Label',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _entityTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Registro Genérico (Entidade + Workflow)',
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed:
                            _runningOp ? null : _handleTestEntityAndWorkflow,
                        icon: const Icon(Icons.account_tree_rounded, size: 16),
                        label: const Text('Gravar Entidade + Workflow'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _translateCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Teste API Tradução / i18n',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _runningOp ? null : _handleTestTranslate,
                      child: const Text('Traduzir'),
                    ),
                  ],
                ),
                if (ctrl.recentEntities.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Últimas entidades sincronizadas (${ctrl.recentEntities.length}):',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...ctrl.recentEntities.take(4).map(
                        (e) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '• [${e['entity_type'] ?? 'generic'}] ${e['entity_id'] ?? ''} (${e['status'] ?? 'ACTIVE'})',
                            style: OmniTheme.monoStyle(fontSize: 11, color: accent),
                          ),
                        ),
                      ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Motores Isolados Core (Blocos A, B, C, D, E, F, G e H)
          RealtimeSocketMqttControlCard(service: ctrl.realtimeSocketMqtt),
          const SizedBox(height: 10),
          RichChatControlCard(service: ctrl.richChat),
          const SizedBox(height: 10),
          AdvancedNotificationsControlCard(service: ctrl.advancedNotifications),
          const SizedBox(height: 10),
          MediaCapturePlayerControlCard(service: ctrl.mediaCapturePlayer),
          const SizedBox(height: 10),
          AiOrchestratorControlCard(service: ctrl.aiOrchestrator),
          const SizedBox(height: 10),
          MultimediaMusicStudioControlCard(service: ctrl.multimediaMusicStudio),
          const SizedBox(height: 10),
          DeviceHardwareControlCard(service: ctrl.deviceHardware),
          const SizedBox(height: 10),
          CashRegisterControlCard(service: ctrl.cashRegister),
          const SizedBox(height: 10),
          PaymentSplitControlCard(service: ctrl.paymentSplit),
          const SizedBox(height: 10),
          FiscalPrinterControlCard(service: ctrl.fiscalPrinter),
          const SizedBox(height: 10),
          GeoLogisticsControlCard(service: ctrl.geoLogistics),
          const SizedBox(height: 10),
          OfflineSyncControlCard(service: ctrl.offlineSync),
          const SizedBox(height: 10),
          RbacAuditControlCard(service: ctrl.rbacAudit),
          const SizedBox(height: 10),
          ScannerSignatureControlCard(service: ctrl.scannerSignature),
          const SizedBox(height: 10),
          BusinessEnginesControlCard(service: ctrl.businessEngines),
          const SizedBox(height: 10),
          I18nGlobalLocalizationControlCard(service: ctrl.i18nGlobal),
          const SizedBox(height: 10),
          AerospaceSpaceControlCard(service: ctrl.aerospaceSpace),
          const SizedBox(height: 12),

          // Mapeamento dos 7 Blocos do Catálogo Universal
          ..._categoryTitles.entries.map((cat) {
            final mods = grouped[cat.key] ?? const [];
            if (mods.isEmpty) return const SizedBox.shrink();
            final onCount = mods.where((m) => m.value.enabled).length;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          cat.value,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      OmniPillBadge(
                        text: '$onCount/${mods.length}',
                        color: onCount > 0 ? OmniTheme.neonEmerald : muted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...mods.map((entry) {
                    final m = entry.value;
                    final color =
                        m.enabled ? OmniTheme.neonEmerald : OmniTheme.slate500;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(
                            m.enabled
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 16,
                            color: color,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.label,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${entry.key}${m.credentials.isNotEmpty ? ' • ${m.credentials.length} param(s)' : ''}',
                                  style: TextStyle(fontSize: 10.5, color: muted),
                                ),
                              ],
                            ),
                          ),
                          OmniPillBadge(
                            text: m.enabled ? 'ON' : 'OFF',
                            color: color,
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            );
          }),

          if (ctrl.config.customExtensions.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: borderCol),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Extensões Modulares de Nicho (${ctrl.config.customExtensions.length})',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...ctrl.config.customExtensions.map(
                    (ext) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.extension_rounded,
                        color: ext.enabled ? accent : muted,
                      ),
                      title: Text(ext.name),
                      subtitle: Text('${ext.hookPoint} — ${ext.description}'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
