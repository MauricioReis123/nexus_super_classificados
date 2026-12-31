import '../matriz_module_contract.dart';

class SatelliteTle {
  final String noradId;
  final String name;
  final String line1;
  final String line2;

  const SatelliteTle({
    required this.noradId,
    required this.name,
    required this.line1,
    required this.line2,
  });
}

class OrbitalPosition {
  final String noradId;
  final String name;
  final double latitude;
  final double longitude;
  final double altitudeKm;
  final double velocityKmS;
  final double azimuthDeg;
  final double elevationDeg;
  final bool isVisible;
  final DateTime timestampUtc;

  const OrbitalPosition({
    required this.noradId,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.altitudeKm,
    required this.velocityKmS,
    required this.azimuthDeg,
    required this.elevationDeg,
    required this.isVisible,
    required this.timestampUtc,
  });
}

class SatellitePassPrediction {
  final String satelliteName;
  final DateTime aosUtc; // Acquisition of Signal
  final DateTime maxElevationUtc;
  final DateTime losUtc; // Loss of Signal
  final double maxElevationDeg;

  const SatellitePassPrediction({
    required this.satelliteName,
    required this.aosUtc,
    required this.maxElevationUtc,
    required this.losUtc,
    required this.maxElevationDeg,
  });
}

enum CelestialObjectKind {
  star,
  planet,
  sun,
  moon,
  deepSky,
}

class CelestialBodyPosition {
  final String id;
  final String name;
  final CelestialObjectKind kind;
  final String constellation;
  final double rightAscensionHours;
  final double declinationDeg;
  final double azimuthDeg;
  final double elevationDeg;
  final double magnitude;
  final bool isAboveHorizon;

  const CelestialBodyPosition({
    required this.id,
    required this.name,
    required this.kind,
    this.constellation = '',
    required this.rightAscensionHours,
    required this.declinationDeg,
    required this.azimuthDeg,
    required this.elevationDeg,
    this.magnitude = 1.0,
    required this.isAboveHorizon,
  });
}

class MoonPhaseSnapshot {
  final String phaseName;
  final double illuminationPercent;
  final double ageDays;
  final bool eclipseWindowPossible;

  const MoonPhaseSnapshot({
    required this.phaseName,
    required this.illuminationPercent,
    required this.ageDays,
    this.eclipseWindowPossible = false,
  });
}

class SolarWeatherSnapshot {
  final double kpIndex; // 0..9
  final String geomagneticScale; // G0..G5
  final double solarWindKmS;
  final int activeSunspotsCount;
  final String alertSummary;
  final DateTime fetchedAtUtc;

  const SolarWeatherSnapshot({
    required this.kpIndex,
    required this.geomagneticScale,
    required this.solarWindKmS,
    this.activeSunspotsCount = 0,
    required this.alertSummary,
    required this.fetchedAtUtc,
  });
}

class NasaMediaItem {
  final String sourceApi; // apod | neo | mars_rover | epic | donki
  final String title;
  final String description;
  final String imageUrl;
  final String date;
  final Map<String, dynamic> extra;

  const NasaMediaItem({
    required this.sourceApi,
    required this.title,
    required this.description,
    this.imageUrl = '',
    required this.date,
    this.extra = const {},
  });
}

abstract class AerospaceSpaceContract extends MatrizCoreModuleContract {
  double get observerLat;
  double get observerLng;
  double get observerAltitudeMeters;
  double get deviceCompassHeadingDeg;
  List<OrbitalPosition> get trackedSatellites;
  List<CelestialBodyPosition> get celestialSkyObjects;
  MoonPhaseSnapshot get currentMoonPhase;
  SolarWeatherSnapshot get currentSolarWeather;
  List<NasaMediaItem> get nasaFeed;

  void setObserverLocation(double lat, double lng, {double altitudeMeters = 0});
  void updateCompassHeading(double headingDeg);

  OrbitalPosition propagateTleAtTime(SatelliteTle tle, DateTime utcTime);
  List<SatellitePassPrediction> predictVisiblePasses(
    SatelliteTle tle, {
    int hoursAhead = 24,
    double minElevationDeg = 10.0,
  });
  void refreshSkyMap({DateTime? utcTime});

  Future<OrbitalPosition?> fetchLiveIssPosition();
  Future<List<SatelliteTle>> fetchCelestrakGroup({String group = 'stations'});
  Future<NasaMediaItem?> fetchNasaApod();
  Future<List<NasaMediaItem>> fetchNasaNearEarthObjects();
  Future<List<NasaMediaItem>> fetchNasaMarsRoverLatest({String rover = 'curiosity'});
  Future<List<NasaMediaItem>> fetchNasaEpicEarth();
  Future<List<NasaMediaItem>> fetchNasaDonkiSpaceWeather();
  Future<SolarWeatherSnapshot> fetchNoaaSolarWeather();
}
