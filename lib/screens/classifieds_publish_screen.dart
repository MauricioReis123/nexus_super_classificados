import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../core/modules/ai_orchestrator_module/ai_orchestrator_contract.dart';
import '../modals/classifieds_boost_listing_modal.dart';
import '../modals/classifieds_listing_detail_modal.dart';
import '../models/classifieds_models.dart';
import '../providers/matriz_plugavel_controller.dart';
import '../providers/nexus_classifieds_provider.dart';
import '../services/ai_engine_service.dart';
import '../services/classifieds_creative_adapters_service.dart';
import '../services/inteligence_marketing_service.dart';
import '../services/segment_context_service.dart';
import '../services/sound_service.dart';
import '../utils/classifieds_taxonomy.dart';

/// Aba 2 — Publicar Anúncio Multi-Categoria + IA + ViaCEP + Balança + Estúdio ABC + Boost PIX
class ClassifiedsPublishScreen extends StatefulWidget {
  const ClassifiedsPublishScreen({super.key});

  @override
  State<ClassifiedsPublishScreen> createState() =>
      _ClassifiedsPublishScreenState();
}

class _ClassifiedsPublishScreenState extends State<ClassifiedsPublishScreen> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _cepCtrl = TextEditingController();
  final _cityCtrl = TextEditingController(text: 'São Paulo');
  final _stateCtrl = TextEditingController(text: 'SP');
  final _neighborhoodCtrl = TextEditingController();
  final _weightCtrl = TextEditingController(text: '1.0');
  final _dimensionsCtrl = TextEditingController(text: '30x20x15');
  final _stockCtrl = TextEditingController(text: '1');
  final _tagsCtrl = TextEditingController();
  final _abcCtrl = TextEditingController();
  final _couponCtrl = TextEditingController();

  final Map<String, TextEditingController> _specTextControllers = {};
  final Map<String, dynamic> _dynamicSpecs = {};
  final List<String> _photoPaths = [];
  final ImagePicker _picker = ImagePicker();
  final AudioPlayer _previewPlayer = AudioPlayer();

  ClassifiedCategory _category = ClassifiedCategory.produtos;
  String _subcategory = '';
  ListingCondition _condition = ListingCondition.seminovo;
  BoostTier _selectedBoost = BoostTier.gratuito;
  bool _acceptsTrade = false;
  bool _negotiable = true;
  bool _deliveryAvailable = true;
  bool _pickupAvailable = true;
  double _deliveryRadiusKm = 30.0;
  double _lat = -23.5505;
  double _lng = -46.6333;

  bool _aiGenerating = false;
  bool _cepLookingUp = false;
  bool _playingAudio = false;
  bool _publishing = false;
  List<String> _validationErrors = const [];
  String? _statusNote;

  // Divulgação Híbrida Multicanal Opcional (Canais Externos & RPA)
  final Set<String> _extSelectedChannels = <String>{};
  final Map<String, MarketingDispatchMode> _extChannelModes = {};
  bool _extFallbackToRpa = true;

  @override
  void initState() {
    super.initState();
    _syncCategoryDefaults(_category);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _prefillFromLocation(silent: true);
      try {
        context.read<InteligenceMarketingService>().initialize();
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _cepCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _neighborhoodCtrl.dispose();
    _weightCtrl.dispose();
    _dimensionsCtrl.dispose();
    _stockCtrl.dispose();
    _tagsCtrl.dispose();
    _abcCtrl.dispose();
    _couponCtrl.dispose();
    for (final c in _specTextControllers.values) {
      c.dispose();
    }
    _previewPlayer.dispose();
    super.dispose();
  }

  MarketingEntityKind _mapCategoryToMarketingKind(
    ClassifiedCategory cat,
    String subcat,
  ) {
    final lowerSub = subcat.toLowerCase();
    if (lowerSub.contains('curso') ||
        lowerSub.contains('mentoria') ||
        lowerSub.contains('infoproduto') ||
        lowerSub.contains('aula')) {
      return MarketingEntityKind.course;
    }
    switch (cat) {
      case ClassifiedCategory.veiculos:
        return MarketingEntityKind.vehicle;
      case ClassifiedCategory.imoveis:
        return MarketingEntityKind.realEstate;
      case ClassifiedCategory.vagasOportunidades:
        return MarketingEntityKind.serviceB2B;
      case ClassifiedCategory.servicos:
        return MarketingEntityKind.professionalService;
      case ClassifiedCategory.produtos:
        return MarketingEntityKind.product;
    }
  }

  Future<void> _openQuickConnectDialog(
    BuildContext context,
    InteligenceMarketingService mkt,
    MarketingChannelOption ch,
  ) async {
    final isConnected = mkt.isChannelConnectedForUser(ch.id);
    final labelCtrl = TextEditingController(
      text: (mkt.userConnections[ch.id]?['account_label'] ?? '').toString(),
    );
    final tokenCtrl = TextEditingController();
    String? oauthUrl;
    bool busyDlg = false;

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
            isConnected ? 'Conta Conectada: ${ch.label}' : 'Conectar ${ch.label}',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Conexão isolada da sua conta de anunciante para publicação externa.',
                style: TextStyle(fontSize: 11.5, color: OmniTheme.slate300),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: busyDlg
                    ? null
                    : () async {
                        setDlgState(() => busyDlg = true);
                        final url = await mkt.requestUserOAuthUrl(ch.id);
                        setDlgState(() {
                          busyDlg = false;
                          oauthUrl = url;
                        });
                        if (url != null) {
                          await Clipboard.setData(ClipboardData(text: url));
                        }
                      },
                icon: const Icon(Icons.link_rounded, size: 15, color: OmniTheme.neonCyan),
                label: const Text('Gerar Link OAuth', style: TextStyle(fontSize: 11.5)),
              ),
              if (oauthUrl != null) ...[
                const SizedBox(height: 6),
                SelectableText(
                  oauthUrl!,
                  style: OmniTheme.monoStyle(fontSize: 10, color: OmniTheme.neonEmerald),
                ),
              ],
              const SizedBox(height: 8),
              TextField(
                controller: labelCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration: const InputDecoration(labelText: 'Nome / @Arroba da Conta'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: tokenCtrl,
                style: OmniTheme.monoStyle(fontSize: 11.5, color: Colors.white),
                decoration: const InputDecoration(labelText: 'User Access Token (opcional p/ RPA)'),
              ),
            ],
          ),
          actions: [
            if (isConnected)
              TextButton(
                onPressed: busyDlg
                    ? null
                    : () async {
                        await mkt.disconnectUserChannel(ch.id);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                child: const Text('Desconectar', style: TextStyle(color: OmniTheme.rose500)),
              ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Fechar', style: TextStyle(color: OmniTheme.slate400)),
            ),
            ElevatedButton(
              onPressed: busyDlg
                  ? null
                  : () async {
                      setDlgState(() => busyDlg = true);
                      final creds = <String, dynamic>{};
                      if (tokenCtrl.text.trim().isNotEmpty) {
                        creds['access_token'] = tokenCtrl.text.trim();
                      }
                      await mkt.connectUserChannel(
                        channelId: ch.id,
                        credentials: creds,
                        accountLabel: labelCtrl.text.trim().isEmpty
                            ? ch.label
                            : labelCtrl.text.trim(),
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    labelCtrl.dispose();
    tokenCtrl.dispose();
  }

  void _syncCategoryDefaults(ClassifiedCategory cat) {
    final schema = ClassifiedsTaxonomy.schemaFor(cat);
    _category = cat;
    _subcategory =
        schema.subcategories.isNotEmpty ? schema.subcategories.first : 'Geral';
    _dynamicSpecs.clear();
    for (final c in _specTextControllers.values) {
      c.dispose();
    }
    _specTextControllers.clear();

    for (final field in schema.specFields) {
      if (field.fieldType == 'select' && field.options.isNotEmpty) {
        _dynamicSpecs[field.key] = field.options.first;
      } else if (field.fieldType == 'bool') {
        _dynamicSpecs[field.key] = false;
      } else {
        _specTextControllers[field.key] = TextEditingController();
      }
    }
  }

  void _prefillFromLocation({bool silent = false}) {
    final nx = context.read<NexusClassifiedsProvider>();
    final coord = nx.locationService.currentLocation;
    final addr = nx.locationService.lastReverseGeocodedAddress;
    setState(() {
      if (coord.latitude != 0 || coord.longitude != 0) {
        _lat = coord.latitude;
        _lng = coord.longitude;
      }
      if (addr != null) {
        if (addr.city.trim().isNotEmpty) _cityCtrl.text = addr.city.trim();
        if (addr.state.trim().isNotEmpty) _stateCtrl.text = addr.state.trim();
        if (addr.neighborhood.trim().isNotEmpty) {
          _neighborhoodCtrl.text = addr.neighborhood.trim();
        }
        if (addr.cep.trim().isNotEmpty) _cepCtrl.text = addr.cep.trim();
      }
      if (!silent) {
        _statusNote = 'Localização preenchida via GPS (${_cityCtrl.text}-${_stateCtrl.text}).';
      }
    });
  }

  Future<void> _lookupCep() async {
    final digits = _cepCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 8) {
      setState(() => _statusNote = 'Informe um CEP válido com 8 dígitos.');
      return;
    }
    setState(() {
      _cepLookingUp = true;
      _statusNote = null;
    });
    try {
      final geo = context.read<MatrizPlugavelController>().geoLogistics;
      final res = await geo.lookupCep(digits);
      if (res != null && mounted) {
        setState(() {
          final city = (res['localidade'] ?? '').toString().trim();
          final uf = (res['uf'] ?? '').toString().trim();
          final bairro = (res['bairro'] ?? '').toString().trim();
          if (city.isNotEmpty) _cityCtrl.text = city;
          if (uf.isNotEmpty) _stateCtrl.text = uf;
          if (bairro.isNotEmpty) _neighborhoodCtrl.text = bairro;
          _statusNote = 'Endereço preenchido via ViaCEP ($city-$uf).';
        });
      } else if (mounted) {
        setState(() => _statusNote = 'CEP não encontrado no ViaCEP.');
      }
    } finally {
      if (mounted) setState(() => _cepLookingUp = false);
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final xfile = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 84,
      );
      if (xfile != null && mounted) {
        setState(() {
          if (_photoPaths.length < 8) {
            _photoPaths.add(xfile.path);
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _generateCopyWithAi() async {
    setState(() {
      _aiGenerating = true;
      _statusNote = null;
    });
    try {
      final ai = context.read<AiEngineService>();
      final specSummary = _dynamicSpecs.entries
          .where((e) => e.value != null && e.value.toString().trim().isNotEmpty)
          .map((e) => '${e.key}: ${e.value}')
          .join(', ');
      final seedTitle = _titleCtrl.text.trim().isNotEmpty
          ? _titleCtrl.text.trim()
          : '$_subcategory (${_condition.label})';
      final prompt =
          'Crie uma descrição profissional, direta e confiável para um anúncio no Nexus Super Classificados.\n'
          'Categoria: ${_category.label} > $_subcategory\n'
          'Título base: $seedTitle\n'
          'Condição: ${_condition.label}\n'
          'Cidade: ${_cityCtrl.text.trim()}-${_stateCtrl.text.trim()}\n'
          '${specSummary.isNotEmpty ? "Especificações: $specSummary\n" : ""}'
          'Retorne texto pronto para venda sem exageros, em até 4 linhas, destacando segurança na negociação e retirada/envio.';

      final res = await ai.executeSegmentPrompt(
        prompt: prompt,
        mode: AiTaskMode.creativeCopy,
      );
      final text = res?.content.trim() ?? '';
      if (mounted) {
        setState(() {
          if (_titleCtrl.text.trim().isEmpty) {
            _titleCtrl.text = '$seedTitle em ${_cityCtrl.text.trim()}';
          }
          _descCtrl.text = text.isNotEmpty
              ? text
              : '$seedTitle em excelente estado (${_condition.label}). Disponível em ${_cityCtrl.text.trim()}-${_stateCtrl.text.trim()} com negociação segura via Nexus Super Classificados, agendamento de visita ou envio combinado.';
          _statusNote = 'Descrição gerada com IA (${res?.providerUsed ?? 'local'}).';
        });
      }
    } finally {
      if (mounted) setState(() => _aiGenerating = false);
    }
  }

  void _readScaleWeight() {
    final creative = context.read<ClassifiedsCreativeAdaptersService>();
    final simulated = double.tryParse(_weightCtrl.text.replaceAll(',', '.')) ?? 2.4;
    final netKg = creative.readCurrentPackageWeightKg(simulatedKg: simulated);
    setState(() {
      _weightCtrl.text = netKg.toStringAsFixed(2);
      _statusNote = 'Peso aferido pela balança: ${netKg.toStringAsFixed(2)} kg.';
    });
  }

  Future<void> _synthesizeAndPlayAbc() async {
    final creative = context.read<ClassifiedsCreativeAdaptersService>();
    if (_playingAudio) {
      await _previewPlayer.stop();
      if (mounted) setState(() => _playingAudio = false);
      return;
    }
    setState(() => _playingAudio = true);
    try {
      final res = await creative.generateInstrumentOrJingleDemo(
        title: _titleCtrl.text.trim().isNotEmpty
            ? _titleCtrl.text.trim()
            : 'Demo Nexus',
        customAbc: _abcCtrl.text,
      );
      if (_abcCtrl.text.trim().isEmpty) {
        _abcCtrl.text = res.abcNotation;
      }
      if (res.wavPath.isNotEmpty && File(res.wavPath).existsSync()) {
        await _previewPlayer.play(DeviceFileSource(res.wavPath));
        _previewPlayer.onPlayerComplete.first.then((_) {
          if (mounted) setState(() => _playingAudio = false);
        });
      } else {
        await OmniSoundService.playSuccess();
        if (mounted) {
          setState(() {
            _playingAudio = false;
            _statusNote = 'Partitura ABC gerada (${res.durationMs}ms).';
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _playingAudio = false);
    }
  }

  Future<void> _publishListing() async {
    FocusScope.of(context).unfocus();
    final nx = context.read<NexusClassifiedsProvider>();
    final mergedSpecs = Map<String, dynamic>.from(_dynamicSpecs);
    for (final entry in _specTextControllers.entries) {
      final val = entry.value.text.trim();
      if (val.isNotEmpty) mergedSpecs[entry.key] = val;
    }

    final price =
        double.tryParse(_priceCtrl.text.replaceAll(',', '.')) ?? 0.0;
    final weight =
        double.tryParse(_weightCtrl.text.replaceAll(',', '.')) ?? 1.0;
    final stock = int.tryParse(_stockCtrl.text.trim()) ?? 1;
    final tags = _tagsCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final draft = ClassifiedListing(
      id: '',
      sellerId: nx.currentActorId,
      sellerName: nx.currentActorName,
      sellerVerified: true,
      title: _titleCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      category: _category,
      subcategory: _subcategory,
      condition: _condition,
      boostTier: BoostTier.gratuito,
      priceBrl: price,
      acceptsTrade: _acceptsTrade,
      negotiable: _negotiable,
      photos: List<String>.from(_photoPaths),
      musicSheetAbc: _abcCtrl.text.trim(),
      tags: tags,
      dynamicSpecs: mergedSpecs,
      location: ClassifiedLocationInfo(
        city: _cityCtrl.text.trim(),
        stateCode: _stateCtrl.text.trim().toUpperCase(),
        neighborhood: _neighborhoodCtrl.text.trim(),
        postalCode: _cepCtrl.text.trim(),
        lat: _lat,
        lng: _lng,
        deliveryAvailable: _deliveryAvailable,
        pickupAvailable: _pickupAvailable,
        deliveryRadiusKm: _deliveryRadiusKm,
      ),
      weightKg: weight > 0 ? weight : 1.0,
      dimensionsCm: _dimensionsCtrl.text.trim().isNotEmpty
          ? _dimensionsCtrl.text.trim()
          : '30x20x15',
      stockQuantity: stock > 0 ? stock : 1,
      createdAtIso: '',
      updatedAtIso: '',
    );

    setState(() {
      _publishing = true;
      _validationErrors = const [];
    });

    try {
      final result = await nx.publishOrUpdateListing(draft);
      if (!result.ok || result.listing == null) {
        if (mounted) {
          setState(() => _validationErrors = result.errors);
        }
        return;
      }

      final published = result.listing!;
      ClassifiedsBoostOrder? boostOrder;
      if (_selectedBoost != BoostTier.gratuito) {
        boostOrder = await nx.purchaseListingBoost(
          listing: published,
          targetTier: _selectedBoost,
          couponCode: _couponCtrl.text.trim(),
        );
      }

      if (_extSelectedChannels.isNotEmpty) {
        try {
          final mkt = context.read<InteligenceMarketingService>();
          await mkt.publishHybridCampaign(
            title: published.title,
            copyText: published.description,
            entityKind: _mapCategoryToMarketingKind(
              published.category,
              published.subcategory,
            ),
            selectedChannelIds: _extSelectedChannels,
            channelDispatchModes: _extChannelModes,
            mediaPaths: published.photos,
            priceLabel: 'R\$ ${published.priceBrl.toStringAsFixed(2)}',
            city: '${published.location.city}-${published.location.stateCode}',
            fallbackToRpa: _extFallbackToRpa,
            listingId: published.id,
            category: published.category.code,
            condition: published.condition.code,
            dynamicSpecs: published.dynamicSpecs,
          );
        } catch (_) {}
      }

      await OmniSoundService.playSuccess();
      if (!mounted) return;

      if (boostOrder != null) {
        await _showBoostPixDialog(published, boostOrder);
      } else {
        final wantsBoost = await _showPostFreePublishBoostPrompt(published);
        if (wantsBoost == true && mounted) {
          await showBoostListingSheet(context, published);
        }
      }

      _resetFormAfterPublish();
      if (mounted) {
        nx.setActiveTab(ClassifiedsMainTab.explorar);
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  void _resetFormAfterPublish() {
    _titleCtrl.clear();
    _descCtrl.clear();
    _priceCtrl.clear();
    _tagsCtrl.clear();
    _abcCtrl.clear();
    _couponCtrl.clear();
    _photoPaths.clear();
    _extSelectedChannels.clear();
    _extChannelModes.clear();
    _selectedBoost = BoostTier.gratuito;
    _validationErrors = const [];
    _syncCategoryDefaults(_category);
  }

  Future<bool?> _showPostFreePublishBoostPrompt(
    ClassifiedListing listing,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OmniTheme.slate950,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: OmniTheme.alpha(OmniTheme.amber400, 0.65)),
        ),
        title: const Row(
          children: [
            Icon(Icons.rocket_launch_rounded, color: OmniTheme.amber400),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Classificado Gratuito Publicado!',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content: Text(
          'Seu anúncio "${listing.title}" já está no ar gratuitamente. Deseja impulsioná-lo agora escolhendo um plano pago (Prata, Ouro ou Diamante) para ganhar até 25x mais alcance?',
          style: const TextStyle(fontSize: 12.5, color: OmniTheme.slate200),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Manter Gratuito'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: OmniTheme.amber400,
              foregroundColor: const Color(0xFF05080F),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.bolt_rounded, size: 17),
            label: const Text(
              'Impulsionar Classificado',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showBoostPixDialog(
    ClassifiedListing listing,
    ClassifiedsBoostOrder order,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OmniTheme.slate950,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: OmniTheme.alpha(OmniTheme.neonCyan, 0.55)),
        ),
        title: Row(
          children: [
            const Icon(Icons.qr_code_2_rounded, color: OmniTheme.neonCyan),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${order.tier.label} Gerado via PIX',
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Anúncio: ${listing.title}',
              style: const TextStyle(fontSize: 12, color: OmniTheme.slate300),
            ),
            const SizedBox(height: 8),
            Text(
              'Total: R\$ ${order.amountBrl.toStringAsFixed(2)} • ${order.durationDays} dias',
              style: OmniTheme.monoStyle(
                fontSize: 16,
                color: OmniTheme.neonEmerald,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: OmniTheme.slate900,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: OmniTheme.slate700),
              ),
              child: SelectableText(
                order.pixCopyPaste,
                style: OmniTheme.monoStyle(
                  fontSize: 10.5,
                  color: OmniTheme.neonCyan,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: order.pixCopyPaste));
              Navigator.of(ctx).pop();
            },
            icon: const Icon(Icons.copy_rounded,
                size: 16, color: OmniTheme.neonCyan),
            label: const Text('Copiar PIX & Ir ao Feed',
                style: TextStyle(color: OmniTheme.neonCyan)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final creative = context.watch<ClassifiedsCreativeAdaptersService>();
    final schema = ClassifiedsTaxonomy.schemaFor(_category);
    final accent = categoryAccentColor(_category);
    final showStudioCard = _category == ClassifiedCategory.produtos ||
        _subcategory.toLowerCase().contains('música') ||
        _subcategory.toLowerCase().contains('áudio') ||
        _selectedBoost == BoostTier.superVitrineDiamante;

    final boostFinalPrice = creative.calculateDiscountedBoostPrice(
      tier: _selectedBoost,
      couponCode: _couponCtrl.text.trim(),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        // Cabeçalho
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(
            borderColor: OmniTheme.alpha(accent, 0.45),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: OmniTheme.alpha(accent, 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.add_business_rounded, color: accent),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Publicar Novo Anúncio',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Campos dinâmicos por categoria, geração IA, ViaCEP, balança & impulso PIX.',
                      style: TextStyle(fontSize: 11, color: OmniTheme.slate400),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        if (_validationErrors.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: OmniTheme.alpha(OmniTheme.neonRose, 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: OmniTheme.alpha(OmniTheme.neonRose, 0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _validationErrors
                  .map(
                    (e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        '• $e',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: OmniTheme.rose300,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],

        if (_statusNote != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: OmniTheme.alpha(OmniTheme.neonCyan, 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: OmniTheme.alpha(OmniTheme.neonCyan, 0.4)),
            ),
            child: Text(
              _statusNote!,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: OmniTheme.neonCyan,
              ),
            ),
          ),
        ],

        const SizedBox(height: 14),
        const _SectionHeader(title: '1. Categoria & Subcategoria'),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ClassifiedCategory.values.map((cat) {
              final selected = _category == cat;
              final cColor = categoryAccentColor(cat);
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  selected: selected,
                  label: Text(cat.label),
                  labelStyle: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: selected ? const Color(0xFF05080F) : cColor,
                  ),
                  selectedColor: cColor,
                  backgroundColor: OmniTheme.slate900,
                  side: BorderSide(color: OmniTheme.alpha(cColor, 0.45)),
                  onSelected: (_) => setState(() => _syncCategoryDefaults(cat)),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          value: _subcategory,
          isExpanded: true,
          dropdownColor: OmniTheme.slate900,
          decoration: const InputDecoration(labelText: 'Subcategoria'),
          items: schema.subcategories
              .map(
                (s) => DropdownMenuItem<String>(
                  value: s,
                  child: Text(s, style: const TextStyle(fontSize: 12.5)),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => _subcategory = v);
          },
        ),

        const SizedBox(height: 14),
        const _SectionHeader(title: '2. Fotos & Mídia'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickPhoto(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_rounded,
                    size: 16, color: OmniTheme.neonCyan),
                label: const Text('Galeria',
                    style: TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pickPhoto(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_rounded,
                    size: 16, color: OmniTheme.amber400),
                label: const Text('Câmera',
                    style: TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ),
          ],
        ),
        if (_photoPaths.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 82,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _photoPaths.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final path = _photoPaths[idx];
                return Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(path),
                        width: 82,
                        height: 82,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: InkWell(
                        onTap: () => setState(() => _photoPaths.removeAt(idx)),
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: Colors.black87,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.close_rounded,
                              size: 13, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],

        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(
              child: _SectionHeader(title: '3. Título, Preço & Descrição'),
            ),
            TextButton.icon(
              onPressed: _aiGenerating ? null : _generateCopyWithAi,
              icon: _aiGenerating
                  ? const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: OmniTheme.neonCyan),
                    )
                  : const Icon(Icons.auto_awesome_rounded,
                      size: 15, color: OmniTheme.neonCyan),
              label: Text(
                _aiGenerating ? 'Gerando...' : 'Gerar com IA',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: OmniTheme.neonCyan,
                ),
              ),
            ),
          ],
        ),
        TextField(
          controller: _titleCtrl,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          decoration: const InputDecoration(
            labelText: 'Título do Anúncio',
            hintText: 'Ex: Honda Civic Touring 2022 ou Guitarra Fender...',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _descCtrl,
          maxLines: 4,
          style: const TextStyle(color: Colors.white, fontSize: 12.5),
          decoration: const InputDecoration(
            labelText: 'Descrição Detalhada',
            hintText: 'Informe histórico, diferenciais, condições de entrega/visita...',
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: TextField(
                controller: _priceCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: OmniTheme.monoStyle(
                    fontSize: 15, color: OmniTheme.neonCyan),
                decoration: const InputDecoration(
                  labelText: 'Valor / Remuneração (R\$)',
                  hintText: '0.00',
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<ListingCondition>(
                value: _condition,
                dropdownColor: OmniTheme.slate900,
                decoration: const InputDecoration(labelText: 'Condição'),
                items: ListingCondition.values
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(c.label,
                            style: const TextStyle(fontSize: 12)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _condition = v);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            FilterChip(
              label: const Text('Aceita Troca'),
              selected: _acceptsTrade,
              onSelected: (v) => setState(() => _acceptsTrade = v),
            ),
            FilterChip(
              label: const Text('Preço Negociável'),
              selected: _negotiable,
              onSelected: (v) => setState(() => _negotiable = v),
            ),
            FilterChip(
              label: const Text('Entrega Disponível'),
              selected: _deliveryAvailable,
              onSelected: (v) => setState(() => _deliveryAvailable = v),
            ),
            FilterChip(
              label: const Text('Retirada / Visita'),
              selected: _pickupAvailable,
              onSelected: (v) => setState(() => _pickupAvailable = v),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _tagsCtrl,
          style: const TextStyle(color: Colors.white, fontSize: 12),
          decoration: const InputDecoration(
            labelText: 'Tags para busca e alerta climático (separadas por vírgula)',
            hintText: 'Ex: solar, climatizacao, laudo_aprovado, pronta_entrega',
          ),
        ),

        const SizedBox(height: 16),
        _SectionHeader(
          title: '4. Ficha Técnica (${_category.label})',
          accent: accent,
        ),
        const SizedBox(height: 8),
        ...schema.specFields.map((field) {
          if (field.fieldType == 'bool') {
            final current = _dynamicSpecs[field.key] == true;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: OmniTheme.slate900,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: OmniTheme.slate700),
              ),
              child: SwitchListTile(
                dense: true,
                title: Text(field.label,
                    style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.white,
                        fontWeight: FontWeight.w700)),
                activeColor: accent,
                value: current,
                onChanged: (v) =>
                    setState(() => _dynamicSpecs[field.key] = v),
              ),
            );
          }
          if (field.fieldType == 'select') {
            final current = _dynamicSpecs[field.key]?.toString() ??
                (field.options.isNotEmpty ? field.options.first : '');
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DropdownButtonFormField<String>(
                value: current,
                dropdownColor: OmniTheme.slate900,
                decoration: InputDecoration(
                  labelText:
                      '${field.label}${field.requiredField ? ' *' : ''}',
                ),
                items: field.options
                    .map(
                      (o) => DropdownMenuItem(
                        value: o,
                        child: Text(o, style: const TextStyle(fontSize: 12.5)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _dynamicSpecs[field.key] = v);
                },
              ),
            );
          }
          final ctrl = _specTextControllers[field.key]!;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextField(
              controller: ctrl,
              keyboardType: field.fieldType == 'number'
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
              style: const TextStyle(color: Colors.white, fontSize: 12.5),
              decoration: InputDecoration(
                labelText: '${field.label}${field.requiredField ? ' *' : ''}',
                hintText: field.hint,
              ),
            ),
          );
        }),

        const SizedBox(height: 12),
        const _SectionHeader(title: '5. Localização, ViaCEP & Logística / Balança'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _cepCtrl,
                keyboardType: TextInputType.number,
                style: OmniTheme.monoStyle(fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'CEP (ViaCEP)',
                  hintText: '01310-100',
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: _cepLookingUp ? null : _lookupCep,
              icon: _cepLookingUp
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Color(0xFF05080F)),
                    )
                  : const Icon(Icons.search_rounded, size: 16),
              label: const Text('ViaCEP'),
            ),
            const SizedBox(width: 6),
            IconButton(
              tooltip: 'Usar GPS Atual',
              onPressed: () => _prefillFromLocation(silent: false),
              icon: const Icon(Icons.my_location_rounded,
                  color: OmniTheme.neonCyan),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _cityCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                decoration: const InputDecoration(labelText: 'Cidade *'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _stateCtrl,
                maxLength: 2,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                decoration: const InputDecoration(
                  labelText: 'UF',
                  counterText: '',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _neighborhoodCtrl,
          style: const TextStyle(color: Colors.white, fontSize: 12.5),
          decoration: const InputDecoration(labelText: 'Bairro / Região'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _weightCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: OmniTheme.monoStyle(fontSize: 12.5),
                decoration: const InputDecoration(labelText: 'Peso (kg)'),
              ),
            ),
            const SizedBox(width: 6),
            OutlinedButton.icon(
              onPressed: _readScaleWeight,
              icon: const Icon(Icons.scale_rounded,
                  size: 15, color: OmniTheme.amber400),
              label: const Text('Balança',
                  style: TextStyle(fontSize: 11.5, color: OmniTheme.amber400)),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                controller: _stockCtrl,
                keyboardType: TextInputType.number,
                style: OmniTheme.monoStyle(fontSize: 12.5),
                decoration: const InputDecoration(labelText: 'Estoque / Qtd'),
              ),
            ),
          ],
        ),
        if (_deliveryAvailable) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Text('Raio de entrega local:',
                  style: TextStyle(fontSize: 11.5, color: OmniTheme.slate400)),
              const SizedBox(width: 8),
              Text(
                '${_deliveryRadiusKm.round()} km',
                style: OmniTheme.monoStyle(
                    fontSize: 12, color: OmniTheme.neonCyan),
              ),
              Expanded(
                child: Slider(
                  value: _deliveryRadiusKm,
                  min: 5,
                  max: 250,
                  divisions: 49,
                  activeColor: OmniTheme.neonCyan,
                  onChanged: (v) => setState(() => _deliveryRadiusKm = v),
                ),
              ),
            ],
          ),
        ],

        if (showStudioCard) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: OmniTheme.neonCardDecoration(
              borderColor: OmniTheme.alpha(OmniTheme.indigo400, 0.45),
              radius: 16,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.music_note_rounded,
                        color: OmniTheme.indigo400, size: 18),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Estúdio Musical ABC / Jingle do Anúncio',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _synthesizeAndPlayAbc,
                      icon: Icon(
                        _playingAudio
                            ? Icons.stop_circle_rounded
                            : Icons.play_circle_fill_rounded,
                        size: 16,
                        color: OmniTheme.indigo400,
                      ),
                      label: Text(
                        _playingAudio ? 'Parar' : 'Sintetizar WAV',
                        style: const TextStyle(
                            fontSize: 11, color: OmniTheme.indigo400),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _abcCtrl,
                  maxLines: 3,
                  style: OmniTheme.monoStyle(
                      fontSize: 11, color: OmniTheme.slate200),
                  decoration: const InputDecoration(
                    hintText:
                        'Opcional: cole notação ABC ou clique em "Sintetizar WAV" para gerar automaticamente.',
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),
        const _SectionHeader(title: '6. Plano de Visibilidade & Impulsionamento PIX'),
        const SizedBox(height: 8),
        ...ClassifiedsTaxonomy.boostPlans.map((plan) {
          final selected = _selectedBoost == plan.tier;
          final tierColor = boostAccentColor(plan.tier);
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _selectedBoost = plan.tier),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: OmniTheme.neonCardDecoration(
                  active: selected,
                  borderColor: selected
                      ? tierColor
                      : OmniTheme.alpha(OmniTheme.slate700, 0.8),
                  radius: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          selected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          size: 18,
                          color: selected ? tierColor : OmniTheme.slate500,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${plan.tier.label} (${plan.badgeLabel})',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: selected ? tierColor : Colors.white,
                            ),
                          ),
                        ),
                        OmniPillBadge(
                          text: '${plan.visibilityMultiplierLabel} alcance',
                          color: tierColor,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          plan.tier.priceBrl == 0
                              ? 'GRÁTIS'
                              : 'R\$ ${plan.tier.priceBrl.toStringAsFixed(2)}',
                          style: OmniTheme.monoStyle(
                            fontSize: 13,
                            color: plan.tier.priceBrl == 0
                                ? OmniTheme.neonEmerald
                                : tierColor,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...plan.perks.map(
                      (perk) => Text(
                        '• $perk',
                        style: const TextStyle(
                          fontSize: 11,
                          color: OmniTheme.slate400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),

        if (_selectedBoost != BoostTier.gratuito) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _couponCtrl,
                  onChanged: (_) => setState(() {}),
                  style: OmniTheme.monoStyle(
                      fontSize: 12.5, color: OmniTheme.neonCyan),
                  decoration: const InputDecoration(
                    labelText: 'Cupom de Desconto (NEXUS10 ou VITRINE15)',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: OmniTheme.slate900,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: OmniTheme.alpha(OmniTheme.neonEmerald, 0.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Total PIX',
                        style: TextStyle(
                            fontSize: 10, color: OmniTheme.slate400)),
                    Text(
                      'R\$ ${boostFinalPrice.toStringAsFixed(2)}',
                      style: OmniTheme.monoStyle(
                        fontSize: 15,
                        color: OmniTheme.neonEmerald,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],

        const SizedBox(height: 16),
        Builder(
          builder: (context) {
            final mkt = context.watch<InteligenceMarketingService>();
            final kind = _mapCategoryToMarketingKind(_category, _subcategory);
            final extChannels = mkt
                .channelsForEntityKind(kind)
                .where((c) => c.id != 'app_direct_marketplace')
                .toList();
            final extFeeTotal = mkt.calculateTotalFees(
              _extSelectedChannels,
              modeOverrides: _extChannelModes,
            );
            if (extChannels.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionHeader(
                  title: '7. Divulgação Híbrida Multicanal (Opcional)',
                  accent: OmniTheme.neonEmerald,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: OmniTheme.neonCardDecoration(
                    borderColor: OmniTheme.alpha(OmniTheme.neonEmerald, 0.45),
                    radius: 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Espalhe este anúncio automaticamente em portais, marketplaces e redes via API Oficial 2026 ou RPA Anti-Ban:',
                        style: TextStyle(fontSize: 11, color: OmniTheme.slate300),
                      ),
                      const SizedBox(height: 6),
                      ...extChannels.map((ch) {
                        final checked = _extSelectedChannels.contains(ch.id);
                        final mode = _extChannelModes[ch.id] ?? ch.defaultMode;
                        final fee = ch.feeForMode(mode);
                        final connected = mkt.isChannelConnectedForUser(ch.id);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              activeColor: OmniTheme.neonEmerald,
                              value: checked,
                              onChanged: (v) {
                                setState(() {
                                  if (v == true) {
                                    _extSelectedChannels.add(ch.id);
                                  } else {
                                    _extSelectedChannels.remove(ch.id);
                                  }
                                });
                              },
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      ch.label,
                                      style: const TextStyle(
                                          fontSize: 12, color: Colors.white),
                                    ),
                                  ),
                                  Text(
                                    fee > 0
                                        ? '+ R\$ ${fee.toStringAsFixed(2)}'
                                        : 'Grátis',
                                    style: OmniTheme.monoStyle(
                                      fontSize: 11,
                                      color: fee > 0
                                          ? OmniTheme.amber400
                                          : OmniTheme.neonEmerald,
                                    ),
                                  ),
                                ],
                              ),
                              subtitle: Text(
                                ch.groupLabel,
                                style: const TextStyle(
                                    fontSize: 10, color: OmniTheme.slate400),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  if (ch.supportsOfficialApi && ch.supportsRpa) ...[
                                    ChoiceChip(
                                      selected: mode ==
                                          MarketingDispatchMode.officialApi,
                                      selectedColor: OmniTheme.alpha(
                                          OmniTheme.neonCyan, 0.25),
                                      backgroundColor: OmniTheme.slate900,
                                      label: const Text('API Oficial',
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.white)),
                                      onSelected: (_) => setState(() =>
                                          _extChannelModes[ch.id] =
                                              MarketingDispatchMode
                                                  .officialApi),
                                    ),
                                    ChoiceChip(
                                      selected: mode ==
                                          MarketingDispatchMode
                                              .pythonBrowserRpa,
                                      selectedColor: OmniTheme.alpha(
                                          OmniTheme.amber400, 0.25),
                                      backgroundColor: OmniTheme.slate900,
                                      label: const Text('RPA Anti-Ban',
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.white)),
                                      onSelected: (_) => setState(() =>
                                          _extChannelModes[ch.id] =
                                              MarketingDispatchMode
                                                  .pythonBrowserRpa),
                                    ),
                                  ],
                                  ActionChip(
                                    backgroundColor: OmniTheme.slate900,
                                    label: Text(
                                      connected
                                          ? 'Conectado'
                                          : 'Conectar conta',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: connected
                                            ? OmniTheme.neonEmerald
                                            : OmniTheme.neonCyan,
                                      ),
                                    ),
                                    onPressed: () => _openQuickConnectDialog(
                                        context, mkt, ch),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(color: OmniTheme.slate800, height: 10),
                          ],
                        );
                      }),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: OmniTheme.neonCyan,
                        value: _extFallbackToRpa,
                        onChanged: (v) => setState(() => _extFallbackToRpa = v),
                        title: const Text(
                          'Fallback automático para RPA se API falhar',
                          style: TextStyle(
                              fontSize: 11, color: OmniTheme.slate300),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total Divulgação Externa:',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white)),
                          Text(
                            'R\$ ${extFeeTotal.toStringAsFixed(2)}',
                            style: OmniTheme.monoStyle(
                              fontSize: 14,
                              color: OmniTheme.neonEmerald,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),

        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton.icon(
            onPressed: _publishing ? null : _publishListing,
            icon: _publishing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Color(0xFF05080F)),
                  )
                : Icon(
                    _selectedBoost == BoostTier.gratuito
                        ? Icons.publish_rounded
                        : Icons.bolt_rounded,
                  ),
            label: Text(
              _publishing
                  ? 'Publicando...'
                  : _selectedBoost == BoostTier.gratuito
                      ? 'PUBLICAR ANÚNCIO AGORA'
                      : 'PUBLICAR + GERAR PIX (${boostFinalPrice.toStringAsFixed(2)})',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Color accent;
  const _SectionHeader({
    required this.title,
    this.accent = OmniTheme.neonCyan,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 14,
          decoration: BoxDecoration(
            color: accent,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}
