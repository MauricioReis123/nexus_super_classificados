import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../models/classifieds_models.dart';
import '../providers/nexus_classifieds_provider.dart';
import '../services/classifieds_creative_adapters_service.dart';
import '../services/classifieds_weather_service.dart';
import '../services/pdf_service.dart';
import '../services/sound_service.dart';
import 'classifieds_boost_listing_modal.dart';

Future<void> showListingDetailSheet(
  BuildContext context,
  ClassifiedListing listing,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.92,
      child: ClassifiedsListingDetailSheet(listing: listing),
    ),
  );
}

Color categoryAccentColor(ClassifiedCategory cat) {
  switch (cat) {
    case ClassifiedCategory.produtos:
      return OmniTheme.neonCyan;
    case ClassifiedCategory.servicos:
      return OmniTheme.neonTeal;
    case ClassifiedCategory.veiculos:
      return OmniTheme.amber400;
    case ClassifiedCategory.imoveis:
      return OmniTheme.neonEmerald;
    case ClassifiedCategory.vagasOportunidades:
      return OmniTheme.neonRose;
  }
}

Color boostAccentColor(BoostTier tier) {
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

/// Modal Completo de Detalhes do Anúncio — Nexus Super Classificados
class ClassifiedsListingDetailSheet extends StatefulWidget {
  final ClassifiedListing listing;
  const ClassifiedsListingDetailSheet({super.key, required this.listing});

  @override
  State<ClassifiedsListingDetailSheet> createState() =>
      _ClassifiedsListingDetailSheetState();
}

class _ClassifiedsListingDetailSheetState
    extends State<ClassifiedsListingDetailSheet> {
  final AudioPlayer _demoPlayer = AudioPlayer();
  bool _playingDemo = false;
  double? _estimatedFreightBrl;
  double? _freightDistanceKm;
  double _weatherMult = 1.0;
  bool _loadingFreight = false;
  String? _localFeedback;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _computeFreightQuote();
    });
  }

  @override
  void dispose() {
    _demoPlayer.dispose();
    super.dispose();
  }

  Future<void> _computeFreightQuote() async {
    if (!widget.listing.location.deliveryAvailable) return;
    setState(() => _loadingFreight = true);
    try {
      final nx = context.read<NexusClassifiedsProvider>();
      final coord = nx.locationService.currentLocation;
      final bLat = coord.latitude != 0 ? coord.latitude : -23.5505;
      final bLng = coord.longitude != 0 ? coord.longitude : -46.6333;
      final quote = await nx.creativeAdapters.estimateDeliveryFreight(
        listing: widget.listing,
        buyerLat: bLat,
        buyerLng: bLng,
      );
      if (mounted) {
        setState(() {
          _estimatedFreightBrl = quote.freightBrl;
          _freightDistanceKm = quote.distanceKm;
          _weatherMult = quote.weatherMultiplier;
        });
      }
    } finally {
      if (mounted) setState(() => _loadingFreight = false);
    }
  }

  Future<void> _playMusicOrJingleDemo() async {
    final creative = context.read<ClassifiedsCreativeAdaptersService>();
    if (_playingDemo) {
      await _demoPlayer.stop();
      if (mounted) setState(() => _playingDemo = false);
      return;
    }
    setState(() => _playingDemo = true);
    try {
      final demo = await creative.generateInstrumentOrJingleDemo(
        title: widget.listing.title,
        customAbc: widget.listing.musicSheetAbc,
      );
      if (demo.wavPath.isNotEmpty && File(demo.wavPath).existsSync()) {
        await _demoPlayer.play(DeviceFileSource(demo.wavPath));
        _demoPlayer.onPlayerComplete.first.then((_) {
          if (mounted) setState(() => _playingDemo = false);
        });
      } else {
        await OmniSoundService.playSuccess();
        if (mounted) {
          setState(() {
            _playingDemo = false;
            _localFeedback = 'Partitura ABC sintetizada (${demo.durationMs}ms).';
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _playingDemo = false);
    }
  }

  Future<void> _openOfferDialog(
    BuildContext context,
    NexusClassifiedsProvider nx,
  ) async {
    final offerCtrl = TextEditingController(
      text: (widget.listing.priceBrl * 0.92).toStringAsFixed(2),
    );
    final msgCtrl = TextEditingController(
      text: 'Tenho interesse real no item. Aceita esta proposta?',
    );

    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OmniTheme.slate950,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: OmniTheme.alpha(OmniTheme.neonCyan, 0.5)),
        ),
        title: const Text(
          'Enviar Proposta & Abrir Negociação',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: offerCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: OmniTheme.monoStyle(fontSize: 18, color: OmniTheme.neonCyan),
              decoration:
                  const InputDecoration(labelText: 'Valor da Proposta (R\$)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: msgCtrl,
              maxLines: 3,
              style: const TextStyle(color: Colors.white, fontSize: 12.5),
              decoration: const InputDecoration(labelText: 'Mensagem ao anunciante'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              final thread =
                  await nx.openOrCreateNegotiationThread(widget.listing);
              final val =
                  double.tryParse(offerCtrl.text.replaceAll(',', '.'));
              await nx.sendNegotiationMessage(
                threadId: thread.id,
                text: msgCtrl.text.trim(),
                offeredPriceBrl: val,
              );
              if (ctx.mounted) Navigator.of(ctx).pop(true);
            },
            icon: const Icon(Icons.send_rounded, size: 16),
            label: const Text('Enviar Proposta'),
          ),
        ],
      ),
    );

    offerCtrl.dispose();
    msgCtrl.dispose();

    if (sent == true && context.mounted) {
      Navigator.of(context).pop();
      nx.setActiveTab(ClassifiedsMainTab.negociacoes);
    }
  }

  Future<void> _openScheduleVisitDialog(
    BuildContext context,
    NexusClassifiedsProvider nx,
  ) async {
    VisitScheduleType selectedType =
        widget.listing.category == ClassifiedCategory.veiculos
            ? VisitScheduleType.testDrive
            : widget.listing.category == ClassifiedCategory.imoveis
                ? VisitScheduleType.visitaPresencial
                : VisitScheduleType.entregaCombinada;
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    TimeOfDay selectedTime = const TimeOfDay(hour: 14, minute: 30);
    final notesCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          backgroundColor: OmniTheme.slate950,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: OmniTheme.alpha(OmniTheme.neonEmerald, 0.5)),
          ),
          title: const Text(
            'Agendar Visita / Test-Drive / Vistoria',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<VisitScheduleType>(
                  value: selectedType,
                  isExpanded: true,
                  dropdownColor: OmniTheme.slate900,
                  decoration: const InputDecoration(labelText: 'Modalidade'),
                  items: VisitScheduleType.values
                      .map((t) => DropdownMenuItem(
                            value: t,
                            child: Text(t.label,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5)),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModal(() => selectedType = v);
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: selectedDate,
                            firstDate: DateTime.now(),
                            lastDate:
                                DateTime.now().add(const Duration(days: 60)),
                          );
                          if (picked != null) {
                            setModal(() => selectedDate = picked);
                          }
                        },
                        icon: const Icon(Icons.calendar_today_rounded, size: 15),
                        label: Text(
                          '${selectedDate.day.toString().padLeft(2, '0')}/${selectedDate.month.toString().padLeft(2, '0')}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: selectedTime,
                          );
                          if (picked != null) {
                            setModal(() => selectedTime = picked);
                          }
                        },
                        icon: const Icon(Icons.schedule_rounded, size: 15),
                        label: Text(
                          '${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: const InputDecoration(
                    labelText: 'Ponto de encontro / Observações',
                    hintText: 'Ex: Portaria principal, shopping ou vistoria ao vivo',
                  ),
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
                final dt = DateTime(
                  selectedDate.year,
                  selectedDate.month,
                  selectedDate.day,
                  selectedTime.hour,
                  selectedTime.minute,
                );
                final res = await nx.scheduleVisitForListing(
                  listing: widget.listing,
                  type: selectedType,
                  scheduledAt: dt,
                  notes: notesCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) {
                  setState(() => _localFeedback = res.message);
                }
              },
              child: const Text('Confirmar Horário'),
            ),
          ],
        ),
      ),
    );
    notesCtrl.dispose();
  }

  Future<void> _openReportDialog(
    BuildContext context,
    NexusClassifiedsProvider nx,
  ) async {
    const reasons = [
      'Suspeita de golpe / pagamento fora do app',
      'Produto proibido ou falsificado',
      'Preço divergente ou anúncio duplicado',
      'Endereço ou informações falsas',
    ];
    String chosen = reasons.first;
    final descCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          backgroundColor: OmniTheme.slate950,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: OmniTheme.alpha(OmniTheme.neonRose, 0.55)),
          ),
          title: const Text(
            'Denunciar Anúncio (Moderação Antifraude)',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: chosen,
                isExpanded: true,
                dropdownColor: OmniTheme.slate900,
                items: reasons
                    .map((r) => DropdownMenuItem(
                          value: r,
                          child: Text(r,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12)),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModal(() => chosen = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                style: const TextStyle(color: Colors.white, fontSize: 12),
                decoration:
                    const InputDecoration(labelText: 'Detalhes da ocorrência'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: OmniTheme.neonRose,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                await nx.submitModerationReport(
                  listingId: widget.listing.id,
                  reasonCode: chosen,
                  description: descCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (mounted) {
                  setState(() => _localFeedback =
                      'Denúncia enviada à auditoria antifraude.');
                }
              },
              child: const Text('Enviar Denúncia'),
            ),
          ],
        ),
      ),
    );
    descCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nx = context.watch<NexusClassifiedsProvider>();
    final weather = context.watch<ClassifiedsWeatherService>();
    final pdfSvc = context.read<PdfService>();
    final listing =
        nx.latestListingById(widget.listing.id) ?? widget.listing;
    final isOwner = listing.sellerId == nx.currentActorId;
    final catColor = categoryAccentColor(listing.category);
    final boostColor = boostAccentColor(listing.boostTier);
    final isFav = nx.isListingFavorited(listing.id);
    final distKm = nx.distanceKmToListing(listing);
    final weatherTip = weather.specificAdvisoryForListing(listing);
    final weatherScore = weather.scoreListingForCurrentWeather(listing);

    return Container(
      decoration: BoxDecoration(
        color: OmniTheme.bgDark,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: OmniTheme.alpha(catColor, 0.5)),
      ),
      child: Column(
        children: [
          // Handle + Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
            child: Row(
              children: [
                OmniPillBadge(text: listing.category.label, color: catColor),
                const SizedBox(width: 6),
                if (listing.isBoosted)
                  OmniPillBadge(
                    text: listing.boostTier.label,
                    color: boostColor,
                    icon: Icons.bolt_rounded,
                  ),
                const Spacer(),
                IconButton(
                  tooltip: 'Favoritar',
                  onPressed: () => nx.toggleFavoriteListing(listing),
                  icon: Icon(
                    isFav ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                    color: isFav ? OmniTheme.amber400 : OmniTheme.slate300,
                  ),
                ),
                IconButton(
                  tooltip: 'Denunciar',
                  onPressed: () => _openReportDialog(context, nx),
                  icon: const Icon(Icons.flag_outlined,
                      color: OmniTheme.neonRose, size: 20),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: OmniTheme.slate300),
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              children: [
                // Galeria / Thumbnail visual
                Container(
                  height: 158,
                  width: double.infinity,
                  decoration: OmniTheme.neonCardDecoration(
                    borderColor: OmniTheme.alpha(catColor, 0.45),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: listing.photos.isNotEmpty &&
                          File(listing.photos.first).existsSync()
                      ? Image.file(
                          File(listing.photos.first),
                          fit: BoxFit.cover,
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    OmniTheme.alpha(catColor, 0.20),
                                    OmniTheme.slate950,
                                  ],
                                ),
                              ),
                            ),
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    listing.category ==
                                            ClassifiedCategory.veiculos
                                        ? Icons.directions_car_rounded
                                        : listing.category ==
                                                ClassifiedCategory.imoveis
                                            ? Icons.apartment_rounded
                                            : listing.category ==
                                                    ClassifiedCategory.servicos
                                                ? Icons.handyman_rounded
                                                : listing.category ==
                                                        ClassifiedCategory
                                                            .vagasOportunidades
                                                    ? Icons.work_rounded
                                                    : Icons.inventory_2_rounded,
                                    size: 52,
                                    color: catColor,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    listing.subcategory,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: catColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Positioned(
                              bottom: 10,
                              left: 12,
                              child: OmniPillBadge(
                                text: listing.condition.label,
                                color: Colors.white,
                              ),
                            ),
                            Positioned(
                              bottom: 10,
                              right: 12,
                              child: OmniPillBadge(
                                text: '${distKm.toStringAsFixed(1)} km',
                                color: OmniTheme.neonCyan,
                                icon: Icons.location_on_rounded,
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 12),

                if (_localFeedback != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: OmniTheme.alpha(OmniTheme.neonEmerald, 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: OmniTheme.neonEmerald),
                    ),
                    child: Text(
                      _localFeedback!,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: OmniTheme.neonEmerald,
                      ),
                    ),
                  ),
                ],

                // Título & Preço
                Text(
                  listing.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      listing.priceBrl > 0
                          ? 'R\$ ${listing.priceBrl.toStringAsFixed(2)}'
                          : 'A combinar',
                      style: OmniTheme.monoStyle(
                        fontSize: 22,
                        color: OmniTheme.neonEmerald,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (listing.negotiable)
                      const OmniPillBadge(
                          text: 'Negociável', color: OmniTheme.neonCyan),
                    if (listing.acceptsTrade) ...[
                      const SizedBox(width: 6),
                      const OmniPillBadge(
                          text: 'Aceita Troca', color: OmniTheme.amber400),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '${listing.location.neighborhood.isNotEmpty ? '${listing.location.neighborhood}, ' : ''}${listing.location.city}-${listing.location.stateCode} • ${listing.viewsCount} views • ${listing.favoritesCount} favoritos',
                  style: const TextStyle(fontSize: 11.5, color: OmniTheme.slate400),
                ),
                const SizedBox(height: 12),

                if (isOwner) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: OmniTheme.neonCardDecoration(
                      borderColor: OmniTheme.alpha(
                        listing.isBoosted ? boostColor : OmniTheme.amber400,
                        0.65,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.rocket_launch_rounded,
                          color: listing.isBoosted
                              ? boostColor
                              : OmniTheme.amber400,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                listing.isBoosted
                                    ? 'Plano Ativo: ${listing.boostTier.label}'
                                    : 'Anúncio Gratuito • Impulsione Agora!',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  color: listing.isBoosted
                                      ? boostColor
                                      : OmniTheme.amber400,
                                ),
                              ),
                              Text(
                                listing.isBoosted
                                    ? 'Faça upgrade ou renove para manter destaque máximo.'
                                    : 'Escolha um plano pago e ganhe até 25x mais alcance.',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: OmniTheme.slate300,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: listing.isBoosted
                                ? boostColor
                                : OmniTheme.amber400,
                            foregroundColor: const Color(0xFF05080F),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 8,
                            ),
                          ),
                          onPressed: () async {
                            final upgraded =
                                await showBoostListingSheet(context, listing);
                            if (upgraded == true && mounted) {
                              setState(() => _localFeedback =
                                  'Classificado impulsionado com sucesso!');
                            }
                          },
                          child: Text(
                            listing.isBoosted ? 'Upgrade' : 'Impulsionar',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Anunciante Card
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: OmniTheme.neonCardDecoration(),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: OmniTheme.alpha(catColor, 0.18),
                        child: Text(
                          listing.sellerName.isNotEmpty
                              ? listing.sellerName[0].toUpperCase()
                              : 'N',
                          style: TextStyle(
                            color: catColor,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    listing.sellerName,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                if (listing.sellerVerified) ...[
                                  const SizedBox(width: 5),
                                  const Icon(Icons.verified_rounded,
                                      size: 15, color: OmniTheme.neonEmerald),
                                ],
                              ],
                            ),
                            Text(
                              '★ ${listing.sellerRating.toStringAsFixed(1)} • Verificação KYC & Escrow Nexus',
                              style: const TextStyle(
                                  fontSize: 11, color: OmniTheme.slate400),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Ligar Viva-Voz WebRTC',
                        onPressed: () async {
                          final thread =
                              await nx.openOrCreateNegotiationThread(listing);
                          await nx.startNegotiationVoiceCall(
                            thread: thread,
                            peerTargetLabel: listing.sellerName,
                          );
                        },
                        style: IconButton.styleFrom(
                          backgroundColor:
                              OmniTheme.alpha(OmniTheme.neonEmerald, 0.16),
                          side: const BorderSide(color: OmniTheme.neonEmerald),
                        ),
                        icon: const Icon(Icons.call_rounded,
                            color: OmniTheme.neonEmerald, size: 19),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Descrição completa
                const Text(
                  'Descrição do Anúncio',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: OmniTheme.neonCyan,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  listing.description,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: OmniTheme.slate200,
                  ),
                ),
                const SizedBox(height: 12),

                // Ficha Técnica Dinâmica da Categoria
                if (listing.dynamicSpecs.isNotEmpty) ...[
                  const Text(
                    'Especificações Técnicas',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: OmniTheme.neonCyan,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: listing.dynamicSpecs.entries.map((entry) {
                      final label = entry.key.replaceAll('_', ' ').toUpperCase();
                      final val = entry.value is bool
                          ? (entry.value == true ? 'Sim' : 'Não')
                          : entry.value.toString();
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: OmniTheme.slate900,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: OmniTheme.slate800),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(label,
                                style: const TextStyle(
                                    fontSize: 9, color: OmniTheme.slate400)),
                            Text(
                              val,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                ],

                // Demonstração Musical / Áudio Sintetizado (Estúdio Musical adaptado)
                if (listing.musicSheetAbc.isNotEmpty ||
                    listing.subcategory.toLowerCase().contains('music')) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: OmniTheme.neonCardDecoration(
                      borderColor: OmniTheme.alpha(OmniTheme.sky400, 0.55),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.music_note_rounded,
                                color: OmniTheme.sky400, size: 18),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Estúdio Sonoro & Partitura ABC',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  color: OmniTheme.sky400,
                                ),
                              ),
                            ),
                            ElevatedButton.icon(
                              onPressed: _playMusicOrJingleDemo,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: OmniTheme.sky400,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                              ),
                              icon: Icon(
                                _playingDemo
                                    ? Icons.stop_rounded
                                    : Icons.play_arrow_rounded,
                                size: 16,
                              ),
                              label: Text(_playingDemo ? 'Parar' : 'Ouvir Demo'),
                            ),
                          ],
                        ),
                        if (listing.musicSheetAbc.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            listing.musicSheetAbc,
                            style: OmniTheme.monoStyle(
                              fontSize: 10.5,
                              color: OmniTheme.slate300,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Inteligência Meteorológica & Logística Integrada
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: OmniTheme.neonCardDecoration(
                    borderColor: OmniTheme.alpha(OmniTheme.amber400, 0.45),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.wb_cloudy_rounded,
                              size: 16, color: OmniTheme.amber400),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Boletim Climático para Negócio (${weatherScore.toStringAsFixed(0)}% ideal)',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: OmniTheme.amber400,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        weatherTip,
                        style: const TextStyle(
                            fontSize: 11.5, color: OmniTheme.slate300),
                      ),
                      if (listing.location.deliveryAvailable) ...[
                        const Divider(color: OmniTheme.slate800, height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _loadingFreight
                                  ? 'Calculando frete local...'
                                  : 'Frete estimado (${(_freightDistanceKm ?? distKm).toStringAsFixed(1)} km • fator ${_weatherMult.toStringAsFixed(2)}x):',
                              style: const TextStyle(
                                  fontSize: 11, color: OmniTheme.slate300),
                            ),
                            Text(
                              _estimatedFreightBrl != null
                                  ? 'R\$ ${_estimatedFreightBrl!.toStringAsFixed(2)}'
                                  : '--',
                              style: OmniTheme.monoStyle(
                                fontSize: 13,
                                color: OmniTheme.neonCyan,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Hardware, Impressão QR & PDF do Anúncio
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        final job = await nx.creativeAdapters
                            .printListingQrPlaqueOrShippingLabel(
                          listing: listing,
                          mode: 'qr_plaque',
                        );
                        setState(() => _localFeedback =
                            'Placa QR enviada para impressão (${job.status}).');
                      },
                      icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                      label: const Text('Imprimir Placa QR'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final doc =
                            await pdfSvc.generateListingSheetPdf(listing);
                        setState(() => _localFeedback = doc != null
                            ? 'Ficha PDF "${doc.title}" gerada!'
                            : 'Não foi possível gerar o PDF.');
                      },
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                      label: const Text('Ficha PDF'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(
                            text: listing.qrDeepLink.isNotEmpty
                                ? listing.qrDeepLink
                                : 'nexusclassificados://anuncio/${listing.id}'));
                        setState(() => _localFeedback =
                            'Link QR direto copiado!');
                      },
                      icon: const Icon(Icons.share_rounded, size: 16),
                      label: const Text('Copiar Link QR'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Barra de Ações Principais Fixa
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            decoration: const BoxDecoration(
              color: OmniTheme.slate950,
              border: Border(top: BorderSide(color: OmniTheme.slate800)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openScheduleVisitDialog(context, nx),
                      icon: const Icon(Icons.event_available_rounded, size: 17),
                      label: const Text('Agendar'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: isOwner
                        ? ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: listing.isBoosted
                                  ? boostColor
                                  : OmniTheme.amber400,
                              foregroundColor: const Color(0xFF05080F),
                            ),
                            onPressed: () async {
                              final upgraded = await showBoostListingSheet(
                                  context, listing);
                              if (upgraded == true && mounted) {
                                setState(() => _localFeedback =
                                    'Classificado impulsionado com sucesso!');
                              }
                            },
                            icon: const Icon(Icons.rocket_launch_rounded,
                                size: 17),
                            label: Text(
                              listing.isBoosted
                                  ? 'Upgrade / Renovar Plano'
                                  : 'Impulsionar Classificado',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w900),
                            ),
                          )
                        : ElevatedButton.icon(
                            onPressed: () => _openOfferDialog(context, nx),
                            icon: const Icon(Icons.forum_rounded, size: 17),
                            label: const Text('Negociar / Proposta'),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
