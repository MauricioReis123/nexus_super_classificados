import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'geo_logistics_config.dart';
import 'geo_logistics_contract.dart';

class GeoLogisticsService extends ChangeNotifier
    implements GeoLogisticsContract {
  static const String moduleId = 'geo_logistics_module';

  static const MatrizModuleDescriptor moduleDescriptor = MatrizModuleDescriptor(
    moduleId: moduleId,
    blockCode: 'E',
    category: MatrizCoreCategories.blockELogisticsSecurity,
    displayName: 'Geolocalização Avançada, Cercas Virtuais & Logística (Bloco E)',
    description:
        'Rastreamento GPS contínuo em segundo plano, cercas virtuais circulares e poligonais (ray-casting), rotas multi-paradas OSRM, cálculo de frete dinâmico e autocompletar de CEP/endereços.',
    requiredCapabilities: [
      'gps_background',
      'polygon_geofencing',
      'multi_stop_routing',
      'dynamic_freight',
      'cep_autocomplete',
    ],
    defaultCredentialsSchema: {
      'default_geofence_radius_meters': '250',
      'base_freight_fee': '6.0',
      'per_km_rate': '2.2',
      'per_kg_rate': '0.5',
      'peak_hours_multiplier': '1.25',
      'peak_hours': '11,12,18,19,20',
      'tracking_interval_seconds': '15',
    },
  );

  GeoLogisticsConfig _config = const GeoLogisticsConfig();
  bool _initialized = false;
  bool _trackingActive = false;
  StreamSubscription<Position>? _bgSub;
  GeoPoint2D? _lastTrackedPoint;

  final Map<String, GeofenceZone> _zones = {};
  final Set<String> _currentlyInsideZoneIds = {};
  final StreamController<GeofenceTransitionEvent> _transitionCtrl =
      StreamController<GeofenceTransitionEvent>.broadcast();

  @override
  MatrizModuleDescriptor get descriptor => moduleDescriptor;

  @override
  bool get isEnabled => _config.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  bool get isBackgroundTrackingActive => _trackingActive;

  GeoPoint2D? get lastTrackedPoint => _lastTrackedPoint;

  @override
  List<GeofenceZone> get zones => List.unmodifiable(_zones.values);

  @override
  Stream<GeofenceTransitionEvent> get geofenceTransitions =>
      _transitionCtrl.stream;

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _config = GeoLogisticsConfig.fromMatriz(config);
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    await initialize(config);
    if (!isEnabled && _trackingActive) {
      await stopBackgroundTracking();
    }
  }

  @override
  Future<MatrizModuleHealth> checkHealth() async {
    return MatrizModuleHealth(
      moduleId: moduleId,
      enabled: isEnabled,
      initialized: _initialized,
      status: isEnabled ? 'ready' : 'disabled',
      message: isEnabled
          ? 'Logística & Geofencing prontos (${_zones.length} zonas, tracking=${_trackingActive ? "ON" : "OFF"}).'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'zones_count': _zones.length,
        'tracking_active': _trackingActive,
        'inside_zones': _currentlyInsideZoneIds.toList(),
      },
    );
  }

  @override
  Future<bool> startBackgroundTracking({int distanceFilterMeters = 15}) async {
    if (!isEnabled) return false;
    try {
      final serviceOn = await Geolocator.isLocationServiceEnabled();
      if (!serviceOn) return false;
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return false;
      }

      await _bgSub?.cancel();
      _bgSub = Geolocator.getPositionStream(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: distanceFilterMeters.clamp(5, 250),
        ),
      ).listen((pos) {
        final pt = GeoPoint2D(lat: pos.latitude, lng: pos.longitude);
        _lastTrackedPoint = pt;
        evaluateZonesAt(pt);
        notifyListeners();
      }, onError: (_) {});

      _trackingActive = true;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> stopBackgroundTracking() async {
    await _bgSub?.cancel();
    _bgSub = null;
    _trackingActive = false;
    notifyListeners();
  }

  @override
  void registerZone(GeofenceZone zone) {
    _zones[zone.zoneId] = zone;
    if (_lastTrackedPoint != null) {
      evaluateZonesAt(_lastTrackedPoint!);
    }
    notifyListeners();
  }

  @override
  void removeZone(String zoneId) {
    _zones.remove(zoneId);
    _currentlyInsideZoneIds.remove(zoneId);
    notifyListeners();
  }

  double haversineMeters(GeoPoint2D a, GeoPoint2D b) {
    const earthRadius = 6371000.0;
    final dLat = (b.lat - a.lat) * math.pi / 180.0;
    final dLng = (b.lng - a.lng) * math.pi / 180.0;
    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(a.lat * math.pi / 180.0) *
            math.cos(b.lat * math.pi / 180.0) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * earthRadius * math.atan2(math.sqrt(h), math.sqrt(1 - h));
  }

  /// Algoritmo Ray-Casting para detecção exata em polígonos arbitrários.
  bool _pointInPolygon(GeoPoint2D p, List<GeoPoint2D> poly) {
    var inside = false;
    for (int i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      final xi = poly[i].lat;
      final yi = poly[i].lng;
      final xj = poly[j].lat;
      final yj = poly[j].lng;
      final intersect = ((yi > p.lng) != (yj > p.lng)) &&
          (p.lat < (xj - xi) * (p.lng - yi) / ((yj - yi) == 0 ? 1e-12 : (yj - yi)) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }

  @override
  bool isPointInsideZone(GeoPoint2D point, GeofenceZone zone) {
    if (!zone.active) return false;
    if (zone.isPolygon) {
      return _pointInPolygon(point, zone.polygonVertices);
    }
    final radius =
        zone.radiusMeters > 0 ? zone.radiusMeters : _config.defaultGeofenceRadiusMeters;
    return haversineMeters(point, zone.center) <= radius;
  }

  @override
  List<GeofenceZone> evaluateZonesAt(GeoPoint2D point) {
    final matching = <GeofenceZone>[];
    for (final zone in _zones.values) {
      final insideNow = isPointInsideZone(point, zone);
      final wasInside = _currentlyInsideZoneIds.contains(zone.zoneId);
      if (insideNow) {
        matching.add(zone);
        if (!wasInside) {
          _currentlyInsideZoneIds.add(zone.zoneId);
          _transitionCtrl.add(
            GeofenceTransitionEvent(
              zoneId: zone.zoneId,
              zoneName: zone.name,
              entered: true,
              point: point,
              occurredAt: DateTime.now(),
            ),
          );
        }
      } else if (wasInside) {
        _currentlyInsideZoneIds.remove(zone.zoneId);
        _transitionCtrl.add(
          GeofenceTransitionEvent(
            zoneId: zone.zoneId,
            zoneName: zone.name,
            entered: false,
            point: point,
            occurredAt: DateTime.now(),
          ),
        );
      }
    }
    return matching;
  }

  @override
  Future<MultiStopRouteResult> calculateMultiStopRoute(
    List<GeoPoint2D> stops,
  ) async {
    if (!isEnabled || stops.length < 2) {
      return MultiStopRouteResult(
        orderedStops: stops,
        totalDistanceKm: 0,
        estimatedDurationMinutes: 0,
        source: 'empty',
      );
    }

    // Otimização Nearest-Neighbor mantendo o ponto inicial
    final remaining = List<GeoPoint2D>.from(stops.skip(1));
    final ordered = <GeoPoint2D>[stops.first];
    while (remaining.isNotEmpty) {
      final current = ordered.last;
      remaining.sort(
        (a, b) =>
            haversineMeters(current, a).compareTo(haversineMeters(current, b)),
      );
      ordered.add(remaining.removeAt(0));
    }

    // Consulta rota real via OSRM gratuito
    try {
      final coords = ordered.map((p) => '${p.lng},${p.lat}').join(';');
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/$coords?overview=false',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final routes = decoded['routes'];
        if (routes is List && routes.isNotEmpty) {
          final first = routes.first as Map;
          final distKm = ((first['distance'] as num?)?.toDouble() ?? 0) / 1000.0;
          final durMin = ((first['duration'] as num?)?.toDouble() ?? 0) / 60.0;
          return MultiStopRouteResult(
            orderedStops: ordered,
            totalDistanceKm: distKm,
            estimatedDurationMinutes: durMin,
            source: 'osrm_public',
          );
        }
      }
    } catch (_) {}

    // Fallback Haversine
    double totalMeters = 0;
    for (int i = 0; i < ordered.length - 1; i++) {
      totalMeters += haversineMeters(ordered[i], ordered[i + 1]);
    }
    final distKm = totalMeters / 1000.0;
    return MultiStopRouteResult(
      orderedStops: ordered,
      totalDistanceKm: distKm,
      estimatedDurationMinutes: (distKm / 32.0) * 60.0,
      source: 'haversine_fallback',
    );
  }

  @override
  FreightQuoteResult calculateDynamicFreight(FreightQuoteRequest request) {
    final base = _config.baseFreightFee;
    final distFee = math.max(0, request.distanceKm) * _config.perKmRate;
    final weightFee = math.max(0, request.weightKg) * _config.perKgRate +
        math.max(0, request.volumeM3) * 10.0;

    double zoneMult = 1.0;
    String zoneName = '';
    if (request.destinationPoint != null) {
      for (final z in _zones.values) {
        if (isPointInsideZone(request.destinationPoint!, z)) {
          if (z.rateMultiplier > zoneMult) {
            zoneMult = z.rateMultiplier;
            zoneName = z.name;
          }
        }
      }
    }

    final refTime = request.scheduledAt ?? DateTime.now();
    final isPeak = _config.peakHours.contains(refTime.hour);
    final peakMult = isPeak ? _config.peakHoursMultiplier : 1.0;

    final rawTotal = (base + distFee + weightFee) * zoneMult * peakMult;
    final total = double.parse(rawTotal.toStringAsFixed(2));

    return FreightQuoteResult(
      baseFee: base,
      distanceFee: double.parse(distFee.toStringAsFixed(2)),
      weightAndVolumeFee: double.parse(weightFee.toStringAsFixed(2)),
      zoneMultiplier: zoneMult,
      peakMultiplier: peakMult,
      totalAmount: total,
      appliedZoneName: zoneName,
    );
  }

  @override
  Future<List<Map<String, dynamic>>> autocompleteAddress(String query) async {
    final clean = query.trim();
    if (!isEnabled || clean.length < 3) return const [];
    final uri = Uri.parse(
      'https://photon.komoot.io/api/?q=${Uri.encodeQueryComponent(clean)}&limit=6',
    );
    try {
      final res = await http.get(uri).timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return const [];
      final decoded = jsonDecode(res.body);
      final features = decoded['features'];
      if (features is! List) return const [];
      return features.whereType<Map>().map((f) {
        final props = (f['properties'] as Map?) ?? {};
        final coords = ((f['geometry'] as Map?)?['coordinates'] as List?) ?? [];
        return {
          'label':
              '${props['name'] ?? ''} ${props['street'] ?? ''} ${props['city'] ?? ''}'
                  .trim(),
          'postcode': (props['postcode'] ?? '').toString(),
          'lat': coords.length >= 2 ? (coords[1] as num).toDouble() : 0.0,
          'lng': coords.length >= 2 ? (coords[0] as num).toDouble() : 0.0,
        };
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<Map<String, dynamic>?> lookupCep(String cep) async {
    final digits = cep.replaceAll(RegExp(r'\D'), '');
    if (digits.length != 8) return null;
    try {
      final res = await http
          .get(Uri.parse('https://viacep.com.br/ws/$digits/json/'))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map && decoded['erro'] != true) {
          return Map<String, dynamic>.from(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<void> dispose() async {
    await stopBackgroundTracking();
    await _transitionCtrl.close();
    super.dispose();
  }
}
