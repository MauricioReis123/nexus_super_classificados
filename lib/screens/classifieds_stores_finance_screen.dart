import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../core/modules/cash_register_module/cash_register_contract.dart';
import '../modals/classifieds_boost_listing_modal.dart';
import '../modals/classifieds_listing_detail_modal.dart';
import '../models/classifieds_models.dart';
import '../providers/matriz_plugavel_controller.dart';
import '../providers/nexus_classifieds_provider.dart';
import '../services/classifieds_creative_adapters_service.dart';
import '../services/payment_gateway_service.dart';
import '../services/sound_service.dart';

/// Aba 4 — Lojas / Vitrines PRO, Gestão de Anúncios & Lotes SKU, Caixa/Split & Impressão ESC-POS
class ClassifiedsStoresFinanceScreen extends StatefulWidget {
  const ClassifiedsStoresFinanceScreen({super.key});

  @override
  State<ClassifiedsStoresFinanceScreen> createState() =>
      _ClassifiedsStoresFinanceScreenState();
}

class _ClassifiedsStoresFinanceScreenState
    extends State<ClassifiedsStoresFinanceScreen> {
  int _subTabIndex = 0; // 0 = Vitrine PRO, 1 = Anúncios & Lotes SKU, 2 = Caixa & PIX
  bool _storeLoaded = false;

  // Formulário Vitrine PRO
  final _storeNameCtrl = TextEditingController();
  final _storeSlugCtrl = TextEditingController();
  final _storeDocCtrl = TextEditingController();
  final _storeBioCtrl = TextEditingController();
  final _storeCityCtrl = TextEditingController();
  final _storeUfCtrl = TextEditingController();
  final _storePixCtrl = TextEditingController();
  bool _supportsEscrow = true;
  bool _acceptsTradeIn = true;

  // Caixa / PIX Rápido
  final _movAmountCtrl = TextEditingController(text: '100.00');
  final _movDescCtrl = TextEditingController();
  final _pixAmountCtrl = TextEditingController(text: '49.90');
  final _pixDescCtrl = TextEditingController(text: 'Taxa / Reserva Nexus');

  String? _localMsg;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_storeLoaded) {
      final store = context.read<NexusClassifiedsProvider>().myStorefront;
      if (store != null) {
        _storeNameCtrl.text = store.storeName;
        _storeSlugCtrl.text = store.slug;
        _storeDocCtrl.text = store.documentNumber;
        _storeBioCtrl.text = store.bio;
        _storeCityCtrl.text = store.city;
        _storeUfCtrl.text = store.stateCode;
        _storePixCtrl.text = store.pixKey;
        _supportsEscrow = store.supportsEscrow;
        _acceptsTradeIn = store.acceptsTradeIn;
        _storeLoaded = true;
      }
    }
  }

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _storeSlugCtrl.dispose();
    _storeDocCtrl.dispose();
    _storeBioCtrl.dispose();
    _storeCityCtrl.dispose();
    _storeUfCtrl.dispose();
    _storePixCtrl.dispose();
    _movAmountCtrl.dispose();
    _movDescCtrl.dispose();
    _pixAmountCtrl.dispose();
    _pixDescCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveStorefront(NexusClassifiedsProvider nx) async {
    final prev = nx.myStorefront;
    final cleanSlug = _storeSlugCtrl.text.trim().isNotEmpty
        ? _storeSlugCtrl.text.trim()
        : _storeNameCtrl.text
            .trim()
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    final next = SellerStorefront(
      sellerId: nx.currentActorId,
      storeName: _storeNameCtrl.text.trim().isNotEmpty
          ? _storeNameCtrl.text.trim()
          : 'Vitrine Nexus PRO',
      slug: cleanSlug,
      documentNumber: _storeDocCtrl.text.trim(),
      verifiedKyc: prev?.verifiedKyc ?? true,
      bio: _storeBioCtrl.text.trim(),
      city: _storeCityCtrl.text.trim().isNotEmpty
          ? _storeCityCtrl.text.trim()
          : 'São Paulo',
      stateCode: _storeUfCtrl.text.trim().isNotEmpty
          ? _storeUfCtrl.text.trim().toUpperCase()
          : 'SP',
      activeListingsCount: nx.myListings.length,
      completedSalesCount: prev?.completedSalesCount ?? 0,
      ratingAverage: prev?.ratingAverage ?? 5.0,
      responseRatePct: prev?.responseRatePct ?? 99.0,
      supportsEscrow: _supportsEscrow,
      acceptsTradeIn: _acceptsTradeIn,
      pixKey: _storePixCtrl.text.trim(),
      createdAtIso: prev?.createdAtIso ?? DateTime.now().toIso8601String(),
    );
    await nx.saveMyStorefront(next);
    await OmniSoundService.playSuccess();
    if (mounted) {
      setState(() => _localMsg = 'Vitrine PRO "${next.storeName}" salva!');
    }
  }

  Future<void> _openAddBatchDialog(
    BuildContext context,
    NexusClassifiedsProvider nx,
  ) async {
    final pool = nx.myListings.isNotEmpty ? nx.myListings : nx.allListings;
    if (pool.isEmpty) return;
    ClassifiedListing selected = pool.first;
    final skuCtrl = TextEditingController(
        text: 'SKU-${DateTime.now().millisecondsSinceEpoch % 10000}');
    final labelCtrl = TextEditingController(text: 'Lote Principal');
    final qtyCtrl = TextEditingController(text: '5');
    final costCtrl = TextEditingController(text: '120.00');
    final ncmCtrl = TextEditingController(text: '85171231');

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          backgroundColor: OmniTheme.slate950,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: OmniTheme.alpha(OmniTheme.neonCyan, 0.5)),
          ),
          title: const Text(
            'Cadastrar Lote / SKU de Estoque',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selected.id,
                  isExpanded: true,
                  dropdownColor: OmniTheme.slate900,
                  decoration: const InputDecoration(labelText: 'Anúncio Vinculado'),
                  items: pool
                      .map((l) => DropdownMenuItem(
                            value: l.id,
                            child: Text(l.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12)),
                          ))
                      .toList(),
                  onChanged: (id) {
                    if (id == null) return;
                    setModal(() =>
                        selected = pool.firstWhere((e) => e.id == id));
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: skuCtrl,
                  style: OmniTheme.monoStyle(fontSize: 12),
                  decoration: const InputDecoration(labelText: 'Código SKU'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: labelCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: const InputDecoration(labelText: 'Identificação do Lote'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        style: OmniTheme.monoStyle(fontSize: 12),
                        decoration: const InputDecoration(labelText: 'Qtd'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: costCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        style: OmniTheme.monoStyle(fontSize: 12),
                        decoration: const InputDecoration(labelText: 'Custo Un.'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: ncmCtrl,
                  style: OmniTheme.monoStyle(fontSize: 12),
                  decoration: const InputDecoration(labelText: 'NCM Fiscal'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () async {
                final batch = ListingStockBatch(
                  id: 'bat_${DateTime.now().millisecondsSinceEpoch}',
                  sellerId: nx.currentActorId,
                  listingId: selected.id,
                  skuCode: skuCtrl.text.trim(),
                  batchLabel: labelCtrl.text.trim(),
                  quantityAvailable: int.tryParse(qtyCtrl.text.trim()) ?? 1,
                  unitCostBrl:
                      double.tryParse(costCtrl.text.replaceAll(',', '.')) ??
                          0.0,
                  weightGrams: (selected.weightKg * 1000).round(),
                  ncmCode: ncmCtrl.text.trim(),
                  updatedAtIso: DateTime.now().toIso8601String(),
                );
                await nx.addStockBatch(batch);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Salvar Lote'),
            ),
          ],
        ),
      ),
    );

    skuCtrl.dispose();
    labelCtrl.dispose();
    qtyCtrl.dispose();
    costCtrl.dispose();
    ncmCtrl.dispose();
  }

  Future<void> _openPixChargeModal(
    BuildContext context,
    PaymentTransactionReceipt receipt,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OmniTheme.slate950,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: OmniTheme.alpha(OmniTheme.neonEmerald, 0.5)),
        ),
        title: const Text('Cobrança PIX & Split Calculado',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bruto: R\$ ${receipt.grossAmount.toStringAsFixed(2)} • Líquido Split: R\$ ${receipt.netAmount.toStringAsFixed(2)}',
              style: OmniTheme.monoStyle(
                  fontSize: 13, color: OmniTheme.neonEmerald),
            ),
            const SizedBox(height: 8),
            ...receipt.splits.map(
              (s) => Text(
                '• ${s.recipientName}: R\$ ${s.amount.toStringAsFixed(2)}',
                style:
                    const TextStyle(fontSize: 11.5, color: OmniTheme.slate300),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: OmniTheme.slate900,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: OmniTheme.slate700),
              ),
              child: SelectableText(
                receipt.pixCopyPaste,
                style: OmniTheme.monoStyle(
                    fontSize: 10, color: OmniTheme.neonCyan),
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: receipt.pixCopyPaste));
              Navigator.of(ctx).pop();
            },
            icon: const Icon(Icons.copy_rounded,
                size: 16, color: OmniTheme.neonCyan),
            label: const Text('Copiar PIX',
                style: TextStyle(color: OmniTheme.neonCyan)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nx = context.watch<NexusClassifiedsProvider>();
    final matriz = context.watch<MatrizPlugavelController>();
    final cash = matriz.cashRegister;
    final split = matriz.paymentSplit;
    final gateway = context.watch<PaymentGatewayService>();
    final creative = context.read<ClassifiedsCreativeAdaptersService>();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          color: OmniTheme.slate950,
          child: Row(
            children: [
              _SubPill(
                label: 'Vitrine PRO',
                active: _subTabIndex == 0,
                color: OmniTheme.neonCyan,
                onTap: () => setState(() => _subTabIndex = 0),
              ),
              const SizedBox(width: 6),
              _SubPill(
                label: 'Anúncios & SKU (${nx.myListings.length})',
                active: _subTabIndex == 1,
                color: OmniTheme.amber400,
                onTap: () => setState(() => _subTabIndex = 1),
              ),
              const SizedBox(width: 6),
              _SubPill(
                label: 'Caixa & PIX',
                active: _subTabIndex == 2,
                color: OmniTheme.neonEmerald,
                onTap: () => setState(() => _subTabIndex = 2),
              ),
            ],
          ),
        ),
        if (_localMsg != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            color: OmniTheme.alpha(OmniTheme.neonCyan, 0.14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _localMsg!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: OmniTheme.neonCyan,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => setState(() => _localMsg = null),
                  child: const Icon(Icons.close_rounded,
                      size: 15, color: OmniTheme.slate400),
                ),
              ],
            ),
          ),
        Expanded(
          child: _subTabIndex == 0
              ? _buildStorefrontTab(nx)
              : _subTabIndex == 1
                  ? _buildListingsAndBatchesTab(context, nx, creative)
                  : _buildCashAndSplitTab(
                      context, nx, cash, split, gateway),
        ),
      ],
    );
  }

  Widget _buildStorefrontTab(NexusClassifiedsProvider nx) {
    final store = nx.myStorefront;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: OmniTheme.alpha(OmniTheme.neonCyan, 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.storefront_rounded,
                        color: OmniTheme.neonCyan),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store?.storeName ?? 'Sua Vitrine PRO',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          '@${store?.slug ?? 'vitrine-nexus'} • ${store?.city ?? 'SP'}',
                          style: const TextStyle(
                              fontSize: 11, color: OmniTheme.slate400),
                        ),
                      ],
                    ),
                  ),
                  OmniPillBadge(
                    text: '★ ${(store?.ratingAverage ?? 5.0).toStringAsFixed(1)}',
                    color: OmniTheme.amber400,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _MiniStat(
                    label: 'Ativos',
                    value: '${nx.myListings.length}',
                    color: OmniTheme.neonCyan,
                  ),
                  const SizedBox(width: 8),
                  _MiniStat(
                    label: 'Vendas',
                    value: '${store?.completedSalesCount ?? 0}',
                    color: OmniTheme.neonEmerald,
                  ),
                  const SizedBox(width: 8),
                  _MiniStat(
                    label: 'Resposta',
                    value:
                        '${(store?.responseRatePct ?? 99).toStringAsFixed(0)}%',
                    color: OmniTheme.amber400,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _storeNameCtrl,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          decoration:
              const InputDecoration(labelText: 'Nome da Loja / Vitrine PRO'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _storeSlugCtrl,
                style: OmniTheme.monoStyle(fontSize: 12),
                decoration: const InputDecoration(labelText: 'Slug Público'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _storeDocCtrl,
                style: OmniTheme.monoStyle(fontSize: 12),
                decoration: const InputDecoration(labelText: 'CPF / CNPJ'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _storeBioCtrl,
          maxLines: 3,
          style: const TextStyle(color: Colors.white, fontSize: 12.5),
          decoration:
              const InputDecoration(labelText: 'Apresentação & Garantias'),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _storeCityCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                decoration: const InputDecoration(labelText: 'Cidade'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _storeUfCtrl,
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
        const SizedBox(height: 10),
        TextField(
          controller: _storePixCtrl,
          style: OmniTheme.monoStyle(fontSize: 12.5),
          decoration:
              const InputDecoration(labelText: 'Chave PIX para Repasse'),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          dense: true,
          title: const Text('Aceita Pagamento Protegido (Escrow / Split)',
              style: TextStyle(fontSize: 12, color: Colors.white)),
          activeColor: OmniTheme.neonEmerald,
          value: _supportsEscrow,
          onChanged: (v) => setState(() => _supportsEscrow = v),
        ),
        SwitchListTile(
          dense: true,
          title: const Text('Aceita Troca / Avaliação na Vitrine',
              style: TextStyle(fontSize: 12, color: Colors.white)),
          activeColor: OmniTheme.amber400,
          value: _acceptsTradeIn,
          onChanged: (v) => setState(() => _acceptsTradeIn = v),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton.icon(
            onPressed: () => _saveStorefront(nx),
            icon: const Icon(Icons.save_rounded, size: 17),
            label: const Text('SALVAR VITRINE PRO'),
          ),
        ),
      ],
    );
  }

  Widget _buildListingsAndBatchesTab(
    BuildContext context,
    NexusClassifiedsProvider nx,
    ClassifiedsCreativeAdaptersService creative,
  ) {
    final mine = nx.myListings;
    final freeCount =
        mine.where((item) => item.boostTier == BoostTier.gratuito).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Meus Anúncios & Placas ESC/POS',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => nx.setActiveTab(ClassifiedsMainTab.anunciar),
              icon: const Icon(Icons.add_circle_outline_rounded,
                  size: 16, color: OmniTheme.neonCyan),
              label: const Text('Novo',
                  style: TextStyle(color: OmniTheme.neonCyan, fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (freeCount > 0) ...[
          Container(
            padding: const EdgeInsets.all(11),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: OmniTheme.neonCardDecoration(
              borderColor: OmniTheme.alpha(OmniTheme.amber400, 0.55),
              radius: 14,
            ),
            child: Row(
              children: [
                const Icon(Icons.rocket_launch_rounded,
                    color: OmniTheme.amber400, size: 20),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Você possui $freeCount anúncio(s) gratuito(s). Toque em "Impulsionar" para escolher um plano pago e ganhar até 25x mais alcance.',
                    style: const TextStyle(
                      fontSize: 11.2,
                      color: OmniTheme.slate200,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (mine.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: OmniTheme.neonCardDecoration(),
            child: const Text(
              'Você ainda não publicou anúncios próprios. Toque em "Novo" para cadastrar.',
              style: TextStyle(fontSize: 12, color: OmniTheme.slate400),
            ),
          )
        else
          ...mine.map((item) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: OmniTheme.neonCardDecoration(radius: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      OmniPillBadge(
                        text: item.status.label,
                        color: item.status == ClassifiedListingStatus.ativo
                            ? OmniTheme.neonEmerald
                            : OmniTheme.amber400,
                      ),
                      const SizedBox(width: 6),
                      OmniPillBadge(
                        text: item.boostTier.label,
                        color: boostAccentColor(item.boostTier),
                      ),
                      const Spacer(),
                      Text(
                        'R\$ ${item.priceBrl.toStringAsFixed(2)}',
                        style: OmniTheme.monoStyle(
                          fontSize: 13.5,
                          color: OmniTheme.neonCyan,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () => showListingDetailSheet(context, item),
                    child: Text(
                      item.title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _MiniActionButton(
                          label: item.isBoosted
                              ? 'Upgrade Plano'
                              : 'Impulsionar',
                          color: item.isBoosted
                              ? boostAccentColor(item.boostTier)
                              : OmniTheme.amber400,
                          onTap: () async {
                            final upgraded =
                                await showBoostListingSheet(context, item);
                            if (upgraded == true && mounted) {
                              setState(() => _localMsg =
                                  'Plano pago ativado para "${item.title}"!');
                            }
                          },
                        ),
                        const SizedBox(width: 6),
                        _MiniActionButton(
                          label: 'Ativar',
                          color: OmniTheme.neonEmerald,
                          onTap: () => nx.updateListingStatus(
                              item.id, ClassifiedListingStatus.ativo),
                        ),
                        const SizedBox(width: 6),
                        _MiniActionButton(
                          label: 'Pausar',
                          color: OmniTheme.slate400,
                          onTap: () => nx.updateListingStatus(
                              item.id, ClassifiedListingStatus.pausado),
                        ),
                        const SizedBox(width: 6),
                        _MiniActionButton(
                          label: 'Vendido',
                          color: OmniTheme.amber400,
                          onTap: () => nx.updateListingStatus(
                              item.id, ClassifiedListingStatus.vendido),
                        ),
                        const SizedBox(width: 6),
                        _MiniActionButton(
                          label: 'Placa QR ESC/POS',
                          color: OmniTheme.neonCyan,
                          onTap: () async {
                            await creative.printListingQrPlaqueOrShippingLabel(
                              listing: item,
                              mode: 'qr_plaque',
                            );
                            if (mounted) {
                              setState(() => _localMsg =
                                  'Placa QR enviada para impressora/spooler.');
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),

        if (nx.boostOrders.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Text(
            'Pedidos de Impulsionamento',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          ...nx.boostOrders.take(8).map((order) {
            final linkedListing = nx.latestListingById(order.listingId);
            final title = linkedListing?.title ?? 'Anúncio #${order.listingId}';
            final paid = order.isPaid;
            return Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: OmniTheme.bgCard,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: paid
                      ? OmniTheme.alpha(OmniTheme.neonEmerald, 0.45)
                      : OmniTheme.alpha(OmniTheme.amber400, 0.55),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    paid
                        ? Icons.verified_rounded
                        : Icons.pending_actions_rounded,
                    color: paid ? OmniTheme.neonEmerald : OmniTheme.amber400,
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          '${order.tier.label} • R\$ ${order.amountBrl.toStringAsFixed(2)} • ${paid ? 'Ativo' : 'Aguardando pagamento'}',
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: OmniTheme.slate400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!paid && linkedListing != null)
                    TextButton(
                      onPressed: () => showBoostListingSheet(
                        context,
                        linkedListing,
                        resumeOrder: order,
                      ),
                      child: const Text(
                        'Pagar',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: OmniTheme.amber400,
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
        ],

        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Lotes de Estoque & SKUs',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () => _openAddBatchDialog(context, nx),
              icon: const Icon(Icons.inventory_2_rounded, size: 15),
              label: const Text('Novo Lote', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (nx.stockBatches.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: OmniTheme.neonCardDecoration(radius: 16),
            child: const Text(
              'Nenhum lote SKU cadastrado. Lotes cadastrados dão baixa automática quando propostas são aceitas.',
              style: TextStyle(fontSize: 12, color: OmniTheme.slate400),
            ),
          )
        else
          ...nx.stockBatches.map(
            (b) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: OmniTheme.bgCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: OmniTheme.slate800),
              ),
              child: Row(
                children: [
                  const Icon(Icons.qr_code_rounded,
                      color: OmniTheme.amber400, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${b.skuCode} • ${b.batchLabel}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Qtd: ${b.quantityAvailable} • NCM ${b.ncmCode.isNotEmpty ? b.ncmCode : '-'}',
                          style: const TextStyle(
                              fontSize: 11, color: OmniTheme.slate400),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'R\$ ${b.unitCostBrl.toStringAsFixed(2)}',
                    style: OmniTheme.monoStyle(
                        fontSize: 12, color: OmniTheme.neonEmerald),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCashAndSplitTab(
    BuildContext context,
    NexusClassifiedsProvider nx,
    dynamic cash,
    dynamic split,
    PaymentGatewayService gateway,
  ) {
    final shift = cash.activeShift;
    final dre = cash.generateDre();
    final movements = cash.movements as List<CashMovement>;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        // Card Caixa Operacional
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(
            borderColor: OmniTheme.alpha(OmniTheme.neonEmerald, 0.45),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  OmniPillBadge(
                    text: shift != null ? 'CAIXA ABERTO' : 'CAIXA FECHADO',
                    color: shift != null
                        ? OmniTheme.neonEmerald
                        : OmniTheme.amber400,
                  ),
                  const Spacer(),
                  Text(
                    'Saldo: R\$ ${cash.currentDrawerBalance.toStringAsFixed(2)}',
                    style: OmniTheme.monoStyle(
                      fontSize: 16,
                      color: OmniTheme.neonEmerald,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: shift != null
                          ? null
                          : () => cash.openShift(
                                operatorId: nx.currentActorId,
                                openingFloat: 150.0,
                              ),
                      icon: const Icon(Icons.lock_open_rounded, size: 15),
                      label: const Text('Abrir Turno (R\$150)',
                          style: TextStyle(fontSize: 11.5)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: shift == null
                          ? null
                          : () => cash.closeShift(
                                declaredClosingBalance:
                                    cash.currentDrawerBalance,
                              ),
                      icon: const Icon(Icons.lock_rounded,
                          size: 15, color: OmniTheme.neonRose),
                      label: const Text('Fechar Turno',
                          style: TextStyle(
                              fontSize: 11.5, color: OmniTheme.neonRose)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _movAmountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: OmniTheme.monoStyle(fontSize: 13),
                      decoration: const InputDecoration(labelText: 'Valor R\$'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _movDescCtrl,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 12.5),
                      decoration: const InputDecoration(
                          labelText: 'Descrição (venda, sangria...)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _MiniActionButton(
                      label: '+ Venda',
                      color: OmniTheme.neonEmerald,
                      onTap: () {
                        final v = double.tryParse(
                                _movAmountCtrl.text.replaceAll(',', '.')) ??
                            0.0;
                        if (v > 0) {
                          cash.recordMovement(
                            kind: CashMovementKind.saleInflow,
                            amount: v,
                            description: _movDescCtrl.text.trim().isNotEmpty
                                ? _movDescCtrl.text.trim()
                                : 'Venda Balcão / Classificados',
                            operatorId: nx.currentActorId,
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _MiniActionButton(
                      label: '+ Suprimento',
                      color: OmniTheme.neonCyan,
                      onTap: () {
                        final v = double.tryParse(
                                _movAmountCtrl.text.replaceAll(',', '.')) ??
                            0.0;
                        if (v > 0) {
                          cash.recordMovement(
                            kind: CashMovementKind.supply,
                            amount: v,
                            description: _movDescCtrl.text.trim().isNotEmpty
                                ? _movDescCtrl.text.trim()
                                : 'Suprimento de Caixa',
                            operatorId: nx.currentActorId,
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _MiniActionButton(
                      label: '- Sangria',
                      color: OmniTheme.neonRose,
                      onTap: () {
                        final v = double.tryParse(
                                _movAmountCtrl.text.replaceAll(',', '.')) ??
                            0.0;
                        if (v > 0) {
                          cash.recordMovement(
                            kind: CashMovementKind.bleeding,
                            amount: v,
                            description: _movDescCtrl.text.trim().isNotEmpty
                                ? _movDescCtrl.text.trim()
                                : 'Sangria / Retirada',
                            operatorId: nx.currentActorId,
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),
        // DRE 30 dias
        Container(
          padding: const EdgeInsets.all(13),
          decoration: OmniTheme.neonCardDecoration(radius: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Resumo Gerencial (DRE 30 dias)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _MiniStat(
                    label: 'Receita Bruta',
                    value: 'R\$ ${dre.grossRevenue.toStringAsFixed(0)}',
                    color: OmniTheme.neonCyan,
                  ),
                  const SizedBox(width: 6),
                  _MiniStat(
                    label: 'Despesas',
                    value: 'R\$ ${dre.operatingExpenses.toStringAsFixed(0)}',
                    color: OmniTheme.neonRose,
                  ),
                  const SizedBox(width: 6),
                  _MiniStat(
                    label: 'Lucro Líq.',
                    value: 'R\$ ${dre.netProfit.toStringAsFixed(0)}',
                    color: OmniTheme.neonEmerald,
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),
        // Cobrança PIX & Split Instantâneo
        Container(
          padding: const EdgeInsets.all(13),
          decoration: OmniTheme.neonCardDecoration(
            borderColor: OmniTheme.alpha(OmniTheme.neonCyan, 0.45),
            radius: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Gerar Cobrança PIX com Split Multi-Recebedor',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pixAmountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      style: OmniTheme.monoStyle(
                          fontSize: 13, color: OmniTheme.neonCyan),
                      decoration: const InputDecoration(labelText: 'Valor PIX'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _pixDescCtrl,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 12.5),
                      decoration: const InputDecoration(labelText: 'Descrição'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: gateway.processing
                      ? null
                      : () async {
                          final amt = double.tryParse(
                                  _pixAmountCtrl.text.replaceAll(',', '.')) ??
                              49.90;
                          final receipt = await gateway.createPixCharge(
                            amount: amt,
                            description: _pixDescCtrl.text.trim(),
                            customerId: nx.currentActorId,
                          );
                          if (context.mounted) {
                            await _openPixChargeModal(context, receipt);
                          }
                        },
                  icon: const Icon(Icons.qr_code_2_rounded, size: 17),
                  label: Text(gateway.processing
                      ? 'Gerando...'
                      : 'Gerar PIX EMV & Split (${split.defaultRules.length} regras)'),
                ),
              ),
            ],
          ),
        ),

        if (movements.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Text(
            'Últimas Movimentações do Caixa',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          ...movements.take(10).map(
                (m) => Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  decoration: BoxDecoration(
                    color: OmniTheme.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: OmniTheme.slate800),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        m.isInflow
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded,
                        size: 16,
                        color: m.isInflow
                            ? OmniTheme.neonEmerald
                            : OmniTheme.neonRose,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          m.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.white),
                        ),
                      ),
                      Text(
                        '${m.isInflow ? '+' : '-'} R\$ ${m.amount.toStringAsFixed(2)}',
                        style: OmniTheme.monoStyle(
                          fontSize: 12,
                          color: m.isInflow
                              ? OmniTheme.neonEmerald
                              : OmniTheme.neonRose,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ],
    );
  }
}

class _SubPill extends StatelessWidget {
  final String label;
  final bool active;
  final Color color;
  final VoidCallback onTap;
  const _SubPill({
    required this.label,
    required this.active,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            color: active ? OmniTheme.alpha(color, 0.16) : OmniTheme.slate900,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: active ? color : OmniTheme.slate800),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: active ? color : OmniTheme.slate300,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: OmniTheme.slate900,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: OmniTheme.alpha(color, 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style:
                    const TextStyle(fontSize: 10, color: OmniTheme.slate400)),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: OmniTheme.monoStyle(
                fontSize: 12.5,
                color: color,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniActionButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _MiniActionButton({
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: OmniTheme.alpha(color, 0.14),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: OmniTheme.alpha(color, 0.45)),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ),
    );
  }
}
