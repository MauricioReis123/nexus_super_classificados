import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../core/modules/business_engines_module/business_engines_contract.dart';
import '../core/modules/business_engines_module/business_engines_service.dart';
import '../core/modules/fiscal_printer_module/fiscal_printer_service.dart';
import '../core/modules/geo_logistics_module/geo_logistics_contract.dart';
import '../core/modules/geo_logistics_module/geo_logistics_service.dart';
import '../core/modules/multimedia_music_studio_module/multimedia_music_studio_contract.dart';
import '../core/modules/multimedia_music_studio_module/multimedia_music_studio_service.dart';
import '../models/classifieds_models.dart';
import 'classifieds_weather_service.dart';
import 'inteligence_hardwares_service.dart';

/// Adaptadores Criativos Unificados para Recursos Especiais da Matriz no Contexto de Classificados:
/// 1) Estúdio Musical (`MultimediaMusicStudioService`) -> Demo sonora / partitura ABC para instrumentos musicais, jingles de lojas e toques de alerta
/// 2) Motores de Negócio (`BusinessEnginesService`) -> Agenda sem conflito para Visitas/Test-Drives/Vistorias + Lotes/Estoque + Cupons de Impulsionamento
/// 3) Logística (`GeoLogisticsService`) -> Cálculo de frete combinado entre anunciante e comprador multiplicado pelo impacto climático
/// 4) Hardwares & Impressão (`InteligenceHardwaresService` + `FiscalPrinterService`) -> Etiquetas de envio, Placa QR de Vitrine/Veículo e pesagem em balança
class ClassifiedsCreativeAdaptersService extends ChangeNotifier {
  final MultimediaMusicStudioService _musicStudio;
  final BusinessEnginesService _businessEngines;
  final GeoLogisticsService _geoLogistics;
  final InteligenceHardwaresService _hardwares;
  final FiscalPrinterService _fiscalPrinter;
  final ClassifiedsWeatherService _weather;

  ClassifiedsCreativeAdaptersService({
    required MultimediaMusicStudioService musicStudio,
    required BusinessEnginesService businessEngines,
    required GeoLogisticsService geoLogistics,
    required InteligenceHardwaresService hardwares,
    required FiscalPrinterService fiscalPrinter,
    required ClassifiedsWeatherService weather,
  })  : _musicStudio = musicStudio,
        _businessEngines = businessEngines,
        _geoLogistics = geoLogistics,
        _hardwares = hardwares,
        _fiscalPrinter = fiscalPrinter,
        _weather = weather;

  /// Gera demonstração sonora sintética / partitura ABC para anúncios de instrumentos musicais ou jingles de vitrine.
  Future<({String abcNotation, String wavPath, int durationMs})>
      generateInstrumentOrJingleDemo({
    required String title,
    String customAbc = '',
    int bpm = 112,
  }) async {
    final abc = customAbc.trim().isNotEmpty
        ? customAbc.trim()
        : 'X:1\nT:$title\nM:4/4\nL:1/8\nK:C\nC2 E2 G2 c2 | B2 G2 E2 D2 | C4 z4 |';

    _musicStudio.importFromAbc(abc);
    _musicStudio.setTempoBpm(bpm);
    final wavBytes = _musicStudio.synthesizeMultitrackWavBytes();
    String wavPath = '';
    try {
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/nexus_demo_${DateTime.now().millisecondsSinceEpoch}.wav',
      );
      await file.writeAsBytes(wavBytes, flush: true);
      wavPath = file.path;
    } catch (_) {}
    final totalBeats = _musicStudio.activeScore.notes.fold<double>(
      0.0,
      (sum, n) => sum + n.duration.beats,
    );
    final safeBpm = bpm.clamp(40, 240);
    final durationMs = ((totalBeats * 60000.0) / safeBpm).round();
    return (
      abcNotation: abc,
      wavPath: wavPath,
      durationMs: durationMs,
    );
  }

  /// Agenda visita, test-drive ou vistoria técnica validando conflito real de horários e condição climática local.
  Future<({bool accepted, String message, VisitInspectionSchedule? schedule})>
      bookClassifiedsVisit({
    required ClassifiedListing listing,
    required String buyerId,
    required VisitScheduleType visitType,
    required DateTime startAt,
    String addressOverride = '',
    String notes = '',
  }) async {
    final endAt = startAt.add(const Duration(minutes: 45));
    final slot = AppointmentSlot(
      appointmentId: 'vis_${DateTime.now().millisecondsSinceEpoch}',
      title: '${visitType.label}: ${listing.title}',
      resourceId: 'seller_${listing.sellerId}',
      customerName: buyerId,
      startAt: startAt,
      endAt: endAt,
      status: AppointmentStatus.scheduled,
    );

    final booked = await _businessEngines.scheduleAppointment(slot);
    if (booked == null) {
      return (
        accepted: false,
        message: 'Horário indisponível na agenda do anunciante (${listing.sellerName}). Escolha outro horário.',
        schedule: null,
      );
    }

    final weatherHint = _weather.specificAdvisoryForListing(listing);
    final visit = VisitInspectionSchedule(
      id: slot.appointmentId,
      listingId: listing.id,
      listingTitle: listing.title,
      sellerId: listing.sellerId,
      buyerId: buyerId,
      scheduleType: visitType,
      status: VisitScheduleStatus.confirmada,
      scheduledAtIso: startAt.toIso8601String(),
      address: addressOverride.trim().isNotEmpty
          ? addressOverride.trim()
          : '${listing.location.neighborhood.isNotEmpty ? '${listing.location.neighborhood}, ' : ''}${listing.location.city}-${listing.location.stateCode}',
      lat: listing.location.lat,
      lng: listing.location.lng,
      notes: notes,
      weatherConditionSummary: weatherHint,
    );
    notifyListeners();
    return (
      accepted: true,
      message: 'Agendamento confirmado com alerta climático integrado.',
      schedule: visit,
    );
  }

  /// Calcula frete combinado ou entrega local usando `GeoLogisticsService` + peso de balança + multiplicador climático.
  Future<({double distanceKm, double freightBrl, double weatherMultiplier})>
      estimateDeliveryFreight({
    required ClassifiedListing listing,
    required double buyerLat,
    required double buyerLng,
    double? measuredScaleWeightKg,
  }) async {
    final distKm = _geoLogistics.haversineMeters(
          GeoPoint2D(lat: listing.location.lat, lng: listing.location.lng),
          GeoPoint2D(lat: buyerLat, lng: buyerLng),
        ) /
        1000.0;
    final weight = measuredScaleWeightKg ?? listing.weightKg;
    final quote = _geoLogistics.calculateDynamicFreight(
      FreightQuoteRequest(
        distanceKm: distKm,
        weightKg: weight,
        destinationPoint: GeoPoint2D(lat: buyerLat, lng: buyerLng),
      ),
    );
    final weatherMult = _weather.currentAdvisory?.logisticsImpactMultiplier ?? 1.0;
    final total = ((quote.totalAmount * weatherMult) * 100).roundToDouble() / 100.0;
    return (
      distanceKm: distKm,
      freightBrl: total,
      weatherMultiplier: weatherMult,
    );
  }

  /// Lê peso líquido atual da balança serial/Bluetooth/USB conectada para cálculo de despacho.
  double readCurrentPackageWeightKg({double? simulatedKg}) {
    return _hardwares.readScaleNetWeightKg(rawSensorWeightKg: simulatedKg);
  }

  /// Aplica cupom em impulsionamento de anúncio ou compra direta via BusinessEngines.
  double calculateDiscountedBoostPrice({
    required BoostTier tier,
    String? couponCode,
  }) {
    return _businessEngines.applyCouponAndCalculatePrice(
      basePrice: tier.priceBrl,
      couponCode: couponCode,
    );
  }

  /// Registra lote/SKU de lojista no motor de estoque e dá baixa automática em venda confirmada.
  void registerAndBindStockBatch(ListingStockBatch batch) {
    _businessEngines.upsertInventoryItem(
      InventoryItem(
        sku: batch.skuCode,
        name: '${batch.batchLabel} (${batch.listingId})',
        unit: 'un',
        quantityOnHand: batch.quantityAvailable.toDouble(),
        minThreshold: 1.0,
        unitCost: batch.unitCostBrl,
      ),
    );
  }

  bool deductListingStock(String skuOrListingId, {double qty = 1.0}) {
    return _businessEngines.deductStockByBom(skuOrListingId, quantitySold: qty);
  }

  /// Imprime Placa QR de Vitrine / Para-brisa / Etiqueta de Envio na impressora térmica ou spooler A4.
  Future<PrintJobRecord> printListingQrPlaqueOrShippingLabel({
    required ClassifiedListing listing,
    required String mode, // 'qr_plaque' | 'shipping_label'
    String recipientName = '',
    String recipientAddress = '',
    double? confirmedWeightKg,
  }) async {
    final deepLink = listing.qrDeepLink.isNotEmpty
        ? listing.qrDeepLink
        : 'nexusclassificados://anuncio/${listing.id}';

    final weight = confirmedWeightKg ?? listing.weightKg;
    final lines = <String>[
      '========================================',
      '       NEXUS SUPER CLASSIFICADOS        ',
      mode == 'shipping_label'
          ? '       ETIQUETA DE ENVIO / DESPACHO     '
          : '     PLACA QR DE ANUNCIO / VITRINE      ',
      '========================================',
      'ANUNCIO: ${listing.title}',
      'CATEGORIA: ${listing.category.label} / ${listing.subcategory}',
      'VALOR: R\$ ${listing.priceBrl.toStringAsFixed(2)}',
      'ANUNCIANTE: ${listing.sellerName}',
      'LOCAL: ${listing.location.city}-${listing.location.stateCode}',
      if (mode == 'shipping_label') ...[
        '----------------------------------------',
        'DESTINATARIO: ${recipientName.isNotEmpty ? recipientName : "Retirada Combinada"}',
        if (recipientAddress.isNotEmpty) 'ENDERECO: $recipientAddress',
        'PESO AFERIDO: ${weight.toStringAsFixed(2)} kg',
        'DIMENSOES: ${listing.dimensionsCm} cm',
      ],
      '----------------------------------------',
      'ESCANEIE NO APP NEXUS:',
      deepLink,
      'COD: ${listing.id}',
      '========================================',
    ];

    final payloadText = lines.join('\n');
    final devices = _hardwares.allCatalogDevices;
    final preferredPrinter = devices.isNotEmpty ? devices.first : null;

    return _hardwares.sendToPrint(
      title: mode == 'shipping_label'
          ? 'Etiqueta Nexus ${listing.id}'
          : 'Placa QR ${listing.id}',
      contentTextOrEscPos: payloadText,
      targetDevice: preferredPrinter,
      tenantOrUserId: listing.sellerId,
      htmlPrintFallback: true,
    );
  }

  /// Gera texto ESC/POS ou HTML formatado pronto para visualização prévia no app.
  String buildQrPlaquePreviewHtml(ClassifiedListing listing) {
    final safeTitle = const HtmlEscape().convert(listing.title);
    final safeSeller = const HtmlEscape().convert(listing.sellerName);
    final safeCity = const HtmlEscape().convert('${listing.location.city}-${listing.location.stateCode}');
    final link = listing.qrDeepLink.isNotEmpty
        ? listing.qrDeepLink
        : 'nexusclassificados://anuncio/${listing.id}';
    return '''
<html><body style="font-family:monospace;background:#0F141C;color:#F8FAFC;padding:20px;">
<div style="border:2px solid #00FFCC;padding:16px;border-radius:12px;">
  <h2 style="color:#00FFCC;margin:0 0 8px 0;">NEXUS SUPER CLASSIFICADOS</h2>
  <p style="font-size:16px;font-weight:bold;margin:4px 0;">$safeTitle</p>
  <p style="color:#FFB800;font-size:18px;font-weight:bold;">R\$ ${listing.priceBrl.toStringAsFixed(2)}</p>
  <p>Anunciante: $safeSeller • $safeCity</p>
  <p style="font-size:12px;color:#94A3B8;">Link direto QR: $link</p>
</div>
</body></html>
''';
  }

  Future<bool> systemPrintQrPlaque(ClassifiedListing listing) {
    return _fiscalPrinter.printViaAndroidPrintManager(
      'Nexus Placa QR - ${listing.title}',
      buildQrPlaquePreviewHtml(listing),
    );
  }
}
