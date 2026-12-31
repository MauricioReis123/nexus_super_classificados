import '../../../config/matriz_plugavel_config.dart';

class GeoLogisticsConfig {
  final bool enabled;
  final double defaultGeofenceRadiusMeters;
  final double baseFreightFee;
  final double perKmRate;
  final double perKgRate;
  final double peakHoursMultiplier;
  final List<int> peakHours; // Ex.: [11, 12, 18, 19, 20]
  final int trackingIntervalSeconds;

  const GeoLogisticsConfig({
    this.enabled = true,
    this.defaultGeofenceRadiusMeters = 250,
    this.baseFreightFee = 6.0,
    this.perKmRate = 2.2,
    this.perKgRate = 0.5,
    this.peakHoursMultiplier = 1.25,
    this.peakHours = const [11, 12, 18, 19, 20],
    this.trackingIntervalSeconds = 15,
  });

  factory GeoLogisticsConfig.fromMatriz(MatrizPlugavelConfig matriz) {
    final enabled = matriz.isEnabled(
      'geo_logistics_module',
      fallback: matriz.isEnabled(
        'geo_gps_tracking',
        fallback: matriz.isEnabled('geo_autocomplete_geofence', fallback: true),
      ),
    );

    String cred(String key, {String fallback = ''}) {
      final p = matriz.credential('geo_logistics_module', key);
      if (p.isNotEmpty) return p;
      return matriz.credential(
        'geo_autocomplete_geofence',
        key,
        fallback: fallback,
      );
    }

    final parsedPeak = cred('peak_hours', fallback: '11,12,18,19,20')
        .split(',')
        .map((e) => int.tryParse(e.trim()))
        .whereType<int>()
        .toList();

    return GeoLogisticsConfig(
      enabled: enabled,
      defaultGeofenceRadiusMeters:
          double.tryParse(cred('default_geofence_radius_meters', fallback: '250')) ??
              250.0,
      baseFreightFee:
          double.tryParse(cred('base_freight_fee', fallback: '6.0')) ?? 6.0,
      perKmRate: double.tryParse(cred('per_km_rate', fallback: '2.2')) ?? 2.2,
      perKgRate: double.tryParse(cred('per_kg_rate', fallback: '0.5')) ?? 0.5,
      peakHoursMultiplier:
          double.tryParse(cred('peak_hours_multiplier', fallback: '1.25')) ??
              1.25,
      peakHours: parsedPeak.isEmpty ? const [11, 12, 18, 19, 20] : parsedPeak,
      trackingIntervalSeconds:
          int.tryParse(cred('tracking_interval_seconds', fallback: '15')) ?? 15,
    );
  }
}
