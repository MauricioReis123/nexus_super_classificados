import '../matriz_module_contract.dart';

class GeoPoint2D {
  final double lat;
  final double lng;
  final String label;

  const GeoPoint2D({
    required this.lat,
    required this.lng,
    this.label = '',
  });

  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lng': lng,
        if (label.isNotEmpty) 'label': label,
      };
}

class GeofenceZone {
  final String zoneId;
  final String name;
  final GeoPoint2D center;
  final double radiusMeters;
  final List<GeoPoint2D> polygonVertices; // se vazio, usa círculo (center + radius)
  final double rateMultiplier;
  final bool active;

  const GeofenceZone({
    required this.zoneId,
    required this.name,
    required this.center,
    this.radiusMeters = 300,
    this.polygonVertices = const [],
    this.rateMultiplier = 1.0,
    this.active = true,
  });

  bool get isPolygon => polygonVertices.length >= 3;
}

class GeofenceTransitionEvent {
  final String zoneId;
  final String zoneName;
  final bool entered; // true = entrou, false = saiu
  final GeoPoint2D point;
  final DateTime occurredAt;

  const GeofenceTransitionEvent({
    required this.zoneId,
    required this.zoneName,
    required this.entered,
    required this.point,
    required this.occurredAt,
  });
}

class MultiStopRouteResult {
  final List<GeoPoint2D> orderedStops;
  final double totalDistanceKm;
  final double estimatedDurationMinutes;
  final String source; // osrm_public | haversine_fallback

  const MultiStopRouteResult({
    required this.orderedStops,
    required this.totalDistanceKm,
    required this.estimatedDurationMinutes,
    required this.source,
  });
}

class FreightQuoteRequest {
  final double distanceKm;
  final double weightKg;
  final double volumeM3;
  final GeoPoint2D? destinationPoint;
  final DateTime? scheduledAt;

  const FreightQuoteRequest({
    required this.distanceKm,
    this.weightKg = 0,
    this.volumeM3 = 0,
    this.destinationPoint,
    this.scheduledAt,
  });
}

class FreightQuoteResult {
  final double baseFee;
  final double distanceFee;
  final double weightAndVolumeFee;
  final double zoneMultiplier;
  final double peakMultiplier;
  final double totalAmount;
  final String appliedZoneName;

  const FreightQuoteResult({
    required this.baseFee,
    required this.distanceFee,
    required this.weightAndVolumeFee,
    required this.zoneMultiplier,
    required this.peakMultiplier,
    required this.totalAmount,
    this.appliedZoneName = '',
  });

  Map<String, dynamic> toJson() => {
        'base_fee': baseFee,
        'distance_fee': distanceFee,
        'weight_volume_fee': weightAndVolumeFee,
        'zone_multiplier': zoneMultiplier,
        'peak_multiplier': peakMultiplier,
        'total_amount': totalAmount,
        'applied_zone': appliedZoneName,
      };
}

abstract class GeoLogisticsContract implements MatrizCoreModuleContract {
  Future<bool> startBackgroundTracking({int distanceFilterMeters = 15});
  Future<void> stopBackgroundTracking();
  bool get isBackgroundTrackingActive;

  void registerZone(GeofenceZone zone);
  void removeZone(String zoneId);
  List<GeofenceZone> get zones;
  bool isPointInsideZone(GeoPoint2D point, GeofenceZone zone);
  List<GeofenceZone> evaluateZonesAt(GeoPoint2D point);
  Stream<GeofenceTransitionEvent> get geofenceTransitions;

  Future<MultiStopRouteResult> calculateMultiStopRoute(List<GeoPoint2D> stops);
  FreightQuoteResult calculateDynamicFreight(FreightQuoteRequest request);
  Future<List<Map<String, dynamic>>> autocompleteAddress(String query);
  Future<Map<String, dynamic>?> lookupCep(String cep);
}
