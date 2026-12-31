import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../models/classifieds_models.dart';
import '../providers/nexus_classifieds_provider.dart';
import '../services/sound_service.dart';
import '../utils/classifieds_taxonomy.dart';

/// Abre o fluxo completo "Impulsionar Classificado":
/// escolha de plano pago -> cupom opcional -> PIX ou Checkout Pro -> confirmação e ativação imediata.
Future<bool?> showBoostListingSheet(
  BuildContext context,
  ClassifiedListing listing, {
  ClassifiedsBoostOrder? resumeOrder,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.90,
      child: ClassifiedsBoostListingSheet(
        listing: listing,
        resumeOrder: resumeOrder,
      ),
    ),
  );
}

Color _boostPlanColor(BoostTier tier) {
  switch (tier) {
    case BoostTier.superVitrineDiamante:
      return OmniTheme.neonCyan;
    case BoostTier.topoOuro:
      return OmniTheme.amber400;
    case BoostTier.destaquePrata:
      return OmniTheme.sky400;
    case BoostTier.gratuito:
      return OmniTheme.slate400;
  }
}

String _formatIsoBr(String iso) {
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  final d = parsed.day.toString().padLeft(2, '0');
  final m = parsed.month.toString().padLeft(2, '0');
  return '$d/$m/${parsed.year}';
}

class ClassifiedsBoostListingSheet extends StatefulWidget {
  final ClassifiedListing listing;
  final ClassifiedsBoostOrder? resumeOrder;

  const ClassifiedsBoostListingSheet({
    super.key,
    required this.listing,
    this.resumeOrder,
  });

  @override
  State<ClassifiedsBoostListingSheet> createState() =>
      _ClassifiedsBoostListingSheetState();
}

class _ClassifiedsBoostListingSheetState
    extends State<ClassifiedsBoostListingSheet> {
  final _couponCtrl = TextEditingController();
  late BoostTier _selectedTier;
  String _paymentMethod = 'PIX'; // 'PIX' | 'CHECKOUT_PRO'
  ClassifiedsBoostOrder? _pendingOrder;
  ClassifiedsBoostOrder? _confirmedOrder;
  bool _submitting = false;
  bool _copiedPix = false;
  bool _copiedCheckoutUrl = false;
  String? _feedback;

  @override
  void initState() {
    super.initState();
    if (widget.resumeOrder != null && !widget.resumeOrder!.isPaid) {
      _pendingOrder = widget.resumeOrder;
      _selectedTier = widget.resumeOrder!.tier;
      _paymentMethod = widget.resumeOrder!.paymentMethod;
      _couponCtrl.text = widget.resumeOrder!.couponCode;
    } else {
      // Sugere automaticamente um upgrade acima do plano atual
      switch (widget.listing.boostTier) {
        case BoostTier.gratuito:
          _selectedTier = BoostTier.destaquePrata;
          break;
        case BoostTier.destaquePrata:
          _selectedTier = BoostTier.topoOuro;
          break;
        case BoostTier.topoOuro:
        case BoostTier.superVitrineDiamante:
          _selectedTier = BoostTier.superVitrineDiamante;
          break;
      }
    }
  }

  @override
  void dispose() {
    _couponCtrl.dispose();
    super.dispose();
  }

  Future<void> _generatePaymentOrder(
    NexusClassifiedsProvider nx,
    ClassifiedListing currentListing,
  ) async {
    setState(() {
      _submitting = true;
      _feedback = null;
      _copiedPix = false;
      _copiedCheckoutUrl = false;
    });
    try {
      final order = await nx.purchaseListingBoost(
        listing: currentListing,
        targetTier: _selectedTier,
        couponCode: _couponCtrl.text.trim(),
        paymentMethod: _paymentMethod,
        activateImmediately: false,
      );
      if (!mounted) return;
      if (order == null) {
        setState(() => _feedback = 'Selecione um plano pago para impulsionar.');
        return;
      }
      await OmniSoundService.playSuccess();
      if (!mounted) return;
      setState(() => _pendingOrder = order);
    } catch (e) {
      if (mounted) {
        setState(() => _feedback = 'Não foi possível gerar o pagamento: $e');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _confirmPayment(
    NexusClassifiedsProvider nx,
    ClassifiedListing currentListing,
  ) async {
    final order = _pendingOrder;
    if (order == null) return;
    setState(() {
      _submitting = true;
      _feedback = null;
    });
    try {
      final res = await nx.confirmListingBoostPayment(
        order: order,
        listing: currentListing,
      );
      if (!mounted) return;
      if (res.ok && res.order != null) {
        await OmniSoundService.playSuccess();
        if (!mounted) return;
        setState(() {
          _confirmedOrder = res.order;
          _pendingOrder = null;
          _feedback = res.message;
        });
      } else {
        setState(() => _feedback = res.message);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _feedback = 'Falha ao confirmar pagamento: $e');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nx = context.watch<NexusClassifiedsProvider>();
    final liveListing =
        nx.latestListingById(widget.listing.id) ?? widget.listing;
    final paidPlans = ClassifiedsTaxonomy.boostPlans
        .where((p) => p.tier != BoostTier.gratuito)
        .toList();
    final discountedPrice = nx.creativeAdapters.calculateDiscountedBoostPrice(
      tier: _selectedTier,
      couponCode: _couponCtrl.text.trim(),
    );
    final hasDiscount = discountedPrice < _selectedTier.priceBrl - 0.009;
    final selectedAccent = _boostPlanColor(_selectedTier);

    return Container(
      decoration: BoxDecoration(
        color: OmniTheme.bgDark,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: OmniTheme.alpha(selectedAccent, 0.55)),
      ),
      child: Column(
        children: [
          // Cabeçalho
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: OmniTheme.alpha(OmniTheme.amber400, 0.16),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: OmniTheme.amber400),
                  ),
                  child: const Icon(
                    Icons.rocket_launch_rounded,
                    color: OmniTheme.amber400,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Impulsionar Classificado',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        _confirmedOrder != null
                            ? 'Plano pago ativado!'
                            : _pendingOrder != null
                                ? 'Etapa 2 de 2 • Pagamento do plano'
                                : 'Etapa 1 de 2 • Escolha o plano pago',
                        style: const TextStyle(
                          fontSize: 11,
                          color: OmniTheme.slate400,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () =>
                      Navigator.of(context).pop(_confirmedOrder != null),
                  icon:
                      const Icon(Icons.close_rounded, color: OmniTheme.slate300),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: OmniTheme.slate800),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: [
                // Resumo do anúncio selecionado
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: OmniTheme.neonCardDecoration(radius: 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                OmniPillBadge(
                                  text: liveListing.category.label,
                                  color: OmniTheme.neonCyan,
                                  fontSize: 9.5,
                                ),
                                OmniPillBadge(
                                  text: 'Atual: ${liveListing.boostTier.label}',
                                  color: _boostPlanColor(liveListing.boostTier),
                                  fontSize: 9.5,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              liveListing.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${liveListing.location.city}-${liveListing.location.stateCode} • ${liveListing.viewsCount} views',
                              style: const TextStyle(
                                fontSize: 11,
                                color: OmniTheme.slate400,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        liveListing.priceBrl > 0
                            ? 'R\$ ${liveListing.priceBrl.toStringAsFixed(2)}'
                            : 'A combinar',
                        style: OmniTheme.monoStyle(
                          fontSize: 13.5,
                          color: OmniTheme.neonEmerald,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                if (_feedback != null && _confirmedOrder == null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: OmniTheme.alpha(OmniTheme.amber400, 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: OmniTheme.amber400),
                    ),
                    child: Text(
                      _feedback!,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: OmniTheme.amber400,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],

                if (_confirmedOrder != null)
                  _buildSuccessStep(liveListing, _confirmedOrder!)
                else if (_pendingOrder != null)
                  _buildPaymentStep(liveListing, _pendingOrder!)
                else
                  _buildPlanSelectionStep(
                    paidPlans,
                    liveListing,
                    discountedPrice,
                    hasDiscount,
                  ),
              ],
            ),
          ),

          // Barra Inferior Fixa
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: const BoxDecoration(
              color: OmniTheme.slate950,
              border: Border(top: BorderSide(color: OmniTheme.slate800)),
            ),
            child: SafeArea(
              top: false,
              child: _confirmedOrder != null
                  ? SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: OmniTheme.neonEmerald,
                          foregroundColor: const Color(0xFF04100C),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        onPressed: () => Navigator.of(context).pop(true),
                        icon: const Icon(Icons.check_circle_rounded, size: 18),
                        label: const Text(
                          'Concluir & Ver Anúncio Impulsionado',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    )
                  : _pendingOrder != null
                      ? Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _submitting
                                    ? null
                                    : () => setState(() {
                                          _pendingOrder = null;
                                          _feedback = null;
                                        }),
                                child: const Text('Trocar Plano'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: OmniTheme.neonEmerald,
                                  foregroundColor: const Color(0xFF04100C),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                ),
                                onPressed: _submitting
                                    ? null
                                    : () => _confirmPayment(nx, liveListing),
                                icon: _submitting
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFF04100C),
                                        ),
                                      )
                                    : const Icon(
                                        Icons.verified_rounded,
                                        size: 18,
                                      ),
                                label: Text(
                                  _submitting
                                      ? 'Ativando...'
                                      : 'Já Paguei • Ativar Plano',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w900),
                                ),
                              ),
                            ),
                          ],
                        )
                      : SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: selectedAccent,
                              foregroundColor: const Color(0xFF05080F),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                            onPressed: _submitting
                                ? null
                                : () => _generatePaymentOrder(nx, liveListing),
                            icon: _submitting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Color(0xFF05080F),
                                    ),
                                  )
                                : const Icon(
                                    Icons.rocket_launch_rounded,
                                    size: 18,
                                  ),
                            label: Text(
                              _submitting
                                  ? 'Gerando pagamento...'
                                  : 'Pagar ${_selectedTier.label} (R\$ ${discountedPrice.toStringAsFixed(2)})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanSelectionStep(
    List<ClassifiedBoostPlanInfo> paidPlans,
    ClassifiedListing currentListing,
    double discountedPrice,
    bool hasDiscount,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Escolha o Plano Pago de Privilégios',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Transforme seu classificado gratuito em anúncio pago para aparecer no topo das buscas, receber mais cliques e alertas automáticos.',
          style: TextStyle(fontSize: 11.5, color: OmniTheme.slate400),
        ),
        const SizedBox(height: 10),
        ...paidPlans.map((plan) {
          final selected = _selectedTier == plan.tier;
          final isCurrent = currentListing.boostTier == plan.tier;
          final color = _boostPlanColor(plan.tier);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _selectedTier = plan.tier),
              child: Container(
                padding: const EdgeInsets.all(13),
                decoration: OmniTheme.neonCardDecoration(
                  active: selected,
                  borderColor: selected
                      ? color
                      : OmniTheme.alpha(OmniTheme.slate700, 0.85),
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
                          color: selected ? color : OmniTheme.slate500,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                plan.tier.label,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                  color: selected ? color : Colors.white,
                                ),
                              ),
                              Text(
                                isCurrent
                                    ? '${plan.badgeLabel} • Plano atual (renovar)'
                                    : plan.badgeLabel,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: OmniTheme.slate400,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            OmniPillBadge(
                              text: '${plan.visibilityMultiplierLabel} alcance',
                              color: color,
                              fontSize: 9,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'R\$ ${plan.tier.priceBrl.toStringAsFixed(2)}',
                              style: OmniTheme.monoStyle(
                                fontSize: 14,
                                color: color,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...plan.perks.map(
                      (perk) => Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              size: 13,
                              color: color,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                perk,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: OmniTheme.slate300,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 6),

        // Cupom de desconto
        TextField(
          controller: _couponCtrl,
          onChanged: (_) => setState(() {}),
          style: OmniTheme.monoStyle(
            fontSize: 12.5,
            color: OmniTheme.neonCyan,
          ),
          decoration: const InputDecoration(
            labelText: 'Cupom de Desconto (NEXUS10, VITRINE15 ou MATRIZ10)',
            prefixIcon: Icon(Icons.local_offer_outlined, size: 18),
          ),
        ),
        const SizedBox(height: 12),

        // Forma de pagamento
        const Text(
          'Forma de Pagamento',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _PayMethodCard(
                label: 'PIX Instantâneo',
                subtitle: 'QR / Copia e Cola',
                icon: Icons.qr_code_2_rounded,
                selected: _paymentMethod == 'PIX',
                accent: OmniTheme.neonEmerald,
                onTap: () => setState(() => _paymentMethod = 'PIX'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PayMethodCard(
                label: 'Checkout Pro',
                subtitle: 'Cartão / Saldo',
                icon: Icons.credit_card_rounded,
                selected: _paymentMethod == 'CHECKOUT_PRO',
                accent: OmniTheme.neonCyan,
                onTap: () => setState(() => _paymentMethod = 'CHECKOUT_PRO'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Resumo de preço
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: OmniTheme.slate900,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: OmniTheme.slate700),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total do Plano ${_selectedTier.label}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    '${_selectedTier.durationDays} dias de privilégios pagos',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: OmniTheme.slate400,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (hasDiscount)
                    Text(
                      'R\$ ${_selectedTier.priceBrl.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: OmniTheme.slate400,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                  Text(
                    'R\$ ${discountedPrice.toStringAsFixed(2)}',
                    style: OmniTheme.monoStyle(
                      fontSize: 18,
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
  }

  Widget _buildPaymentStep(
    ClassifiedListing currentListing,
    ClassifiedsBoostOrder order,
  ) {
    final accent = _boostPlanColor(order.tier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(
            borderColor: accent,
            radius: 16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OmniPillBadge(
                    text: order.tier.label,
                    color: accent,
                    icon: Icons.bolt_rounded,
                  ),
                  Text(
                    '${order.durationDays} dias',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: OmniTheme.slate300,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Pedido #${order.id}',
                style: OmniTheme.monoStyle(
                  fontSize: 11,
                  color: OmniTheme.slate400,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'R\$ ${order.amountBrl.toStringAsFixed(2)}',
                style: OmniTheme.monoStyle(
                  fontSize: 24,
                  color: OmniTheme.neonEmerald,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                order.couponCode.isNotEmpty
                    ? 'Cupom aplicado: ${order.couponCode} • Método: ${order.paymentMethod}'
                    : 'Método: ${order.paymentMethod}',
                style: const TextStyle(
                  fontSize: 11,
                  color: OmniTheme.slate400,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (order.pixCopyPaste.isNotEmpty) ...[
          const Text(
            'PIX Copia e Cola',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: OmniTheme.neonCyan,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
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
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: order.pixCopyPaste),
                );
                if (mounted) setState(() => _copiedPix = true);
              },
              icon: Icon(
                _copiedPix ? Icons.check_rounded : Icons.copy_rounded,
                size: 16,
                color: _copiedPix ? OmniTheme.neonEmerald : OmniTheme.neonCyan,
              ),
              label: Text(
                _copiedPix ? 'Código PIX Copiado!' : 'Copiar Código PIX',
                style: TextStyle(
                  color:
                      _copiedPix ? OmniTheme.neonEmerald : OmniTheme.neonCyan,
                ),
              ),
            ),
          ),
        ],
        if (order.checkoutUrl.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: order.checkoutUrl),
                );
                if (mounted) setState(() => _copiedCheckoutUrl = true);
              },
              icon: Icon(
                _copiedCheckoutUrl
                    ? Icons.check_rounded
                    : Icons.link_rounded,
                size: 16,
              ),
              label: Text(
                _copiedCheckoutUrl
                    ? 'Link de Checkout Copiado!'
                    : 'Copiar Link Checkout Pro',
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: OmniTheme.alpha(OmniTheme.sky400, 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: OmniTheme.alpha(OmniTheme.sky400, 0.45)),
          ),
          child: Text(
            'Após concluir o pagamento de "${currentListing.title}", toque em "Já Paguei • Ativar Plano" abaixo para liberar imediatamente todos os privilégios do plano ${order.tier.label}.',
            style: const TextStyle(fontSize: 11.5, color: OmniTheme.slate200),
          ),
        ),
      ],
    );
  }

  Widget _buildSuccessStep(
    ClassifiedListing currentListing,
    ClassifiedsBoostOrder order,
  ) {
    final color = _boostPlanColor(order.tier);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: OmniTheme.neonCardDecoration(
        borderColor: OmniTheme.neonEmerald,
        radius: 18,
      ),
      child: Column(
        children: [
          const Icon(
            Icons.verified_rounded,
            size: 52,
            color: OmniTheme.neonEmerald,
          ),
          const SizedBox(height: 10),
          Text(
            '${order.tier.label} Ativado!',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            currentListing.title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              OmniPillBadge(
                text: 'R\$ ${order.amountBrl.toStringAsFixed(2)}',
                color: OmniTheme.neonEmerald,
              ),
              OmniPillBadge(
                text: '${order.durationDays} dias',
                color: color,
              ),
              if (order.expiresAtIso.isNotEmpty)
                OmniPillBadge(
                  text: 'Até ${_formatIsoBr(order.expiresAtIso)}',
                  color: OmniTheme.neonCyan,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _feedback ??
                'Seu classificado agora possui privilégios de anúncio pago e aparece com destaque prioritário no feed e nas buscas.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5, color: OmniTheme.slate300),
          ),
        ],
      ),
    );
  }
}

class _PayMethodCard extends StatelessWidget {
  final String label;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _PayMethodCard({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? OmniTheme.alpha(accent, 0.16) : OmniTheme.slate900,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: selected ? accent : OmniTheme.slate700),
        ),
        child: Row(
          children: [
            Icon(icon, color: selected ? accent : OmniTheme.slate400, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      color: selected ? accent : Colors.white,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: OmniTheme.slate400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
