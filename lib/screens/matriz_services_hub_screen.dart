import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../core/modules/fiscal_printer_module/fiscal_printer_contract.dart';
import '../providers/omni_driver_provider.dart';
import '../services/ai_engine_service.dart';
import '../services/compilance_service.dart';
import '../services/entitlements_and_billing_service.dart';
import '../services/help_service.dart';
import '../services/inteligence_hardwares_service.dart';
import '../services/inteligence_marketing_service.dart';
import '../services/pdf_service.dart';
import '../services/segment_context_service.dart';
import '../services/seguranca_acesso_service.dart';
import '../services/sound_service.dart';

/// Hub Central dos Motores Especializados da Matriz Plugável (Tema Neon Luxuoso):
/// 1) Ajuda & Modo Live (Gemini Live / OpenAI Realtime estritamente dentro da Ajuda);
/// 2) Upgrade & Planos (Customizável por capacidades ou Preço Global via Mercado Pago);
/// 3) Hardwares & Impressão (USB/BT/TCP + Diagnóstico por Voz + Balança + Hardware Custom);
/// 4) PDFs & OCR Documental (Upload %PDF-, Geração, Merge, Impressão e Share);
/// 5) Marketing Híbrido & RPA (Copy IA, Taxas editáveis +/-, OS Share, Python Worker);
/// 6) Segmento & Análise de Crédito (Presets Marketplace/SaaS + Bureaus opcionais).
class MatrizServicesHubScreen extends StatefulWidget {
  final int initialTabIndex;

  const MatrizServicesHubScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  @override
  State<MatrizServicesHubScreen> createState() =>
      _MatrizServicesHubScreenState();
}

class _MatrizServicesHubScreenState extends State<MatrizServicesHubScreen> {
  // Ajuda Live
  final _livePromptCtrl = TextEditingController();
  bool _outdoorMode = false;
  String _capturedFrameBase64 = '';
  String _capturedFrameLabel = '';

  // Upgrade
  bool _upgradeLifetime = false;
  final Set<String> _selectedCapIds = <String>{};
  UpgradeCheckoutOrder? _activeOrder;
  String _paymentMethod = 'pix';

  // Hardwares & Impressão
  final _tcpProbeCtrl = TextEditingController(text: '192.168.0.100');
  final _printTitleCtrl = TextEditingController(text: 'Comprovante Nexus Classificados');
  final _printContentCtrl = TextEditingController(
    text: 'NEXUS SUPER CLASSIFICADOS\nDOCUMENTO OPERACIONAL\nSTATUS: OK',
  );
  HardwareDeviceProfile? _selectedHardware;
  HardwareDiagnosticResult? _lastHwDiagnostic;

  // PDFs & OCR
  final _pdfTitleCtrl = TextEditingController(text: 'Relatório Oficial Nexus');
  final _pdfCustomerCtrl = TextEditingController(text: 'Cliente Nexus');
  final _pdfWatermarkCtrl = TextEditingController(text: 'NEXUS VERIFICADO');
  PdfOcrExtractedFields? _lastOcr;

  // Marketing Híbrido
  final _mktTitleCtrl = TextEditingController();
  final _mktPriceCtrl = TextEditingController(text: 'R\$ 0,00');
  final _mktHighlightsCtrl = TextEditingController();
  final _mktCopyCtrl = TextEditingController();
  final _mktBudgetCtrl = TextEditingController(text: '0.00');
  final _mktUrlCtrl = TextEditingController();
  final _waRecipientsCtrl = TextEditingController();
  final Set<String> _mktSelectedChannels = <String>{'app_direct_marketplace'};
  final Map<String, MarketingDispatchMode> _mktChannelModes = {};
  MarketingEntityKind _mktEntityKind = MarketingEntityKind.product;
  MarketingSourceOwner _mktSourceOwner = MarketingSourceOwner.user;
  WhatsAppBroadcastMode _waMode = WhatsAppBroadcastMode.disabled;
  String _selectedHotmartProductId = '';
  bool _mktFallbackToRpa = true;
  MarketingCampaignRecord? _lastCampaignRecord;

  // Crédito Opcional
  final _creditDocCtrl = TextEditingController();
  final _creditAmountCtrl = TextEditingController(text: '500.00');
  final _creditIncomeCtrl = TextEditingController(text: '4500.00');
  CreditRiskAssessment? _lastCreditResult;

  String? _statusBanner;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final driverProv = context.read<OmniDriverProvider>();
      final comp = context.read<CompilanceService>();
      final mkt = context.read<InteligenceMarketingService>();
      final seg = context.read<SegmentContextService>();
      _mktEntityKind = seg.profile.defaultMarketingKind;
      comp.loadPublicUpgradeCatalog(
        userId: driverProv.driver.id,
      );
      mkt.initialize();
    });
  }

  @override
  void dispose() {
    _livePromptCtrl.dispose();
    _tcpProbeCtrl.dispose();
    _printTitleCtrl.dispose();
    _printContentCtrl.dispose();
    _pdfTitleCtrl.dispose();
    _pdfCustomerCtrl.dispose();
    _pdfWatermarkCtrl.dispose();
    _mktTitleCtrl.dispose();
    _mktPriceCtrl.dispose();
    _mktHighlightsCtrl.dispose();
    _mktCopyCtrl.dispose();
    _mktBudgetCtrl.dispose();
    _mktUrlCtrl.dispose();
    _waRecipientsCtrl.dispose();
    _creditDocCtrl.dispose();
    _creditAmountCtrl.dispose();
    _creditIncomeCtrl.dispose();
    super.dispose();
  }

  void _notifyBanner(String msg, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _statusBanner = msg;
      _statusIsError = isError;
    });
  }

  @override
  Widget build(BuildContext context) {
    final initialIdx = widget.initialTabIndex.clamp(0, 5);
    return DefaultTabController(
      length: 6,
      initialIndex: initialIdx,
      child: Scaffold(
        backgroundColor: OmniTheme.bgDark,
        appBar: AppBar(
          backgroundColor: OmniTheme.slate950,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Central Modular Matriz PRO',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
              Consumer<SegmentContextService>(
                builder: (_, seg, __) => Text(
                  '${seg.profile.displayName} • ${seg.businessModelType.displayLabel}',
                  style: OmniTheme.monoStyle(
                    fontSize: 10.5,
                    color: OmniTheme.neonCyan,
                  ),
                ),
              ),
            ],
          ),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: OmniTheme.neonCyan,
            labelColor: OmniTheme.neonCyan,
            unselectedLabelColor: OmniTheme.slate400,
            labelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
            tabs: [
              Tab(icon: Icon(Icons.support_agent_rounded, size: 18), text: 'Ajuda & Live'),
              Tab(icon: Icon(Icons.workspace_premium_rounded, size: 18), text: 'Upgrade'),
              Tab(icon: Icon(Icons.print_rounded, size: 18), text: 'Hardwares'),
              Tab(icon: Icon(Icons.picture_as_pdf_rounded, size: 18), text: 'PDFs & OCR'),
              Tab(icon: Icon(Icons.campaign_rounded, size: 18), text: 'Marketing'),
              Tab(icon: Icon(Icons.tune_rounded, size: 18), text: 'Segmento & Crédito'),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_statusBanner != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                color: _statusIsError
                    ? OmniTheme.alpha(OmniTheme.rose500, 0.16)
                    : OmniTheme.alpha(OmniTheme.neonEmerald, 0.14),
                child: Row(
                  children: [
                    Icon(
                      _statusIsError ? Icons.error_outline : Icons.check_circle,
                      size: 16,
                      color: _statusIsError ? OmniTheme.rose500 : OmniTheme.neonEmerald,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _statusBanner!,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _statusIsError ? OmniTheme.rose500 : OmniTheme.neonEmerald,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close, size: 15, color: OmniTheme.slate400),
                      onPressed: () => setState(() => _statusBanner = null),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildHelpLiveTab(context),
                  _buildUpgradeTab(context),
                  _buildHardwaresTab(context),
                  _buildPdfOcrTab(context),
                  _buildMarketingTab(context),
                  _buildSegmentCreditTab(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // ABA 1: AJUDA & MODO LIVE (EXCLUSIVAMENTE DENTRO DA AJUDA)
  // ---------------------------------------------------------------------------
  Widget _buildHelpLiveTab(BuildContext context) {
    final help = context.watch<HelpService>();
    final steps = help.contextualHelpSteps();
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OmniPillBadge(
                text: 'ASSISTENTE AO VIVO (ESTRITAMENTE DENTRO DA AJUDA)',
                color: OmniTheme.neonCyan,
                icon: Icons.live_tv_rounded,
              ),
              const SizedBox(height: 8),
              Text(
                help.ownerPolicy.liveModeEnabledByOwner
                    ? 'Provedor do Dono: ${help.ownerPolicy.activeProvider.toUpperCase()} • Limites/dia: ${help.ownerPolicy.freeDailySessionLimit} (Free) / ${help.ownerPolicy.paidDailySessionLimit} (Pro)'
                    : 'Modo Live remoto desativado pelo dono no momento (guia local contextual ativo).',
                style: const TextStyle(fontSize: 11.5, color: OmniTheme.slate300),
              ),
              const SizedBox(height: 10),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: OmniTheme.neonCyan,
                value: help.userLiveIndoorEnabled,
                onChanged: (v) => help.updateUserLivePreferences(
                  indoorEnabled: v ?? true,
                ),
                title: const Text(
                  'Ativar Leitura Indoor por Câmera (prateleira, estoque, equipamento, documento)',
                  style: TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: OmniTheme.neonCyan,
                value: help.userLiveOutdoorEnabled,
                onChanged: (v) => help.updateUserLivePreferences(
                  outdoorEnabled: v ?? true,
                ),
                title: const Text(
                  'Ativar Modo Outdoor Discreto (GPS + Câmera + Microfone em campo)',
                  style: TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
              const Divider(color: OmniTheme.slate800),
              const Text(
                'Canal de Saída Discreta (escolha o modo ideal para fone/campo):',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: OmniTheme.neonCyan),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: LiveHelpOutputMode.values.map((m) {
                  final selected = help.outputMode == m;
                  return ChoiceChip(
                    selected: selected,
                    selectedColor: OmniTheme.alpha(OmniTheme.neonCyan, 0.22),
                    backgroundColor: OmniTheme.slate900,
                    label: Text(
                      m.displayLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: selected ? OmniTheme.neonCyan : OmniTheme.slate300,
                      ),
                    ),
                    onSelected: (_) => help.updateUserLivePreferences(outputMode: m),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: OmniTheme.slate900,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: OmniTheme.slate800),
                ),
                child: const Text(
                  'Guardrails de Segurança: proteção LGPD ativa; nunca exibe senhas, segredos ou código-fonte do app e bloqueia automaticamente tentativas de fraude ou burla.',
                  style: TextStyle(fontSize: 11, color: OmniTheme.slate400),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: OmniTheme.amber400,
                      value: _outdoorMode,
                      onChanged: (v) => setState(() => _outdoorMode = v),
                      title: Text(
                        _outdoorMode ? 'Contexto: Campo (Outdoor GPS+Mic+Câm)' : 'Contexto: Interno (Indoor Câm)',
                        style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picker = ImagePicker();
                      final shot = await picker.pickImage(
                        source: ImageSource.camera,
                        imageQuality: 70,
                        maxWidth: 1024,
                      );
                      if (shot != null) {
                        final bytes = await File(shot.path).readAsBytes();
                        setState(() {
                          _capturedFrameBase64 = base64Encode(bytes);
                          _capturedFrameLabel = shot.name;
                        });
                        _notifyBanner('Frame capturado da câmera para leitura ao vivo.');
                      }
                    },
                    icon: const Icon(Icons.photo_camera_rounded, size: 16, color: OmniTheme.neonCyan),
                    label: Text(
                      _capturedFrameBase64.isEmpty ? 'Capturar Câmera' : 'Foto Pronta ($_capturedFrameLabel)',
                      style: const TextStyle(fontSize: 11.5, color: OmniTheme.neonCyan),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_capturedFrameBase64.isNotEmpty)
                    IconButton(
                      tooltip: 'Remover imagem',
                      onPressed: () => setState(() {
                        _capturedFrameBase64 = '';
                        _capturedFrameLabel = '';
                      }),
                      icon: const Icon(Icons.delete_outline, color: OmniTheme.rose500, size: 18),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _livePromptCtrl,
                maxLines: 3,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'Pergunte ou descreva o que deseja analisar na câmera / rota',
                  hintText: 'Ex: Qual o código desta etiqueta? Ou: Como conectar a impressora térmica?',
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: help.busy
                      ? null
                      : () async {
                          final q = _livePromptCtrl.text.trim();
                          if (q.isEmpty) {
                            _notifyBanner('Digite ou capture uma dúvida para enviar.', isError: true);
                            return;
                          }
                          final entry = await help.sendLiveHelpTurn(
                            prompt: q,
                            isOutdoorContext: _outdoorMode,
                            cameraFrameBase64: _capturedFrameBase64,
                          );
                          _livePromptCtrl.clear();
                          if (entry.blockedByGuardrail) {
                            _notifyBanner(entry.responseText, isError: true);
                          } else {
                            await OmniSoundService.playSuccess();
                          }
                        },
                  icon: Icon(help.busy ? Icons.hourglass_top : Icons.send_rounded, size: 16),
                  label: Text(help.busy ? 'Processando Ajuda Live...' : 'Enviar para Assistente Live'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (help.sessionHistory.isNotEmpty) ...[
          const Text(
            'Histórico Recente da Ajuda Live',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: OmniTheme.neonCyan),
          ),
          const SizedBox(height: 6),
          ...help.sessionHistory.take(8).map(
                (h) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: OmniTheme.neonCardDecoration(
                    borderColor: h.blockedByGuardrail
                        ? OmniTheme.rose500
                        : OmniTheme.slate800,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Você (${h.mode}): ${h.prompt}',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        h.responseText,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: h.blockedByGuardrail ? OmniTheme.rose500 : OmniTheme.slate300,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 8),
        ],
        const Text(
          'Guia Rápido Contextual do Segmento',
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: OmniTheme.neonCyan),
        ),
        const SizedBox(height: 6),
        ...steps.map(
          (s) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: OmniTheme.neonCardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 4),
                Text(s.description, style: const TextStyle(fontSize: 11.5, color: OmniTheme.slate300)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // ABA 2: UPGRADE & PLANOS (CUSTOMIZÁVEL OU GLOBAL VIA MERCADO PAGO)
  // ---------------------------------------------------------------------------
  Widget _buildUpgradeTab(BuildContext context) {
    final comp = context.watch<CompilanceService>();
    final ent = context.watch<EntitlementsAndBillingService>();
    final drv = context.watch<OmniDriverProvider>();
    final catalog = comp.catalog;
    final previewTotal = catalog.previewTotal(
      isLifetime: _upgradeLifetime,
      selectedCapabilityIds: _selectedCapIds,
    );

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(active: ent.state.isPaidActive),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OmniPillBadge(
                    text: (ent.state.planTier == SubscriptionPlanTier.ownerUnlimited ||
                            context.read<SegurancaAcessoService>().isOwnerVerified)
                        ? 'DONO WP-ADMIN (ILIMITADO)'
                        : 'PLANO ATIVO: ${ent.state.planTier.wireValue.toUpperCase()}',
                    color: ent.state.isPaidActive ? OmniTheme.neonEmerald : OmniTheme.amber400,
                    icon: Icons.verified_rounded,
                  ),
                  IconButton(
                    tooltip: 'Recarregar catálogo',
                    onPressed: () => comp.loadPublicUpgradeCatalog(
                      userId: drv.driver.id,
                    ),
                    icon: const Icon(Icons.refresh_rounded, color: OmniTheme.neonCyan),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      selected: !_upgradeLifetime,
                      selectedColor: OmniTheme.alpha(OmniTheme.neonCyan, 0.22),
                      backgroundColor: OmniTheme.slate900,
                      label: const Center(child: Text('Assinatura Mensal', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800))),
                      onSelected: (_) => setState(() => _upgradeLifetime = false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      selected: _upgradeLifetime,
                      selectedColor: OmniTheme.alpha(OmniTheme.neonEmerald, 0.22),
                      backgroundColor: OmniTheme.slate900,
                      label: const Center(child: Text('Licença Vitalícia', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800))),
                      onSelected: (_) => setState(() => _upgradeLifetime = true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                catalog.customizableMode
                    ? 'Modo Customizável: o plano base já inclui o núcleo do app. Marque apenas os recursos extras que deseja adicionar:'
                    : 'Modo Global Único: pacote completo com todos os recursos habilitados pelo dono.',
                style: const TextStyle(fontSize: 11.5, color: OmniTheme.slate300),
              ),
              if (catalog.customizableMode) ...[
                const SizedBox(height: 8),
                ...catalog.capabilities.map((cap) {
                  final price = _upgradeLifetime ? cap.lifetimePrice : cap.monthlyPrice;
                  return CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: OmniTheme.neonCyan,
                    value: _selectedCapIds.contains(cap.id),
                    onChanged: (v) {
                      setState(() {
                        if (v == true) {
                          _selectedCapIds.add(cap.id);
                        } else {
                          _selectedCapIds.remove(cap.id);
                        }
                      });
                    },
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            cap.title,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                        ),
                        Text(
                          '+ R\$ ${price.toStringAsFixed(2)}',
                          style: OmniTheme.monoStyle(fontSize: 12, color: OmniTheme.neonEmerald, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                    subtitle: Text(cap.description, style: const TextStyle(fontSize: 11, color: OmniTheme.slate400)),
                  );
                }),
              ],
              const Divider(color: OmniTheme.slate800),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Final Calculado:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                  Text(
                    'R\$ ${previewTotal.toStringAsFixed(2)}',
                    style: OmniTheme.monoStyle(fontSize: 18, fontWeight: FontWeight.w900, color: OmniTheme.neonCyan),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: RadioListTile<String>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: OmniTheme.neonCyan,
                      value: 'pix',
                      groupValue: _paymentMethod,
                      onChanged: (v) => setState(() => _paymentMethod = v ?? 'pix'),
                      title: const Text('PIX Instantâneo', style: TextStyle(fontSize: 12, color: Colors.white)),
                    ),
                  ),
                  Expanded(
                    child: RadioListTile<String>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      activeColor: OmniTheme.neonCyan,
                      value: 'checkout_pro',
                      groupValue: _paymentMethod,
                      onChanged: (v) => setState(() => _paymentMethod = v ?? 'checkout_pro'),
                      title: const Text('Cartão / Mercado Pago', style: TextStyle(fontSize: 12, color: Colors.white)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: comp.loadingCatalog
                      ? null
                      : () async {
                          final ord = await comp.startInteractiveUpgradeCheckout(
                            userId: drv.driver.id,
                            userEmail: drv.driver.email ?? 'usuario@matriz.app',
                            isLifetime: _upgradeLifetime,
                            selectedCapabilityIds: _selectedCapIds,
                            paymentMethod: _paymentMethod,
                          );
                          if (ord != null) {
                            setState(() => _activeOrder = ord);
                            _notifyBanner('Pedido ${ord.orderId} criado (R\$ ${ord.serverTotalAmount.toStringAsFixed(2)}).');
                          } else {
                            _notifyBanner('Não foi possível gerar o checkout agora.', isError: true);
                          }
                        },
                  icon: const Icon(Icons.bolt_rounded, size: 17),
                  label: const Text('Gerar Checkout Seguro (Server-Side)'),
                ),
              ),
            ],
          ),
        ),
        if (_activeOrder != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: OmniTheme.neonCardDecoration(borderColor: OmniTheme.neonEmerald),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pedido ${_activeOrder!.orderId} • Status: ${_activeOrder!.status.toUpperCase()}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: OmniTheme.neonEmerald),
                ),
                const SizedBox(height: 6),
                Text(
                  'Valor Validado no Servidor: R\$ ${_activeOrder!.serverTotalAmount.toStringAsFixed(2)} (${_activeOrder!.billingCycle})',
                  style: const TextStyle(fontSize: 12, color: Colors.white),
                ),
                if (_activeOrder!.pixCopyPaste.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SelectableText(
                    _activeOrder!.pixCopyPaste,
                    style: OmniTheme.monoStyle(fontSize: 10.5, color: OmniTheme.neonCyan),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _activeOrder!.pixCopyPaste));
                      _notifyBanner('Código PIX Copia e Cola copiado!');
                    },
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: const Text('Copiar PIX'),
                  ),
                ],
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final ok = await comp.checkAndConfirmOrderPayment(
                        orderId: _activeOrder!.orderId,
                        userId: drv.driver.id,
                      );
                      _notifyBanner(
                        ok ? 'Upgrade confirmado e recursos liberados na hora!' : 'Pagamento ainda pendente de confirmação.',
                        isError: !ok,
                      );
                    },
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
                    label: const Text('Verificar & Ativar Recursos'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // ABA 3: HARDWARES, DIAGNÓSTICO POR VOZ, BALANÇA & IMPRESSÃO
  // ---------------------------------------------------------------------------
  Widget _buildHardwaresTab(BuildContext context) {
    final hw = context.watch<InteligenceHardwaresService>();
    final catalog = hw.allCatalogDevices;
    final activeHw = _selectedHardware ?? (catalog.isNotEmpty ? catalog.first : null);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OmniPillBadge(
                text: 'INTELIGÊNCIA DE HARDWARES & ORIENTAÇÃO POR VOZ',
                color: OmniTheme.neonCyan,
                icon: Icons.usb_rounded,
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: OmniTheme.neonCyan,
                value: hw.voiceStepGuideEnabled,
                onChanged: (v) => hw.setGuidancePreferences(voiceEnabled: v ?? true),
                title: const Text('Orientação passo a passo por Voz (TTS)', style: TextStyle(fontSize: 12, color: Colors.white)),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: OmniTheme.neonCyan,
                value: hw.visualStepGuideEnabled,
                onChanged: (v) => hw.setGuidancePreferences(visualEnabled: v ?? true),
                title: const Text('Checklist Visual interativo', style: TextStyle(fontSize: 12, color: Colors.white)),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _tcpProbeCtrl,
                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                      decoration: const InputDecoration(labelText: 'IP Rede/LAN p/ Probe (9100)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: hw.scanning
                        ? null
                        : () async {
                            final ip = _tcpProbeCtrl.text.trim();
                            final list = await hw.autoDetectPeripherals(
                              probeHosts: ip.isNotEmpty ? [ip] : const [],
                            );
                            _notifyBanner('${list.length} periférico(s) detectado(s) na varredura USB/BT/TCP.');
                          },
                    icon: const Icon(Icons.radar_rounded, size: 16),
                    label: Text(hw.scanning ? 'Buscando...' : 'Escanear'),
                  ),
                ],
              ),
              if (hw.detectedPeripherals.isNotEmpty) ...[
                const SizedBox(height: 8),
                ...hw.detectedPeripherals.map(
                  (d) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '• ${d.name} [${d.transport.toUpperCase()}] — ${d.addressOrPath}',
                      style: OmniTheme.monoStyle(fontSize: 11, color: OmniTheme.neonEmerald),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Equipamentos Plugáveis + Cadastrados',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                  TextButton.icon(
                    onPressed: () => _showCustomHardwareDialog(context, hw),
                    icon: const Icon(Icons.add_circle_outline, size: 16, color: OmniTheme.neonCyan),
                    label: const Text('Novo Hardware', style: TextStyle(fontSize: 11.5, color: OmniTheme.neonCyan)),
                  ),
                ],
              ),
              DropdownButtonFormField<String>(
                value: activeHw?.id,
                dropdownColor: OmniTheme.slate900,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                items: catalog
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.id,
                        child: Text('${c.brand} ${c.model} (${c.category.displayLabel})'),
                      ),
                    )
                    .toList(),
                onChanged: (id) {
                  setState(() {
                    _selectedHardware = catalog.firstWhere((e) => e.id == id);
                  });
                },
              ),
              if (activeHw != null) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () async {
                        final res = await hw.runBehavioralDiagnosis(activeHw);
                        setState(() => _lastHwDiagnostic = res);
                      },
                      icon: const Icon(Icons.troubleshoot_rounded, size: 16),
                      label: const Text('Diagnosticar & Guiar'),
                    ),
                    OutlinedButton.icon(
                      onPressed: activeHw.driverUrl.isEmpty
                          ? null
                          : () => hw.openDriverInstaller(activeHw),
                      icon: const Icon(Icons.download_rounded, size: 16),
                      label: const Text('Driver Oficial'),
                    ),
                    if (activeHw.category == HardwareDeviceCategory.scaleDigital)
                      OutlinedButton.icon(
                        onPressed: () {
                          hw.tareScale();
                          _notifyBanner('Tara da balança aplicada.');
                        },
                        icon: const Icon(Icons.scale_rounded, size: 16),
                        label: Text('Tarar (${hw.lastScaleWeightKg.toStringAsFixed(3)} kg)'),
                      ),
                  ],
                ),
              ],
              if (_lastHwDiagnostic != null) ...[
                const SizedBox(height: 10),
                ..._lastHwDiagnostic!.stepByStepGuide.map(
                  (st) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(st, style: const TextStyle(fontSize: 11.5, color: OmniTheme.slate300)),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enviar para Impressão (ESC/POS TCP / PDF / Fila PHP)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: OmniTheme.neonCyan),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _printTitleCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                decoration: const InputDecoration(labelText: 'Título do Job de Impressão'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _printContentCtrl,
                maxLines: 3,
                style: OmniTheme.monoStyle(fontSize: 11.5, color: Colors.white),
                decoration: const InputDecoration(labelText: 'Conteúdo ESC/POS / Texto'),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final job = await hw.sendToPrint(
                      title: _printTitleCtrl.text.trim(),
                      contentTextOrEscPos: _printContentCtrl.text,
                      targetDevice: activeHw,
                      tenantOrUserId: context.read<OmniDriverProvider>().driver.id,
                      htmlPrintFallback: true,
                    );
                    _notifyBanner('Impressão enviada (${job.jobId}) • Status: ${job.status}');
                  },
                  icon: const Icon(Icons.print_rounded, size: 17),
                  label: const Text('Enviar para impressão'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showCustomHardwareDialog(
    BuildContext context,
    InteligenceHardwaresService hw,
  ) async {
    final brandCtrl = TextEditingController();
    final modelCtrl = TextEditingController();
    final hostCtrl = TextEditingController();
    final portCtrl = TextEditingController(text: '9100');
    final driverCtrl = TextEditingController();
    var category = HardwareDeviceCategory.printerThermalEscPos;
    var conn = 'tcp';
    var proto = 'esc_pos';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: OmniTheme.slate900,
          title: const Text('Cadastrar Novo Hardware', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: brandCtrl, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'Marca (Ex: Elgin, Zebra, Toledo)')),
                TextField(controller: modelCtrl, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'Modelo')),
                DropdownButtonFormField<HardwareDeviceCategory>(
                  value: category,
                  dropdownColor: OmniTheme.slate950,
                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                  items: HardwareDeviceCategory.values
                      .map((c) => DropdownMenuItem(value: c, child: Text(c.displayLabel)))
                      .toList(),
                  onChanged: (v) => setLocal(() => category = v ?? category),
                ),
                TextField(controller: hostCtrl, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'IP / MAC / Endereço')),
                TextField(controller: portCtrl, keyboardType: TextInputType.number, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'Porta (ex: 9100)')),
                TextField(controller: driverCtrl, style: const TextStyle(color: Colors.white), decoration: const InputDecoration(labelText: 'URL Driver Oficial (https://)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: () async {
                if (brandCtrl.text.trim().isEmpty || modelCtrl.text.trim().isEmpty) return;
                final prof = await hw.registerCustomHardwareProfile(
                  brand: brandCtrl.text.trim(),
                  model: modelCtrl.text.trim(),
                  category: category,
                  connectionType: conn,
                  protocol: proto,
                  hostOrAddress: hostCtrl.text.trim(),
                  port: int.tryParse(portCtrl.text.trim()) ?? 9100,
                  driverUrl: driverCtrl.text.trim(),
                );
                if (mounted) {
                  setState(() => _selectedHardware = prof);
                  _notifyBanner('Hardware ${prof.brand} ${prof.model} cadastrado!');
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Salvar Hardware'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // ABA 4: PDFS & OCR DOCUMENTAL
  // ---------------------------------------------------------------------------
  Widget _buildPdfOcrTab(BuildContext context) {
    final pdf = context.watch<PdfService>();
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OmniPillBadge(
                text: 'MOTOR DE PDFs, UPLOAD %PDF- & OCR ESTRUTURADO',
                color: OmniTheme.neonCyan,
                icon: Icons.picture_as_pdf_rounded,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: pdf.busy
                        ? null
                        : () async {
                            final doc = await pdf.pickValidateAndUploadPdf();
                            if (doc != null) {
                              _notifyBanner('PDF "${doc.title}" validado (%PDF-) e enviado!');
                            } else {
                              _notifyBanner('Nenhum PDF válido selecionado.', isError: true);
                            }
                          },
                    icon: const Icon(Icons.upload_file_rounded, size: 16),
                    label: const Text('Upload PDF (%PDF-)'),
                  ),
                  OutlinedButton.icon(
                    onPressed: pdf.busy
                        ? null
                        : () async {
                            final res = await pdf.runOcrExtractionOnImage();
                            if (res != null) {
                              setState(() => _lastOcr = res);
                              _notifyBanner('OCR concluído: ${res.cpfs.length} CPF, ${res.cnpjs.length} CNPJ, ${res.monetaryValues.length} valores.');
                            }
                          },
                    icon: const Icon(Icons.document_scanner_rounded, size: 16),
                    label: const Text('Extrair OCR'),
                  ),
                  if (pdf.documents.length >= 2)
                    OutlinedButton.icon(
                      onPressed: pdf.busy
                          ? null
                          : () async {
                              final merged = await pdf.mergeDocuments(
                                mergedTitle: 'Pacote Unificado Matriz',
                                sources: pdf.documents.take(3).toList(),
                              );
                              if (merged != null) {
                                _notifyBanner('PDFs unificados em "${merged.title}"!');
                              }
                            },
                      icon: const Icon(Icons.merge_type_rounded, size: 16),
                      label: const Text('Unir PDFs'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _pdfTitleCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                decoration: const InputDecoration(labelText: 'Título do PDF Institucional'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pdfCustomerCtrl,
                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                      decoration: const InputDecoration(labelText: 'Destinatário / Cliente'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _pdfWatermarkCtrl,
                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                      decoration: const InputDecoration(labelText: 'Marca d’água'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: pdf.busy
                      ? null
                      : () async {
                          final created = await pdf.generateInstitutionalPdf(
                            title: _pdfTitleCtrl.text.trim(),
                            customerName: _pdfCustomerCtrl.text.trim(),
                            watermarkText: _pdfWatermarkCtrl.text.trim(),
                            lineItems: const [
                              FiscalLineItem(
                                code: 'MAT-01',
                                description: 'Item / Serviço Matriz Padronizado',
                                quantity: 1,
                                unitPrice: 120.0,
                              ),
                            ],
                          );
                          if (created != null) {
                            _notifyBanner('PDF "${created.title}" gerado localmente!');
                          }
                        },
                  icon: const Icon(Icons.note_add_rounded, size: 16),
                  label: const Text('Gerar PDF Institucional'),
                ),
              ),
            ],
          ),
        ),
        if (_lastOcr != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: OmniTheme.neonCardDecoration(borderColor: OmniTheme.neonEmerald),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Campos Extraídos via OCR', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: OmniTheme.neonEmerald)),
                const SizedBox(height: 6),
                Text('CPFs: ${_lastOcr!.cpfs.join(", ")}', style: const TextStyle(fontSize: 11.5, color: Colors.white)),
                Text('CNPJs: ${_lastOcr!.cnpjs.join(", ")}', style: const TextStyle(fontSize: 11.5, color: Colors.white)),
                Text('Valores: ${_lastOcr!.monetaryValues.join(", ")}', style: const TextStyle(fontSize: 11.5, color: Colors.white)),
                Text('Chaves NF-e: ${_lastOcr!.nfeAccessKeys.join(", ")}', style: const TextStyle(fontSize: 11.5, color: Colors.white)),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        ...pdf.documents.map(
          (doc) => Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: OmniTheme.neonCardDecoration(),
            child: Row(
              children: [
                const Icon(Icons.picture_as_pdf_rounded, color: OmniTheme.neonCyan),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(doc.title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white)),
                      Text('${(doc.sizeBytes / 1024).toStringAsFixed(1)} KB • ${doc.pageCount} pág.', style: const TextStyle(fontSize: 11, color: OmniTheme.slate400)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Enviar para impressão',
                  onPressed: () async {
                    final job = await pdf.sendPdfToPrint(doc, targetDevice: _selectedHardware);
                    _notifyBanner('PDF enviado para fila de impressão (${job.status}).');
                  },
                  icon: const Icon(Icons.print_rounded, color: OmniTheme.neonEmerald),
                ),
                IconButton(
                  tooltip: 'Compartilhar com...',
                  onPressed: () => pdf.sharePdfWithOs(doc),
                  icon: const Icon(Icons.share_rounded, color: OmniTheme.neonCyan),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // ABA 5: MARKETING HÍBRIDO, COPY IA & TAXAS EDITÁVEIS (+/-)
  // ---------------------------------------------------------------------------
  Future<void> _openUserChannelConnectDialog(
    BuildContext context,
    InteligenceMarketingService mkt,
    MarketingChannelOption ch,
  ) async {
    final isConnected = mkt.isChannelConnectedForUser(ch.id);
    final labelCtrl = TextEditingController(
      text: (mkt.userConnections[ch.id]?['account_label'] ?? '').toString(),
    );
    final tokenCtrl = TextEditingController();
    final extraCtrl = TextEditingController();
    String extraKey = 'account_id';
    String extraLabel = 'Account / Page ID (opcional)';
    if (ch.id == 'linkedin') {
      extraKey = 'organization_urn';
      extraLabel = 'Organization URN (ex: urn:li:organization:123)';
    } else if (ch.id == 'instagram_graph') {
      extraKey = 'ig_user_id';
      extraLabel = 'IG User ID (Graph API)';
    } else if (ch.id == 'facebook_marketplace') {
      extraKey = 'page_id';
      extraLabel = 'Facebook Page ID';
    } else if (ch.id == 'whatsapp_broadcast') {
      extraKey = 'phone_number_id';
      extraLabel = 'Phone Number ID (WhatsApp Cloud)';
    }
    String? generatedOAuthUrl;
    bool busyDialog = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: OmniTheme.slate950,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: OmniTheme.alpha(OmniTheme.neonCyan, 0.5)),
          ),
          title: Text(
            isConnected
                ? 'Conta Conectada: ${ch.label}'
                : 'Conectar Minha Conta: ${ch.label}',
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isConnected
                      ? 'Sua sessão isolada de usuário está ativa para este canal. Você pode atualizar ou desconectar.'
                      : 'Conecte sua própria conta OAuth ou Token pessoal deste canal (suas credenciais ficam isoladas das chaves do dono do app).',
                  style:
                      const TextStyle(fontSize: 11.5, color: OmniTheme.slate300),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: busyDialog
                      ? null
                      : () async {
                          setDlgState(() => busyDialog = true);
                          final url = await mkt.requestUserOAuthUrl(ch.id);
                          setDlgState(() {
                            busyDialog = false;
                            generatedOAuthUrl = url;
                          });
                          if (url != null) {
                            await Clipboard.setData(ClipboardData(text: url));
                          }
                        },
                  icon: const Icon(Icons.link_rounded,
                      size: 16, color: OmniTheme.neonCyan),
                  label: const Text('Gerar Link OAuth Oficial',
                      style: TextStyle(fontSize: 11.5)),
                ),
                if (generatedOAuthUrl != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: OmniTheme.slate900,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: OmniTheme.neonEmerald),
                    ),
                    child: SelectableText(
                      generatedOAuthUrl!,
                      style: OmniTheme.monoStyle(
                          fontSize: 10, color: OmniTheme.neonEmerald),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: labelCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: const InputDecoration(
                      labelText: 'Nome / @Arroba da Conta'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: tokenCtrl,
                  style: OmniTheme.monoStyle(fontSize: 11.5, color: Colors.white),
                  decoration: const InputDecoration(
                      labelText: 'User Access Token / API Key (opcional p/ RPA)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: extraCtrl,
                  style: OmniTheme.monoStyle(fontSize: 11.5, color: Colors.white),
                  decoration: InputDecoration(labelText: extraLabel),
                ),
              ],
            ),
          ),
          actions: [
            if (isConnected)
              TextButton(
                onPressed: busyDialog
                    ? null
                    : () async {
                        setDlgState(() => busyDialog = true);
                        await mkt.disconnectUserChannel(ch.id);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        _notifyBanner('${ch.label} desconectado.');
                      },
                child: const Text('Desconectar',
                    style: TextStyle(color: OmniTheme.rose500)),
              ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Fechar',
                  style: TextStyle(color: OmniTheme.slate400)),
            ),
            ElevatedButton(
              onPressed: busyDialog
                  ? null
                  : () async {
                      setDlgState(() => busyDialog = true);
                      final creds = <String, dynamic>{};
                      if (tokenCtrl.text.trim().isNotEmpty) {
                        creds['access_token'] = tokenCtrl.text.trim();
                      }
                      if (extraCtrl.text.trim().isNotEmpty) {
                        creds[extraKey] = extraCtrl.text.trim();
                      }
                      final ok = await mkt.connectUserChannel(
                        channelId: ch.id,
                        credentials: creds,
                        accountLabel: labelCtrl.text.trim().isEmpty
                            ? ch.label
                            : labelCtrl.text.trim(),
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                      _notifyBanner(
                        ok
                            ? 'Conta vinculada em ${ch.label}!'
                            : 'Não foi possível vincular ${ch.label}.',
                        isError: !ok,
                      );
                    },
              child: const Text('Salvar Vínculo'),
            ),
          ],
        ),
      ),
    );
    labelCtrl.dispose();
    tokenCtrl.dispose();
    extraCtrl.dispose();
  }

  Widget _buildMarketingTab(BuildContext context) {
    final mkt = context.watch<InteligenceMarketingService>();
    final sec = context.watch<SegurancaAcessoService>();
    final availableChannels = mkt.channelsForEntityKind(_mktEntityKind);
    final totalFees = mkt.calculateTotalFees(
      _mktSelectedChannels,
      modeOverrides: _mktChannelModes,
    );
    final showWaInput = _waMode != WhatsAppBroadcastMode.disabled ||
        _mktSelectedChannels.contains('whatsapp_broadcast');

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OmniPillBadge(
                text: 'PUBLICADOR HÍBRIDO MULTICANAL + PYTHON RPA ANTI-BAN',
                color: OmniTheme.neonCyan,
                icon: Icons.campaign_rounded,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<MarketingEntityKind>(
                value: _mktEntityKind,
                dropdownColor: OmniTheme.slate900,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                decoration:
                    const InputDecoration(labelText: 'Natureza do Item / Anúncio'),
                items: MarketingEntityKind.values
                    .map((k) =>
                        DropdownMenuItem(value: k, child: Text(k.displayLabel)))
                    .toList(),
                onChanged: (v) =>
                    setState(() => _mktEntityKind = v ?? _mktEntityKind),
              ),
              if (sec.isOwnerVerified) ...[
                const SizedBox(height: 6),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  activeColor: OmniTheme.amber400,
                  value: _mktSourceOwner == MarketingSourceOwner.appOwner,
                  onChanged: (v) => setState(
                    () => _mktSourceOwner = v
                        ? MarketingSourceOwner.appOwner
                        : MarketingSourceOwner.user,
                  ),
                  title: const Text(
                    'Campanha Institucional do Dono do App (Sessão isolada)',
                    style: TextStyle(
                        fontSize: 12,
                        color: OmniTheme.amber400,
                        fontWeight: FontWeight.w800),
                  ),
                ),
              ],
              if (_mktEntityKind == MarketingEntityKind.course) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: OmniTheme.neonCardDecoration(
                    borderColor: OmniTheme.amber400,
                    radius: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Catálogo Hotmart (API v1)',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: OmniTheme.amber400),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final items = await mkt.syncHotmartProducts(
                                asOwner: _mktSourceOwner ==
                                    MarketingSourceOwner.appOwner,
                              );
                              _notifyBanner(
                                items.isNotEmpty
                                    ? '${items.length} produto(s) importado(s) da Hotmart!'
                                    : 'Nenhum produto retornado (verifique token Hotmart).',
                                isError: items.isEmpty,
                              );
                            },
                            icon: const Icon(Icons.sync_rounded,
                                size: 15, color: OmniTheme.amber400),
                            label: const Text('Importar Hotmart',
                                style: TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                      if (mkt.hotmartProducts.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: _selectedHotmartProductId.isNotEmpty &&
                                  mkt.hotmartProducts.any((p) =>
                                      (p['id'] ?? '').toString() ==
                                      _selectedHotmartProductId)
                              ? _selectedHotmartProductId
                              : null,
                          isExpanded: true,
                          dropdownColor: OmniTheme.slate900,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 11.5),
                          decoration: const InputDecoration(
                              labelText: 'Selecionar Produto Hotmart'),
                          items: mkt.hotmartProducts.map((p) {
                            final pid = (p['id'] ?? '').toString();
                            final pname = (p['name'] ?? pid).toString();
                            return DropdownMenuItem<String>(
                              value: pid,
                              child: Text('$pname (#$pid)',
                                  overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val == null) return;
                            final prod = mkt.hotmartProducts.firstWhere(
                              (p) => (p['id'] ?? '').toString() == val,
                              orElse: () => <String, dynamic>{},
                            );
                            setState(() {
                              _selectedHotmartProductId = val;
                              if ((prod['name'] ?? '').toString().isNotEmpty) {
                                _mktTitleCtrl.text = prod['name'].toString();
                              }
                            });
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              TextField(
                controller: _mktTitleCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                decoration: const InputDecoration(
                    labelText: 'Título do Anúncio / Produto / Curso / Serviço'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _mktPriceCtrl,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 12.5),
                      decoration:
                          const InputDecoration(labelText: 'Preço / Condição'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _mktHighlightsCtrl,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 12.5),
                      decoration:
                          const InputDecoration(labelText: 'Destaques-chave'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final copy = await mkt.generateSmartAdCopy(
                      title: _mktTitleCtrl.text.trim(),
                      priceLabel: _mktPriceCtrl.text.trim(),
                      keyHighlights: _mktHighlightsCtrl.text.trim(),
                      entityKind: _mktEntityKind,
                    );
                    setState(() => _mktCopyCtrl.text = copy);
                    _notifyBanner(
                        'Copy gerada pela IA (${mkt.activeCopyAiProvider})!');
                  },
                  icon: const Icon(Icons.auto_awesome_rounded,
                      size: 16, color: OmniTheme.neonCyan),
                  label: Text(
                      'Gerar Copy Persuasiva com IA (${mkt.activeCopyAiProvider})'),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _mktCopyCtrl,
                maxLines: 4,
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration:
                    const InputDecoration(labelText: 'Texto Final do Anúncio'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _mktUrlCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration: const InputDecoration(
                    labelText: 'Link de Destino / Checkout (opcional)'),
              ),
              const Divider(color: OmniTheme.slate800),
              Text(
                'Canais Habilitados (${availableChannels.length}) — Escolha API Oficial ou RPA Anti-Ban:',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: OmniTheme.neonCyan),
              ),
              const SizedBox(height: 4),
              ...availableChannels.map((ch) {
                final checked = _mktSelectedChannels.contains(ch.id);
                final mode = _mktChannelModes[ch.id] ?? ch.defaultMode;
                final modeFee = ch.feeForMode(mode);
                final connected = mkt.isChannelConnectedForUser(ch.id);

                return Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: OmniTheme.neonCardDecoration(
                    active: checked,
                    radius: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: OmniTheme.neonCyan,
                        value: checked,
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              _mktSelectedChannels.add(ch.id);
                            } else {
                              _mktSelectedChannels.remove(ch.id);
                            }
                          });
                        },
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(ch.label,
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.white)),
                            ),
                            Text(
                              modeFee > 0
                                  ? '+ R\$ ${modeFee.toStringAsFixed(2)}'
                                  : 'Grátis',
                              style: OmniTheme.monoStyle(
                                fontSize: 11,
                                color: modeFee > 0
                                    ? OmniTheme.amber400
                                    : OmniTheme.neonEmerald,
                              ),
                            ),
                          ],
                        ),
                        subtitle: Text(ch.groupLabel,
                            style: const TextStyle(
                                fontSize: 10.5, color: OmniTheme.slate400)),
                      ),
                      if (ch.id != 'app_direct_marketplace')
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (ch.supportsOfficialApi && ch.supportsRpa) ...[
                                ChoiceChip(
                                  selected: mode ==
                                      MarketingDispatchMode.officialApi,
                                  selectedColor: OmniTheme.alpha(
                                      OmniTheme.neonCyan, 0.25),
                                  backgroundColor: OmniTheme.slate900,
                                  label: Text(
                                    'API (R\$ ${ch.configurableFee.toStringAsFixed(2)})',
                                    style: const TextStyle(
                                        fontSize: 10.5, color: Colors.white),
                                  ),
                                  onSelected: (_) => setState(() =>
                                      _mktChannelModes[ch.id] =
                                          MarketingDispatchMode.officialApi),
                                ),
                                ChoiceChip(
                                  selected: mode ==
                                      MarketingDispatchMode.pythonBrowserRpa,
                                  selectedColor: OmniTheme.alpha(
                                      OmniTheme.amber400, 0.25),
                                  backgroundColor: OmniTheme.slate900,
                                  label: Text(
                                    'RPA (R\$ ${ch.rpaFee.toStringAsFixed(2)})',
                                    style: const TextStyle(
                                        fontSize: 10.5, color: Colors.white),
                                  ),
                                  onSelected: (_) => setState(() =>
                                      _mktChannelModes[ch.id] =
                                          MarketingDispatchMode
                                              .pythonBrowserRpa),
                                ),
                              ],
                              ActionChip(
                                backgroundColor: connected
                                    ? OmniTheme.alpha(
                                        OmniTheme.neonEmerald, 0.2)
                                    : OmniTheme.slate900,
                                avatar: Icon(
                                  connected
                                      ? Icons.check_circle_rounded
                                      : Icons.vpn_key_rounded,
                                  size: 14,
                                  color: connected
                                      ? OmniTheme.neonEmerald
                                      : OmniTheme.neonCyan,
                                ),
                                label: Text(
                                  connected ? 'Conta Conectada' : 'Conectar',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: connected
                                        ? OmniTheme.neonEmerald
                                        : OmniTheme.neonCyan,
                                  ),
                                ),
                                onPressed: () =>
                                    _openUserChannelConnectDialog(
                                        context, mkt, ch),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<WhatsAppBroadcastMode>(
                      value: _waMode,
                      dropdownColor: OmniTheme.slate900,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 11.5),
                      decoration: const InputDecoration(labelText: 'WhatsApp'),
                      items: const [
                        DropdownMenuItem(
                            value: WhatsAppBroadcastMode.disabled,
                            child: Text('Desativado')),
                        DropdownMenuItem(
                            value: WhatsAppBroadcastMode.manualContacts,
                            child: Text('Contatos manuais')),
                        DropdownMenuItem(
                            value: WhatsAppBroadcastMode.allContacts,
                            child: Text('Todos contatos')),
                        DropdownMenuItem(
                            value: WhatsAppBroadcastMode.automatedFunnel,
                            child: Text('Funil automático')),
                      ],
                      onChanged: (v) => setState(
                          () => _waMode = v ?? WhatsAppBroadcastMode.disabled),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _mktBudgetCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                      decoration: const InputDecoration(
                          labelText: 'Verba Tráfego Pago (R\$)'),
                    ),
                  ),
                ],
              ),
              if (showWaInput) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _waRecipientsCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: const InputDecoration(
                    labelText: 'Destinatários WhatsApp Opt-in (DDD+Número, vírgula)',
                    hintText: '5511999990001, 5511999990002',
                  ),
                ),
              ],
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: OmniTheme.neonCyan,
                value: _mktFallbackToRpa,
                onChanged: (v) => setState(() => _mktFallbackToRpa = v),
                title: const Text(
                  'Fallback automático para Python RPA se API Oficial falhar',
                  style: TextStyle(fontSize: 11.5, color: OmniTheme.slate300),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Taxas Canais:',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                  Text(
                    'R\$ ${totalFees.toStringAsFixed(2)}',
                    style: OmniTheme.monoStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: OmniTheme.neonCyan),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: mkt.busy
                          ? null
                          : () async {
                              final waList = _waRecipientsCtrl.text
                                  .split(',')
                                  .map((e) => e.trim())
                                  .where((e) => e.isNotEmpty)
                                  .toList();
                              final rec = await mkt.publishHybridCampaign(
                                title: _mktTitleCtrl.text.trim().isEmpty
                                    ? 'Anúncio Matriz'
                                    : _mktTitleCtrl.text.trim(),
                                copyText: _mktCopyCtrl.text.trim(),
                                entityKind: _mktEntityKind,
                                selectedChannelIds: _mktSelectedChannels,
                                sourceOwner: _mktSourceOwner,
                                whatsappMode: _waMode,
                                whatsappRecipients: waList,
                                channelDispatchModes: _mktChannelModes,
                                paidMediaBudgetBrl: double.tryParse(
                                        _mktBudgetCtrl.text
                                            .replaceAll(',', '.')) ??
                                    0.0,
                                priceLabel: _mktPriceCtrl.text.trim(),
                                targetUrl: _mktUrlCtrl.text.trim(),
                                hotmartProductId: _selectedHotmartProductId,
                                fallbackToRpa: _mktFallbackToRpa,
                              );
                              if (rec != null) {
                                setState(() => _lastCampaignRecord = rec);
                                _notifyBanner(
                                    'Campanha ${rec.jobId} processada em ${rec.selectedChannels.length} canal(is)!');
                              } else {
                                _notifyBanner(
                                    'Verifique sua cota ou selecione ao menos 1 canal.',
                                    isError: true);
                              }
                            },
                      icon: const Icon(Icons.rocket_launch_rounded, size: 16),
                      label: Text(
                          mkt.busy ? 'Publicando...' : 'Publicar nos Canais'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => mkt.shareWithOperatingSystem(
                      title: _mktTitleCtrl.text.trim().isEmpty
                          ? 'Anúncio Matriz'
                          : _mktTitleCtrl.text.trim(),
                      copyText: _mktCopyCtrl.text.trim(),
                    ),
                    icon: const Icon(Icons.share_rounded, size: 16),
                    label: const Text('Compartilhar'),
                  ),
                ],
              ),
              if (_lastCampaignRecord != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: OmniTheme.slate900,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: OmniTheme.neonCyan),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Retorno da Campanha ${_lastCampaignRecord!.jobId} (Total: R\$ ${_lastCampaignRecord!.totalPublicationFees.toStringAsFixed(2)})',
                        style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: OmniTheme.neonCyan),
                      ),
                      const SizedBox(height: 6),
                      ..._lastCampaignRecord!.perChannelStatus.entries.map((e) {
                        final detail =
                            _lastCampaignRecord!.perChannelDetails[e.key] ?? '';
                        final extUrl = _lastCampaignRecord!
                                .perChannelExternalUrls[e.key] ??
                            '';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '• ${e.key}: ${e.value}${detail.isNotEmpty ? ' — $detail' : ''}',
                                style: OmniTheme.monoStyle(
                                    fontSize: 10.5, color: Colors.white),
                              ),
                              if (extUrl.isNotEmpty)
                                SelectableText(
                                  extUrl,
                                  style: OmniTheme.monoStyle(
                                      fontSize: 10,
                                      color: OmniTheme.neonEmerald),
                                ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // ABA 6: SEGMENTO (MARKETPLACE VS SAAS) & ANÁLISE DE CRÉDITO OPCIONAL
  // ---------------------------------------------------------------------------
  Widget _buildSegmentCreditTab(BuildContext context) {
    final seg = context.watch<SegmentContextService>();
    final ai = context.watch<AiEngineService>();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OmniPillBadge(
                text: 'ARQUITETURA DE SEGMENTO (MARKETPLACE VS SAAS NICHO)',
                color: OmniTheme.neonCyan,
                icon: Icons.layers_rounded,
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: OmniTheme.neonCyan,
                value: seg.isMarketplaceLiberal,
                onChanged: (v) => seg.setBusinessModelType(
                  v ? BusinessModelType.marketplaceLiberal : BusinessModelType.saasNichoPlanos,
                ),
                title: Text(
                  seg.businessModelType.displayLabel,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                subtitle: Text(
                  seg.isMarketplaceLiberal
                      ? 'App multi-serviço liberal estilo marketplace aberto.'
                      : 'App focado em um nicho específico com planos e recursos plugáveis.',
                  style: const TextStyle(fontSize: 11, color: OmniTheme.slate400),
                ),
              ),
              const SizedBox(height: 8),
              const Text('Aplicar Preset Rápido de Segmento:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: OmniTheme.neonCyan)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: SegmentContextService.builtInPresets.values.map((preset) {
                  final active = seg.profile.segmentId == preset.segmentId;
                  return ChoiceChip(
                    selected: active,
                    selectedColor: OmniTheme.alpha(OmniTheme.neonEmerald, 0.22),
                    backgroundColor: OmniTheme.slate900,
                    label: Text(
                      preset.displayName,
                      style: TextStyle(fontSize: 11, color: active ? OmniTheme.neonEmerald : OmniTheme.slate300),
                    ),
                    onSelected: (_) async {
                      await seg.applyPreset(preset.segmentId);
                      _notifyBanner('Segmento alterado para ${preset.displayName}.');
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const OmniPillBadge(
                text: 'ANÁLISE DE CRÉDITO & RISCO (OPCIONAL POR USUÁRIO)',
                color: OmniTheme.amber400,
                icon: Icons.verified_user_rounded,
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: OmniTheme.amber400,
                value: ai.creditAnalysisUserEnabled,
                onChanged: (v) => ai.setCreditAnalysisUserToggle(v ?? false),
                title: const Text(
                  'Ativar Análise de Crédito/Risco nas vendas ou contratações',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
              DropdownButtonFormField<String>(
                value: ai.preferredCreditBureau,
                dropdownColor: OmniTheme.slate900,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                decoration: const InputDecoration(labelText: 'Bureau / Provedor de Consulta'),
                items: AiEngineService.supportedCreditBureaus
                    .map((b) => DropdownMenuItem(value: b.id, child: Text('${b.label} (${b.requiresPaidUpgrade ? "API Paga" : "Gratuito"})')))
                    .toList(),
                onChanged: (v) {
                  if (v != null) ai.setPreferredCreditBureau(v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _creditDocCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                decoration: const InputDecoration(labelText: 'CPF ou CNPJ para Consulta'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _creditAmountCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                      decoration: const InputDecoration(labelText: 'Valor Solicitado (R\$)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _creditIncomeCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                      decoration: const InputDecoration(labelText: 'Renda/Faturamento (R\$)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: ai.busy
                      ? null
                      : () async {
                          final res = await ai.evaluateCreditAndRisk(
                            documentNumber: _creditDocCtrl.text.trim(),
                            requestedAmount: double.tryParse(_creditAmountCtrl.text.replaceAll(',', '.')) ?? 0.0,
                            declaredMonthlyIncome: double.tryParse(_creditIncomeCtrl.text.replaceAll(',', '.')) ?? 0.0,
                          );
                          if (res == null) {
                            _notifyBanner('Ative a caixa de Análise de Crédito acima antes de consultar.', isError: true);
                          } else {
                            setState(() => _lastCreditResult = res);
                            _notifyBanner('Score calculado: ${res.score} (${res.riskBand})');
                          }
                        },
                  icon: const Icon(Icons.analytics_rounded, size: 17),
                  label: const Text('Consultar Score & Risco'),
                ),
              ),
              if (_lastCreditResult != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: OmniTheme.slate900,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: OmniTheme.neonCyan),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Score: ${_lastCreditResult!.score} • Faixa: ${_lastCreditResult!.riskBand.toUpperCase()}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: OmniTheme.neonCyan),
                      ),
                      Text(
                        'Recomendação: ${_lastCreditResult!.recommendation} • Limite Sugerido: R\$ ${_lastCreditResult!.suggestedCreditLimit.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 11.5, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
