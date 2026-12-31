import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../providers/omni_driver_provider.dart';
import '../services/backends_service.dart';
import '../services/inteligence_marketing_service.dart';
import '../services/sound_service.dart';

/// Aba Exclusiva do Dono (wp-admin) dentro do Painel Mobile:
/// Gerencia Catálogo de APIs (Gratuitas & Pagas), Custos Brutos, Margens de Lucro por API,
/// Modo de Upgrade (Customizável vs Preço Global), Políticas Help Live, Taxas/Credenciais/Anti-Ban
/// das 31 Plataformas de Marketing e Auditoria de Pedidos de Upgrade.
class OwnerApiCatalogTab extends StatefulWidget {
  const OwnerApiCatalogTab({super.key});

  @override
  State<OwnerApiCatalogTab> createState() => _OwnerApiCatalogTabState();
}

class _OwnerApiCatalogTabState extends State<OwnerApiCatalogTab> {
  bool _loading = false;
  bool _saving = false;
  String? _feedback;
  bool _feedbackIsError = false;

  String _upgradeMode = 'customizable';
  final _baseMonthlyCtrl = TextEditingController(text: '49.90');
  final _baseLifetimeCtrl = TextEditingController(text: '499.00');
  final _globalMonthlyCtrl = TextEditingController(text: '149.90');
  final _globalLifetimeCtrl = TextEditingController(text: '1390.00');

  bool _liveEnabled = true;
  String _liveProvider = 'gemini_live';
  final _liveFreeLimitCtrl = TextEditingController(text: '3');
  final _livePaidLimitCtrl = TextEditingController(text: '40');

  String _copyAiProvider = 'gemini';
  final _workerUrlCtrl = TextEditingController(text: 'http://127.0.0.1:8090');
  final _mktFilterCtrl = TextEditingController();
  String _mktFilterQuery = '';

  List<Map<String, dynamic>> _apis = [];
  List<Map<String, dynamic>> _copyAiProviders = [];
  List<Map<String, dynamic>> _mktCatalog = [];
  Map<String, bool> _mktEnabled = {};
  Map<String, double> _mktFees = {};
  Map<String, double> _mktRpaFees = {};
  Map<String, String> _mktModes = {};
  Map<String, Map<String, String>> _mktCreds = {};
  Map<String, Map<String, int>> _mktRates = {};
  List<Map<String, dynamic>> _orders = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAll());
  }

  @override
  void dispose() {
    _baseMonthlyCtrl.dispose();
    _baseLifetimeCtrl.dispose();
    _globalMonthlyCtrl.dispose();
    _globalLifetimeCtrl.dispose();
    _liveFreeLimitCtrl.dispose();
    _livePaidLimitCtrl.dispose();
    _workerUrlCtrl.dispose();
    _mktFilterCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final backends = context.read<BackendsService>();
      final drv = context.read<OmniDriverProvider>();
      final token = drv.authSession?.sessionToken ?? '';
      final email = drv.driver.email ?? drv.authSession?.email ?? '';

      final catRes = await backends.getOwnerApiCatalog(
        ownerSessionToken: token,
        email: email,
      );
      if (catRes['success'] == true && catRes['data'] is Map) {
        final d = Map<String, dynamic>.from(catRes['data'] as Map);
        _upgradeMode = (d['upgrade_mode'] ?? 'customizable').toString();
        _baseMonthlyCtrl.text =
            ((d['app_base_monthly_price'] as num?)?.toDouble() ?? 49.90)
                .toStringAsFixed(2);
        _baseLifetimeCtrl.text =
            ((d['app_base_lifetime_price'] as num?)?.toDouble() ?? 499.00)
                .toStringAsFixed(2);
        _globalMonthlyCtrl.text =
            ((d['global_bundle_monthly_price'] as num?)?.toDouble() ?? 149.90)
                .toStringAsFixed(2);
        _globalLifetimeCtrl.text =
            ((d['global_bundle_lifetime_price'] as num?)?.toDouble() ?? 1390.00)
                .toStringAsFixed(2);
        if (d['help_live_policy'] is Map) {
          final lp = Map<String, dynamic>.from(d['help_live_policy'] as Map);
          _liveEnabled = lp['live_mode_enabled_by_owner'] != false;
          _liveProvider = (lp['active_provider'] ?? 'gemini_live').toString();
          _liveFreeLimitCtrl.text =
              (lp['free_daily_session_limit'] ?? 3).toString();
          _livePaidLimitCtrl.text =
              (lp['paid_daily_session_limit'] ?? 40).toString();
        }
        if (d['apis'] is List) {
          _apis = (d['apis'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }

      final ordRes = await backends.listUpgradeOrdersForOwner(
        ownerSessionToken: token,
        email: email,
      );
      if (ordRes['success'] == true && ordRes['data'] is Map) {
        final rawOrders = (ordRes['data'] as Map)['orders'];
        if (rawOrders is List) {
          _orders = rawOrders
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }

      final mktRes = await backends.getMarketingConfigAndRates(
        ownerSessionToken: token,
        ownerEmail: email,
      );
      if (mktRes['success'] == true && mktRes['data'] is Map) {
        final md = Map<String, dynamic>.from(mktRes['data'] as Map);
        _copyAiProvider = (md['active_copy_ai_provider'] ?? 'gemini').toString();
        final wUrl = (md['python_worker_url'] ?? '').toString();
        if (wUrl.isNotEmpty) _workerUrlCtrl.text = wUrl;

        if (md['available_copy_ai_providers'] is List) {
          _copyAiProviders = (md['available_copy_ai_providers'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        if (md['channel_catalog_public'] is List) {
          _mktCatalog = (md['channel_catalog_public'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        if (md['enabled_channels'] is Map) {
          _mktEnabled = (md['enabled_channels'] as Map).map(
            (k, v) => MapEntry(k.toString(), v == true),
          );
        }
        if (md['channel_fees'] is Map) {
          _mktFees = (md['channel_fees'] as Map).map(
            (k, v) => MapEntry(k.toString(), (v as num?)?.toDouble() ?? 0.0),
          );
        }
        if (md['channel_rpa_fees'] is Map) {
          _mktRpaFees = (md['channel_rpa_fees'] as Map).map(
            (k, v) => MapEntry(k.toString(), (v as num?)?.toDouble() ?? 0.0),
          );
        }
        if (md['channel_modes'] is Map) {
          _mktModes = (md['channel_modes'] as Map).map(
            (k, v) => MapEntry(k.toString(), v.toString()),
          );
        }
        if (md['official_credentials'] is Map) {
          _mktCreds = (md['official_credentials'] as Map).map((k, v) {
            final m = v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
            return MapEntry(
              k.toString(),
              m.map((ck, cv) => MapEntry(ck.toString(), (cv ?? '').toString())),
            );
          });
        }
        if (md['rate_policies'] is Map) {
          _mktRates = (md['rate_policies'] as Map).map((k, v) {
            final m = v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
            return MapEntry(k.toString(), {
              'hourly': (m['hourly'] as num?)?.toInt() ?? 4,
              'daily': (m['daily'] as num?)?.toInt() ?? 20,
              'min_delay_sec': (m['min_delay_sec'] as num?)?.toInt() ?? 120,
            });
          });
        }
      }

      if (_mktCatalog.isEmpty) {
        _mktCatalog = InteligenceMarketingService.defaultChannelCatalog
            .map((c) => {
                  'id': c.id,
                  'label': c.label,
                  'group_label': c.groupLabel,
                  'default_mode': dispatchModeToWire(c.defaultMode),
                  'supports_official_api': c.supportsOfficialApi,
                  'supports_rpa': c.supportsRpa,
                  'enabled': c.enabled,
                  'official_api_fee': c.configurableFee,
                  'rpa_fee': c.rpaFee,
                  'credential_fields': c.credentialFields,
                })
            .toList();
      }
      for (final ch in _mktCatalog) {
        final cid = (ch['id'] ?? '').toString();
        if (cid.isEmpty) continue;
        _mktEnabled.putIfAbsent(cid, () => ch['enabled'] != false);
        _mktFees.putIfAbsent(
            cid, () => (ch['official_api_fee'] as num?)?.toDouble() ?? 0.0);
        _mktRpaFees.putIfAbsent(
            cid, () => (ch['rpa_fee'] as num?)?.toDouble() ?? _mktFees[cid]!);
        _mktModes.putIfAbsent(
            cid, () => (ch['default_mode'] ?? 'official_api').toString());
        _mktCreds.putIfAbsent(cid, () => <String, String>{});
        _mktRates.putIfAbsent(
            cid, () => {'hourly': 4, 'daily': 20, 'min_delay_sec': 120});
      }
    } catch (e) {
      _feedback = 'Erro ao carregar catálogo de APIs: $e';
      _feedbackIsError = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveCatalogAndPricing() async {
    setState(() {
      _saving = true;
      _feedback = null;
    });
    try {
      final backends = context.read<BackendsService>();
      final drv = context.read<OmniDriverProvider>();
      final token = drv.authSession?.sessionToken ?? '';
      final email = drv.driver.email ?? drv.authSession?.email ?? '';

      final res = await backends.saveOwnerApiCatalog({
        'session_token': token,
        'owner_session_token': token,
        'email': email,
        'owner_email': email,
        'upgrade_mode': _upgradeMode,
        'app_base_monthly_price':
            double.tryParse(_baseMonthlyCtrl.text.replaceAll(',', '.')) ?? 49.90,
        'app_base_lifetime_price':
            double.tryParse(_baseLifetimeCtrl.text.replaceAll(',', '.')) ??
                499.00,
        'global_bundle_monthly_price':
            double.tryParse(_globalMonthlyCtrl.text.replaceAll(',', '.')) ??
                149.90,
        'global_bundle_lifetime_price':
            double.tryParse(_globalLifetimeCtrl.text.replaceAll(',', '.')) ??
                1390.00,
        'help_live_policy': {
          'live_mode_enabled_by_owner': _liveEnabled,
          'active_provider': _liveProvider,
          'free_daily_session_limit':
              int.tryParse(_liveFreeLimitCtrl.text) ?? 3,
          'paid_daily_session_limit':
              int.tryParse(_livePaidLimitCtrl.text) ?? 40,
        },
        'apis': _apis,
      });

      final mktRes = await backends.saveOwnerMarketingConfig({
        'session_token': token,
        'owner_session_token': token,
        'email': email,
        'owner_email': email,
        'active_copy_ai_provider': _copyAiProvider,
        'python_worker_url': _workerUrlCtrl.text.trim(),
        'enabled_channels': _mktEnabled,
        'channel_fees': _mktFees,
        'channel_rpa_fees': _mktRpaFees,
        'channel_modes': _mktModes,
        'official_credentials': _mktCreds,
        'rate_policies': _mktRates,
      });

      try {
        await context.read<InteligenceMarketingService>().initialize(
              asOwner: true,
              ownerSessionToken: token,
              ownerEmail: email,
            );
      } catch (_) {}

      if (res['success'] == true && mktRes['success'] == true) {
        await OmniSoundService.playSuccess();
        if (!mounted) return;
        setState(() {
          _feedback =
              'Catálogo, margens, Help Live e todas as 31 plataformas de Marketing salvos!';
          _feedbackIsError = false;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _feedback =
              (res['error'] ?? mktRes['error'] ?? 'Falha ao salvar.').toString();
          _feedbackIsError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: OmniTheme.neonCyan));
    }

    final aiItems = _copyAiProviders.isNotEmpty
        ? _copyAiProviders
        : const [
            {'id': 'gemini', 'label': 'Google Gemini 2.5 Flash'},
            {'id': 'groq', 'label': 'Groq Llama 3.3 70B'},
            {'id': 'openai', 'label': 'OpenAI GPT-4o / GPT-4.1'},
            {'id': 'anthropic', 'label': 'Anthropic Claude 3.5/3.7'},
          ];
    final validCopyAi = aiItems.any((e) => e['id'] == _copyAiProvider)
        ? _copyAiProvider
        : aiItems.first['id'].toString();

    final query = _mktFilterQuery.trim().toLowerCase();
    final filteredCatalog = _mktCatalog.where((ch) {
      if (query.isEmpty) return true;
      final label = (ch['label'] ?? '').toString().toLowerCase();
      final group = (ch['group_label'] ?? '').toString().toLowerCase();
      final cid = (ch['id'] ?? '').toString().toLowerCase();
      return label.contains(query) ||
          group.contains(query) ||
          cid.contains(query);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (_feedback != null)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: OmniTheme.neonCardDecoration(
              borderColor:
                  _feedbackIsError ? OmniTheme.rose500 : OmniTheme.neonEmerald,
            ),
            child: Text(
              _feedback!,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: _feedbackIsError
                    ? OmniTheme.rose500
                    : OmniTheme.neonEmerald,
              ),
            ),
          ),

        // Card 1: Modo de Upgrade & Preços
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const OmniPillBadge(
                    text: 'PREÇOS, MARGENS & MODO DE UPGRADE',
                    color: OmniTheme.neonCyan,
                    icon: Icons.monetization_on_rounded,
                  ),
                  IconButton(
                    onPressed: _loadAll,
                    icon: const Icon(Icons.refresh_rounded,
                        color: OmniTheme.neonCyan),
                  ),
                ],
              ),
              RadioListTile<String>(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: OmniTheme.neonCyan,
                value: 'customizable',
                groupValue: _upgradeMode,
                onChanged: (v) =>
                    setState(() => _upgradeMode = v ?? 'customizable'),
                title: const Text('Customizável (Checkboxes por capacidade)',
                    style: TextStyle(fontSize: 12, color: Colors.white)),
              ),
              RadioListTile<String>(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: OmniTheme.neonCyan,
                value: 'default_global',
                groupValue: _upgradeMode,
                onChanged: (v) =>
                    setState(() => _upgradeMode = v ?? 'default_global'),
                title: const Text('Preço Global Único (Pacote Completo)',
                    style: TextStyle(fontSize: 12, color: Colors.white)),
              ),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: _baseMonthlyCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12),
                          decoration: const InputDecoration(
                              labelText: 'Base Mensal (R\$)'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: _baseLifetimeCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12),
                          decoration: const InputDecoration(
                              labelText: 'Base Vitalício (R\$)'))),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: _globalMonthlyCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12),
                          decoration: const InputDecoration(
                              labelText: 'Global Mensal (R\$)'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: _globalLifetimeCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12),
                          decoration: const InputDecoration(
                              labelText: 'Global Vitalício (R\$)'))),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Card 2: Governança Help Live & Marketing PRO Global
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OmniPillBadge(
                text: 'HELP LIVE & PUBLICADOR MULTICANAL (31 PLATAFORMAS)',
                color: OmniTheme.amber400,
                icon: Icons.live_help_rounded,
              ),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: OmniTheme.neonEmerald,
                value: _liveEnabled,
                onChanged: (v) => setState(() => _liveEnabled = v),
                title: const Text('Habilitar Modo Live dentro da Ajuda',
                    style: TextStyle(fontSize: 12, color: Colors.white)),
              ),
              DropdownButtonFormField<String>(
                value: _liveProvider,
                dropdownColor: OmniTheme.slate900,
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration:
                    const InputDecoration(labelText: 'Provedor Live Ativo'),
                items: const [
                  DropdownMenuItem(
                      value: 'gemini_live',
                      child: Text('Google Gemini Multimodal Live')),
                  DropdownMenuItem(
                      value: 'openai_realtime',
                      child: Text('OpenAI Realtime API')),
                ],
                onChanged: (v) =>
                    setState(() => _liveProvider = v ?? 'gemini_live'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: validCopyAi,
                isExpanded: true,
                dropdownColor: OmniTheme.slate900,
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration: const InputDecoration(
                    labelText: 'IA de Copywriting de Marketing'),
                items: aiItems
                    .map(
                      (p) => DropdownMenuItem<String>(
                        value: p['id'].toString(),
                        child: Text((p['label'] ?? p['id']).toString(),
                            overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) =>
                    setState(() => _copyAiProvider = v ?? validCopyAi),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _workerUrlCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration: const InputDecoration(
                    labelText: 'URL Worker Python RPA (FastAPI Anti-Ban)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _mktFilterCtrl,
                onChanged: (v) => setState(() => _mktFilterQuery = v),
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration: InputDecoration(
                  labelText:
                      'Filtrar Canais (${filteredCatalog.length}/${_mktCatalog.length})',
                  prefixIcon: const Icon(Icons.search_rounded,
                      size: 18, color: OmniTheme.neonCyan),
                ),
              ),
              const SizedBox(height: 8),
              ...filteredCatalog.map((ch) {
                final cid = (ch['id'] ?? '').toString();
                final label = (ch['label'] ?? cid).toString();
                final group = (ch['group_label'] ?? '').toString();
                final isEnabled = _mktEnabled[cid] ?? true;
                final apiFee = _mktFees[cid] ?? 0.0;
                final rpaFee = _mktRpaFees[cid] ?? apiFee;
                final supportsApi = ch['supports_official_api'] != false;
                final supportsRpa = ch['supports_rpa'] != false;
                final curMode =
                    _mktModes[cid] ?? (ch['default_mode'] ?? 'official_api').toString();
                final credFields = ch['credential_fields'] is List
                    ? (ch['credential_fields'] as List)
                        .map((e) => e.toString())
                        .toList()
                    : const <String>[];
                final credsMap = _mktCreds.putIfAbsent(cid, () => <String, String>{});
                final rateMap = _mktRates.putIfAbsent(
                    cid, () => {'hourly': 4, 'daily': 20, 'min_delay_sec': 120});
                final allCredKeys = <String>{
                  ...credFields,
                  ...credsMap.keys,
                }.toList();

                return Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: OmniTheme.neonCardDecoration(
                    active: isEnabled,
                    radius: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: OmniTheme.neonEmerald,
                        value: isEnabled,
                        onChanged: (v) => setState(() => _mktEnabled[cid] = v),
                        title: Text(label,
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                        subtitle: Text('$group • id: $cid',
                            style: const TextStyle(
                                fontSize: 10.5, color: OmniTheme.slate400)),
                      ),
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Taxa API Oficial (+/-):',
                                style: TextStyle(
                                    fontSize: 11, color: OmniTheme.slate300)),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.remove_circle_outline,
                                size: 17, color: OmniTheme.rose500),
                            onPressed: () => setState(() {
                              _mktFees[cid] = (apiFee - 1.0).clamp(0.0, 9999.0);
                            }),
                          ),
                          Text('R\$ ${apiFee.toStringAsFixed(2)}',
                              style: OmniTheme.monoStyle(
                                  fontSize: 11, color: OmniTheme.neonEmerald)),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.add_circle_outline,
                                size: 17, color: OmniTheme.neonCyan),
                            onPressed: () => setState(() {
                              _mktFees[cid] = (apiFee + 1.0).clamp(0.0, 9999.0);
                            }),
                          ),
                        ],
                      ),
                      if (supportsRpa)
                        Row(
                          children: [
                            const Expanded(
                              child: Text('Taxa RPA Anti-Ban (+/-):',
                                  style: TextStyle(
                                      fontSize: 11, color: OmniTheme.slate300)),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.remove_circle_outline,
                                  size: 17, color: OmniTheme.rose500),
                              onPressed: () => setState(() {
                                _mktRpaFees[cid] =
                                    (rpaFee - 1.0).clamp(0.0, 9999.0);
                              }),
                            ),
                            Text('R\$ ${rpaFee.toStringAsFixed(2)}',
                                style: OmniTheme.monoStyle(
                                    fontSize: 11, color: OmniTheme.amber400)),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.add_circle_outline,
                                  size: 17, color: OmniTheme.neonCyan),
                              onPressed: () => setState(() {
                                _mktRpaFees[cid] =
                                    (rpaFee + 1.0).clamp(0.0, 9999.0);
                              }),
                            ),
                          ],
                        ),
                      if (supportsApi && supportsRpa) ...[
                        const SizedBox(height: 4),
                        DropdownButtonFormField<String>(
                          value: curMode == 'python_browser_rpa'
                              ? 'python_browser_rpa'
                              : 'official_api',
                          dropdownColor: OmniTheme.slate900,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 11.5),
                          decoration: const InputDecoration(
                              labelText: 'Modo Padrão de Disparo'),
                          items: const [
                            DropdownMenuItem(
                                value: 'official_api',
                                child: Text('API Oficial (Prioritária)')),
                            DropdownMenuItem(
                                value: 'python_browser_rpa',
                                child: Text('Python Playwright RPA Anti-Ban')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _mktModes[cid] = v);
                          },
                        ),
                      ],
                      if (supportsApi || supportsRpa)
                        Theme(
                          data: Theme.of(context)
                              .copyWith(dividerColor: Colors.transparent),
                          child: ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            iconColor: OmniTheme.neonCyan,
                            collapsedIconColor: OmniTheme.slate400,
                            title: const Text(
                              'Credenciais OAuth/API & Limites Anti-Ban',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: OmniTheme.neonCyan),
                            ),
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      key: ValueKey('rate_${cid}_h'),
                                      initialValue:
                                          (rateMap['hourly'] ?? 4).toString(),
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 11),
                                      decoration: const InputDecoration(
                                          labelText: 'Máx/Hora'),
                                      onChanged: (v) => rateMap['hourly'] =
                                          int.tryParse(v) ?? 4,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: TextFormField(
                                      key: ValueKey('rate_${cid}_d'),
                                      initialValue:
                                          (rateMap['daily'] ?? 20).toString(),
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 11),
                                      decoration: const InputDecoration(
                                          labelText: 'Máx/Dia'),
                                      onChanged: (v) => rateMap['daily'] =
                                          int.tryParse(v) ?? 20,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: TextFormField(
                                      key: ValueKey('rate_${cid}_s'),
                                      initialValue:
                                          (rateMap['min_delay_sec'] ?? 120)
                                              .toString(),
                                      keyboardType: TextInputType.number,
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 11),
                                      decoration: const InputDecoration(
                                          labelText: 'Delay (s)'),
                                      onChanged: (v) =>
                                          rateMap['min_delay_sec'] =
                                              int.tryParse(v) ?? 120,
                                    ),
                                  ),
                                ],
                              ),
                              ...allCredKeys.map(
                                (fk) => Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: TextFormField(
                                    key: ValueKey('cred_${cid}_$fk'),
                                    initialValue: credsMap[fk] ?? '',
                                    style: OmniTheme.monoStyle(
                                        fontSize: 11, color: Colors.white),
                                    decoration:
                                        InputDecoration(labelText: fk),
                                    onChanged: (val) =>
                                        credsMap[fk] = val.trim(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Card 3: Catálogo de APIs (Custo Bruto, Margem %, Ativação & Credenciais)
        ..._apis.map((api) {
          final rawCost = (api['raw_cost_monthly'] as num?)?.toDouble() ?? 0.0;
          final margin = (api['profit_margin_pct'] as num?)?.toDouble() ?? 0.0;
          final finalVal = rawCost * (1 + (margin / 100.0));
          final creds = api['credentials'] is Map
              ? Map<String, dynamic>.from(api['credentials'] as Map)
              : <String, dynamic>{};
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration:
                OmniTheme.neonCardDecoration(active: api['enabled'] == true),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  activeColor: OmniTheme.neonEmerald,
                  value: api['enabled'] == true,
                  onChanged: (v) => setState(() => api['enabled'] = v),
                  title: Text(
                    (api['label'] ?? api['id'] ?? '').toString(),
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white),
                  ),
                  subtitle: Text(
                    'Custo: R\$ ${rawCost.toStringAsFixed(2)} • Margem: ${margin.toStringAsFixed(0)}% • Final: R\$ ${finalVal.toStringAsFixed(2)}',
                    style: OmniTheme.monoStyle(
                        fontSize: 10.5, color: OmniTheme.neonCyan),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        initialValue: rawCost.toStringAsFixed(2),
                        keyboardType: TextInputType.number,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 11.5),
                        decoration:
                            const InputDecoration(labelText: 'Custo Bruto (R\$)'),
                        onChanged: (v) => api['raw_cost_monthly'] =
                            double.tryParse(v.replaceAll(',', '.')) ?? rawCost,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        initialValue: margin.toStringAsFixed(1),
                        keyboardType: TextInputType.number,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 11.5),
                        decoration:
                            const InputDecoration(labelText: 'Margem (%)'),
                        onChanged: (v) => api['profit_margin_pct'] =
                            double.tryParse(v.replaceAll(',', '.')) ?? margin,
                      ),
                    ),
                  ],
                ),
                if (creds.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  ...creds.entries.map(
                    (ce) => Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: TextFormField(
                        initialValue: ce.value?.toString() ?? '',
                        style: OmniTheme.monoStyle(
                            fontSize: 11, color: Colors.white),
                        decoration:
                            InputDecoration(labelText: 'Credencial: ${ce.key}'),
                        onChanged: (val) {
                          creds[ce.key] = val;
                          api['credentials'] = creds;
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        }),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _saving ? null : _saveCatalogAndPricing,
            icon: const Icon(Icons.save_rounded, size: 17),
            label: Text(_saving
                ? 'Salvando...'
                : 'Salvar Catálogo de APIs & Canais de Marketing'),
          ),
        ),
        const SizedBox(height: 14),

        if (_orders.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: OmniTheme.neonCardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Auditoria de Upgrades de Usuários (${_orders.length})',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: OmniTheme.neonEmerald),
                ),
                const SizedBox(height: 8),
                ..._orders.take(15).map(
                      (o) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '• ${o['order_id']} | ${o['user_email']} | R\$ ${o['server_total_amount']} | ${o['status']}',
                          style: OmniTheme.monoStyle(
                              fontSize: 11, color: OmniTheme.slate300),
                        ),
                      ),
                    ),
              ],
            ),
          ),
      ],
    );
  }
}
