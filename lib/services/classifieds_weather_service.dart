import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/modules/aerospace_space_module/aerospace_space_service.dart';
import '../models/classifieds_models.dart';
import 'location_service.dart';

/// Motor de Meteorologia, Estação Sazonal & Clima Solar Adaptado para Classificados.
/// Une `AerospaceSpaceService` (Bloco H: índice solar Kp NOAA, fase lunar, elevação solar)
/// com telemetria meteorológica real Open-Meteo (sem chave obrigatória) para gerar
/// recomendações práticas para Test-Drives, Vistorias de Imóveis, Produtos Sazonais e Fretes.
class ClassifiedsWeatherService extends ChangeNotifier {
  final AerospaceSpaceService _aerospace;
  final OmniLocationService _location;

  WeatherSeasonalAdvisory? _currentAdvisory;
  bool _loading = false;
  DateTime? _lastFetchedAt;

  ClassifiedsWeatherService({
    required AerospaceSpaceService aerospace,
    required OmniLocationService location,
  })  : _aerospace = aerospace,
        _location = location {
    _currentAdvisory = _buildFallbackAdvisory(
      city: 'São Paulo',
      stateCode: 'SP',
      kpIndex: _aerospace.currentSolarWeather.kpIndex,
    );
  }

  WeatherSeasonalAdvisory? get currentAdvisory => _currentAdvisory;
  bool get loading => _loading;
  DateTime? get lastFetchedAt => _lastFetchedAt;

  Future<WeatherSeasonalAdvisory> refreshAdvisory({
    String? cityOverride,
    String? stateOverride,
    double? latOverride,
    double? lngOverride,
  }) async {
    _loading = true;
    notifyListeners();

    final coord = _location.currentLocation;
    final lat = latOverride ?? (coord.latitude != 0 ? coord.latitude : -23.5505);
    final lng = lngOverride ?? (coord.longitude != 0 ? coord.longitude : -46.6333);
    final revAddr = _location.lastReverseGeocodedAddress;
    final revCity = (revAddr?.city ?? '').trim();
    final revState = (revAddr?.state ?? '').trim();
    final city = (cityOverride?.trim().isNotEmpty ?? false)
        ? cityOverride!.trim()
        : (revCity.isNotEmpty ? revCity : 'São Paulo');
    final state = (stateOverride?.trim().isNotEmpty ?? false)
        ? stateOverride!.trim()
        : (revState.isNotEmpty ? revState : 'SP');

    try {
      _aerospace.setObserverLocation(lat, lng);
      await _aerospace.fetchNoaaSolarWeather();
    } catch (_) {}
    final kp = _aerospace.currentSolarWeather.kpIndex;

    double tempC = 25.0;
    int humidity = 58;
    int weatherCode = 0;

    try {
      final url = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=${lat.toStringAsFixed(4)}'
        '&longitude=${lng.toStringAsFixed(4)}'
        '&current=temperature_2m,relative_humidity_2m,weather_code'
        '&timezone=auto',
      );
      final resp = await http.get(url).timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map && decoded['current'] is Map) {
          final current = Map<String, dynamic>.from(decoded['current'] as Map);
          tempC = (current['temperature_2m'] as num?)?.toDouble() ?? tempC;
          humidity = (current['relative_humidity_2m'] as num?)?.toInt() ?? humidity;
          weatherCode = (current['weather_code'] as num?)?.toInt() ?? weatherCode;
        }
      }
    } catch (_) {
      // Preserva estimativa determinística caso offline
    }

    _currentAdvisory = _buildAdvisoryFromTelemetry(
      city: city,
      stateCode: state,
      tempC: tempC,
      humidityPct: humidity,
      wmoCode: weatherCode,
      kpIndex: kp,
    );
    _lastFetchedAt = DateTime.now();
    _loading = false;
    notifyListeners();
    return _currentAdvisory!;
  }

  WeatherSeasonalAdvisory _buildAdvisoryFromTelemetry({
    required String city,
    required String stateCode,
    required double tempC,
    required int humidityPct,
    required int wmoCode,
    required double kpIndex,
  }) {
    final isRainy = wmoCode >= 51;
    final isStorm = wmoCode >= 80;
    final isHot = tempC >= 29.0;
    final isCold = tempC <= 16.0;
    final highSolarKp = kpIndex >= 5.0;

    final conditionCode = isStorm
        ? 'storm'
        : isRainy
            ? 'rain'
            : isHot
                ? 'hot_sunny'
                : isCold
                    ? 'cool'
                    : 'clear';

    final conditionLabel = isStorm
        ? 'Chuva forte / Risco de granizo'
        : isRainy
            ? 'Chuva leve a moderada'
            : isHot
                ? 'Calor intenso e sol aberto'
                : isCold
                    ? 'Clima frio / ameno'
                    : 'Tempo firme e ideal';

    final isOutdoorSafe = !isStorm;

    final headline = isStorm
        ? 'Alerta climático em $city: prefira videochamadas WebRTC ou locais cobertos para visitas.'
        : isRainy
            ? 'Chuva em $city (${tempC.toStringAsFixed(0)}°C): ideal para testar vedação de imóveis e freios.'
            : isHot
                ? 'Calor de ${tempC.toStringAsFixed(0)}°C em $city: alta procura por climatização, piscinas e lazer.'
                : 'Condições excelentes (${tempC.toStringAsFixed(0)}°C) em $city para visitas presenciais e entregas.';

    final vehicleAlert = isStorm
        ? 'Evite test-drives em vias abertas; solicite vistoria em garagem coberta e cheque pneus/palhetas.'
        : isRainy
            ? 'Clima ótimo para avaliar faróis, vedação de portas, desembaçador e aderência na pista molhada.'
            : 'Visibilidade limpa para checar pintura, funilaria sob luz solar e desempenho em rodagem.';

    final realEstateAlert = isRainy || isStorm
        ? 'Chuva ativa favorece inspeção real de telhados, calhas, infiltrações e drenagem da rua.'
        : 'Incidência solar atual permite avaliar ventilação cruzada e face norte/leste dos cômodos.';

    final outdoorProductAlert = highSolarKp
        ? 'Índice solar Kp ${kpIndex.toStringAsFixed(1)} elevado: atenção extra em testes de drones/GPS externos.'
        : isHot
            ? 'Clima quente impulsiona ar-condicionado, energia solar, camping e embarcações.'
            : isRainy
                ? 'Use embalagem impermeável no despacho e destaque capa/proteção contra umidade.'
                : 'Ótima janela para retirada presencial e testes ao ar livre.';

    final logisticsMult = isStorm
        ? 1.25
        : isRainy
            ? 1.12
            : 1.0;

    return WeatherSeasonalAdvisory(
      city: city,
      stateCode: stateCode,
      temperatureC: tempC,
      humidityPct: humidityPct,
      conditionCode: conditionCode,
      conditionLabel: conditionLabel,
      kpSolarIndex: kpIndex,
      isOutdoorSafe: isOutdoorSafe,
      advisoryHeadline: headline,
      vehicleAlert: vehicleAlert,
      realEstateAlert: realEstateAlert,
      outdoorProductAlert: outdoorProductAlert,
      logisticsImpactMultiplier: logisticsMult,
      generatedAtIso: DateTime.now().toIso8601String(),
    );
  }

  WeatherSeasonalAdvisory _buildFallbackAdvisory({
    required String city,
    required String stateCode,
    required double kpIndex,
  }) {
    return _buildAdvisoryFromTelemetry(
      city: city,
      stateCode: stateCode,
      tempC: 25.0,
      humidityPct: 58,
      wmoCode: 1,
      kpIndex: kpIndex,
    );
  }

  /// Calcula afinidade climática/sazonal de um anúncio (0..100) para ranking inteligente no Feed.
  double scoreListingForCurrentWeather(ClassifiedListing listing) {
    final adv = _currentAdvisory;
    if (adv == null) return 85.0;
    final text = '${listing.title} ${listing.description} ${listing.subcategory}'.toLowerCase();

    double score = 80.0;
    if (adv.conditionCode == 'hot_sunny') {
      if (text.contains('ar condicionado') ||
          text.contains('solar') ||
          text.contains('piscina') ||
          text.contains('chácara') ||
          text.contains('chacara') ||
          text.contains('moto') ||
          text.contains('camping')) {
        score = 98.0;
      }
    } else if (adv.conditionCode == 'rain' || adv.conditionCode == 'storm') {
      if (text.contains('imperme') ||
          text.contains('cobertura') ||
          text.contains('suv') ||
          text.contains('4x4') ||
          text.contains('aquecedor') ||
          text.contains('fechado')) {
        score = 96.0;
      } else if (listing.category == ClassifiedCategory.imoveis) {
        score = 92.0;
      }
    } else if (adv.conditionCode == 'cool') {
      if (text.contains('aquecedor') ||
          text.contains('cafeteira') ||
          text.contains('jaqueta') ||
          text.contains('lareira')) {
        score = 97.0;
      }
    }
    return score.clamp(50.0, 100.0);
  }

  String specificAdvisoryForListing(ClassifiedListing listing) {
    final adv = _currentAdvisory;
    if (adv == null) return 'Clima estável para negociação e entrega.';
    switch (listing.category) {
      case ClassifiedCategory.veiculos:
        return adv.vehicleAlert;
      case ClassifiedCategory.imoveis:
        return adv.realEstateAlert;
      case ClassifiedCategory.produtos:
      case ClassifiedCategory.servicos:
      case ClassifiedCategory.vagasOportunidades:
        return adv.outdoorProductAlert;
    }
  }
}
