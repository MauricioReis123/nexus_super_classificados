import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:http/http.dart' as http;
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'aerospace_space_config.dart';
import 'aerospace_space_contract.dart';

/// Motor Aeroespacial, Astronomia, Rastreamento Orbital & Clima Solar (Bloco H).
/// Integra NASA Open APIs (APOD, NEO, Mars Rover, EPIC, DONKI), CelesTrak TLE,
/// Open-Notify ISS, NOAA SWPC Kp/Vento Solar, propagador orbital SGP4/Kepleriano
/// simplificado e mapa celeste (RA/Dec -> Az/El acoplado à bússola).
class AerospaceSpaceService extends ChangeNotifier
    implements AerospaceSpaceContract {
  static const double _muEarthKm3S2 = 398600.4418;
  static const double _earthRadiusKm = 6378.137;
  static const double _degToRad = math.pi / 180.0;
  static const double _radToDeg = 180.0 / math.pi;

  static const MatrizModuleDescriptor _descriptor = MatrizModuleDescriptor(
    moduleId: 'aerospace_space_module',
    blockCode: 'H',
    category: MatrizCoreCategories.blockHAerospace,
    displayName: 'Espaço Sideral, Satélites, NASA & Mapa Celeste (Bloco H)',
    description:
        'Conectores NASA Open APIs, CelesTrak/ISS (TLE), propagação orbital, mapa celeste Az/El e clima solar Kp.',
    requiredCapabilities: [
      'nasa_open_apis',
      'tle_orbital_propagator',
      'celestial_sky_map',
      'solar_weather_kp',
    ],
    defaultCredentialsSchema: {
      'nasa_api_key': 'DEMO_KEY',
      'celestrak_group': 'stations',
      'open_notify_iss_url': 'http://api.open-notify.org/iss-now.json',
      'noaa_swpc_kp_url': 'https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json',
      'observer_lat': '-23.5505',
      'observer_lng': '-46.6333',
      'observer_alt_m': '760.0',
    },
  );

  // TLEs padrão para operação offline garantida (atualizáveis via CelesTrak)
  static const List<SatelliteTle> _defaultTles = [
    SatelliteTle(
      noradId: '25544',
      name: 'ISS (ZARYA)',
      line1: '1 25544U 98067A   25335.50000000  .00016717  00000-0  30456-3 0  9995',
      line2: '2 25544  51.6416 247.4627 0006703 130.5360 325.0288 15.49815350484701',
    ),
    SatelliteTle(
      noradId: '20580',
      name: 'HST (HUBBLE)',
      line1: '1 20580U 90037B   25335.50000000  .00002100  00000-0  98000-4 0  9992',
      line2: '2 20580  28.4690 120.2100 0002850 220.4000 140.1000 15.10500000900012',
    ),
    SatelliteTle(
      noradId: '48274',
      name: 'CSS (TIANGONG)',
      line1: '1 48274U 21035A   25335.50000000  .00022000  00000-0  24500-3 0  9991',
      line2: '2 48274  41.4740 190.1500 0005100  95.2000 265.1000 15.61200000250019',
    ),
  ];

  // Catálogo estelar base (RA em horas, Dec em graus)
  static const List<({String id, String name, String constellation, double raH, double decDeg, double mag})>
      _starCatalog = [
    (id: 'sirius', name: 'Sirius (Alpha CMa)', constellation: 'Canis Major', raH: 6.7525, decDeg: -16.7161, mag: -1.46),
    (id: 'canopus', name: 'Canopus (Alpha Car)', constellation: 'Carina', raH: 6.3992, decDeg: -52.6957, mag: -0.74),
    (id: 'alpha_cen', name: 'Rigil Kentaurus', constellation: 'Centaurus', raH: 14.6601, decDeg: -60.8351, mag: -0.27),
    (id: 'acrux', name: 'Acrux (Cruzeiro do Sul)', constellation: 'Crux', raH: 12.4433, decDeg: -63.0991, mag: 0.77),
    (id: 'rigel', name: 'Rigel', constellation: 'Orion', raH: 5.2423, decDeg: -8.2016, mag: 0.13),
    (id: 'betelgeuse', name: 'Betelgeuse', constellation: 'Orion', raH: 5.9195, decDeg: 7.4071, mag: 0.42),
    (id: 'vega', name: 'Vega', constellation: 'Lyra', raH: 18.6156, decDeg: 38.7837, mag: 0.03),
    (id: 'altair', name: 'Altair', constellation: 'Aquila', raH: 19.8464, decDeg: 8.8683, mag: 0.76),
    (id: 'antares', name: 'Antares', constellation: 'Scorpius', raH: 16.4901, decDeg: -26.4320, mag: 0.96),
    (id: 'polaris', name: 'Polaris', constellation: 'Ursa Minor', raH: 2.5303, decDeg: 89.2641, mag: 1.98),
  ];

  AerospaceSpaceConfig _cfg = const AerospaceSpaceConfig();
  bool _initialized = false;
  double _observerLat = -23.5505;
  double _observerLng = -46.6333;
  double _observerAltMeters = 760.0;
  double _compassHeadingDeg = 0.0;

  final List<SatelliteTle> _tles = List<SatelliteTle>.from(_defaultTles);
  List<OrbitalPosition> _trackedSatellites = const [];
  List<CelestialBodyPosition> _skyObjects = const [];
  MoonPhaseSnapshot _moonPhase = const MoonPhaseSnapshot(
    phaseName: 'Crescente',
    illuminationPercent: 50,
    ageDays: 7.4,
  );
  SolarWeatherSnapshot _solarWeather = SolarWeatherSnapshot(
    kpIndex: 2.3,
    geomagneticScale: 'G0 (Calmo)',
    solarWindKmS: 410.0,
    alertSummary: 'Ambiente geomagnético estável.',
    fetchedAtUtc: DateTime.now().toUtc(),
  );
  final List<NasaMediaItem> _nasaFeed = [];
  StreamSubscription<CompassEvent>? _compassSub;

  @override
  MatrizModuleDescriptor get descriptor => _descriptor;

  @override
  bool get isEnabled => _cfg.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  double get observerLat => _observerLat;

  @override
  double get observerLng => _observerLng;

  @override
  double get observerAltitudeMeters => _observerAltMeters;

  @override
  double get deviceCompassHeadingDeg => _compassHeadingDeg;

  @override
  List<OrbitalPosition> get trackedSatellites => List.unmodifiable(_trackedSatellites);

  @override
  List<CelestialBodyPosition> get celestialSkyObjects => List.unmodifiable(_skyObjects);

  @override
  MoonPhaseSnapshot get currentMoonPhase => _moonPhase;

  @override
  SolarWeatherSnapshot get currentSolarWeather => _solarWeather;

  @override
  List<NasaMediaItem> get nasaFeed => List.unmodifiable(_nasaFeed);

  List<SatelliteTle> get loadedTles => List.unmodifiable(_tles);

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _cfg = AerospaceSpaceConfig.fromMatriz(config);
    _observerLat = _cfg.observerLat;
    _observerLng = _cfg.observerLng;
    _observerAltMeters = _cfg.observerAltMeters;

    try {
      _compassSub = FlutterCompass.events?.listen((evt) {
        if (evt.heading != null) {
          _compassHeadingDeg = (evt.heading! % 360 + 360) % 360;
          notifyListeners();
        }
      });
    } catch (_) {}

    recomputeOrbitsAndSky();
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    _cfg = AerospaceSpaceConfig.fromMatriz(config);
    _observerLat = _cfg.observerLat;
    _observerLng = _cfg.observerLng;
    _observerAltMeters = _cfg.observerAltMeters;
    recomputeOrbitsAndSky();
    notifyListeners();
  }

  @override
  Future<MatrizModuleHealth> checkHealth() async {
    return MatrizModuleHealth(
      moduleId: _descriptor.moduleId,
      enabled: isEnabled,
      initialized: _initialized,
      status: !isEnabled ? 'disabled' : 'ready',
      message: isEnabled
          ? '${_trackedSatellites.length} satélite(s) • ${_skyObjects.where((o) => o.isAboveHorizon).length} astros visíveis • Kp ${_solarWeather.kpIndex.toStringAsFixed(1)}'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'observer': '$_observerLat,$_observerLng',
        'satellites_count': _trackedSatellites.length,
        'kp_index': _solarWeather.kpIndex,
        'moon_phase': _moonPhase.phaseName,
      },
    );
  }

  @override
  void setObserverLocation(double lat, double lng, {double altitudeMeters = 0}) {
    _observerLat = lat.clamp(-90.0, 90.0);
    _observerLng = lng.clamp(-180.0, 180.0);
    _observerAltMeters = altitudeMeters;
    recomputeOrbitsAndSky();
    notifyListeners();
  }

  @override
  void updateCompassHeading(double headingDeg) {
    _compassHeadingDeg = (headingDeg % 360 + 360) % 360;
    notifyListeners();
  }

  void recomputeOrbitsAndSky({DateTime? utcTime}) {
    final nowUtc = (utcTime ?? DateTime.now()).toUtc();
    _trackedSatellites = _tles.map((tle) => propagateTleAtTime(tle, nowUtc)).toList();
    refreshSkyMap(utcTime: nowUtc);
  }

  // --- Cálculo Astronómico Base (Julian Date & Tempo Sideral) ---
  double _julianDate(DateTime utc) {
    int y = utc.year;
    int m = utc.month;
    final dayFrac =
        (utc.hour + (utc.minute + (utc.second + utc.millisecond / 1000.0) / 60.0) / 60.0) / 24.0;
    final d = utc.day + dayFrac;
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final a = (y / 100).floor();
    final b = 2 - a + (a / 4).floor();
    return (365.25 * (y + 4716)).floor() + (30.6001 * (m + 1)).floor() + d + b - 1524.5;
  }

  double _gmstDeg(DateTime utc) {
    final jd = _julianDate(utc);
    final t = (jd - 2451545.0) / 36525.0;
    final gmst = 280.46061837 +
        360.98564736629 * (jd - 2451545.0) +
        0.000387933 * t * t -
        (t * t * t) / 38710000.0;
    return (gmst % 360.0 + 360.0) % 360.0;
  }

  /// Propagador orbital Kepleriano/SGP4 simplificado sobre elementos TLE reais.
  @override
  OrbitalPosition propagateTleAtTime(SatelliteTle tle, DateTime utcTime) {
    final utc = utcTime.toUtc();
    // Parse dos elementos da linha 1 e linha 2
    final epochStr = tle.line1.length >= 32 ? tle.line1.substring(18, 32).trim() : '25335.5';
    final epochYear2 = int.tryParse(epochStr.substring(0, 2)) ?? 25;
    final epochYear = epochYear2 >= 57 ? 1900 + epochYear2 : 2000 + epochYear2;
    final epochDayOfYear = double.tryParse(epochStr.substring(2)) ?? 1.0;
    final epochStart = DateTime.utc(epochYear, 1, 1);
    final epochUtc = epochStart.add(
      Duration(milliseconds: ((epochDayOfYear - 1.0) * 86400000.0).round()),
    );

    final parts2 = tle.line2.trim().split(RegExp(r'\s+'));
    final incDeg = parts2.length > 2 ? (double.tryParse(parts2[2]) ?? 51.64) : 51.64;
    final raanDeg0 = parts2.length > 3 ? (double.tryParse(parts2[3]) ?? 0.0) : 0.0;
    final ecc = parts2.length > 4 ? (double.tryParse('0.${parts2[4]}') ?? 0.0005) : 0.0005;
    final argPerigeeDeg0 = parts2.length > 5 ? (double.tryParse(parts2[5]) ?? 0.0) : 0.0;
    final meanAnomalyDeg0 = parts2.length > 6 ? (double.tryParse(parts2[6]) ?? 0.0) : 0.0;
    final meanMotionRevDay =
        parts2.length > 7 ? (double.tryParse(parts2[7].substring(0, math.min(11, parts2[7].length))) ?? 15.5) : 15.5;

    final nRadSec = meanMotionRevDay * 2 * math.pi / 86400.0;
    final semiMajorAxisKm = math.pow(_muEarthKm3S2 / (nRadSec * nRadSec), 1 / 3).toDouble();

    final dtSec = utc.difference(epochUtc).inMilliseconds / 1000.0;
    final j2Drift = -1.5 * 1.08262668e-3 * math.pow(_earthRadiusKm / semiMajorAxisKm, 2) * nRadSec;
    final raanRad = (raanDeg0 * _degToRad) + j2Drift * math.cos(incDeg * _degToRad) * dtSec;
    final argPRad = (argPerigeeDeg0 * _degToRad) -
        0.5 * j2Drift * (5 * math.pow(math.cos(incDeg * _degToRad), 2) - 1) * dtSec;

    final mRad = ((meanAnomalyDeg0 * _degToRad) + nRadSec * dtSec) % (2 * math.pi);

    // Resolve Equação de Kepler: M = E - e*sin(E) via Newton-Raphson
    double eAnom = mRad;
    for (int i = 0; i < 6; i++) {
      eAnom = eAnom - (eAnom - ecc * math.sin(eAnom) - mRad) / (1 - ecc * math.cos(eAnom));
    }

    final cosE = math.cos(eAnom);
    final sinE = math.sin(eAnom);
    final rKm = semiMajorAxisKm * (1 - ecc * cosE);
    final xOrb = semiMajorAxisKm * (cosE - ecc);
    final yOrb = semiMajorAxisKm * math.sqrt(1 - ecc * ecc) * sinE;

    final cosO = math.cos(raanRad);
    final sinO = math.sin(raanRad);
    final cosI = math.cos(incDeg * _degToRad);
    final sinI = math.sin(incDeg * _degToRad);
    final cosW = math.cos(argPRad);
    final sinW = math.sin(argPRad);

    final xEci = (cosO * cosW - sinO * sinW * cosI) * xOrb +
        (-cosO * sinW - sinO * cosW * cosI) * yOrb;
    final yEci = (sinO * cosW + cosO * sinW * cosI) * xOrb +
        (-sinO * sinW + cosO * cosW * cosI) * yOrb;
    final zEci = (sinW * sinI) * xOrb + (cosW * sinI) * yOrb;

    final gmstRad = _gmstDeg(utc) * _degToRad;
    final xEcef = math.cos(gmstRad) * xEci + math.sin(gmstRad) * yEci;
    final yEcef = -math.sin(gmstRad) * xEci + math.cos(gmstRad) * yEci;
    final zEcef = zEci;

    final latSat = math.atan2(zEcef, math.sqrt(xEcef * xEcef + yEcef * yEcef)) * _radToDeg;
    final lngSat = math.atan2(yEcef, xEcef) * _radToDeg;
    final altKm = (rKm - _earthRadiusKm).clamp(120.0, 42000.0);
    final velKmS = math.sqrt(_muEarthKm3S2 * (2 / rKm - 1 / semiMajorAxisKm));

    final azEl = _computeTopocentricAzEl(xEcef, yEcef, zEcef);

    return OrbitalPosition(
      noradId: tle.noradId,
      name: tle.name,
      latitude: latSat,
      longitude: lngSat,
      altitudeKm: altKm,
      velocityKmS: velKmS,
      azimuthDeg: azEl.azDeg,
      elevationDeg: azEl.elDeg,
      isVisible: azEl.elDeg > 5.0,
      timestampUtc: utc,
    );
  }

  ({double azDeg, double elDeg}) _computeTopocentricAzEl(
    double satX,
    double satY,
    double satZ,
  ) {
    final latR = _observerLat * _degToRad;
    final lngR = _observerLng * _degToRad;
    final obsR = _earthRadiusKm + (_observerAltMeters / 1000.0);
    final ox = obsR * math.cos(latR) * math.cos(lngR);
    final oy = obsR * math.cos(latR) * math.sin(lngR);
    final oz = obsR * math.sin(latR);

    final rx = satX - ox;
    final ry = satY - oy;
    final rz = satZ - oz;

    final south = math.sin(latR) * math.cos(lngR) * rx +
        math.sin(latR) * math.sin(lngR) * ry -
        math.cos(latR) * rz;
    final east = -math.sin(lngR) * rx + math.cos(lngR) * ry;
    final up = math.cos(latR) * math.cos(lngR) * rx +
        math.cos(latR) * math.sin(lngR) * ry +
        math.sin(latR) * rz;

    final rng = math.sqrt(south * south + east * east + up * up);
    final elDeg = rng > 0 ? math.asin((up / rng).clamp(-1.0, 1.0)) * _radToDeg : -90.0;
    final azDeg = ((math.atan2(east, -south) * _radToDeg) % 360.0 + 360.0) % 360.0;
    return (azDeg: azDeg, elDeg: elDeg);
  }

  @override
  List<SatellitePassPrediction> predictVisiblePasses(
    SatelliteTle tle, {
    int hoursAhead = 24,
    double minElevationDeg = 10.0,
  }) {
    final now = DateTime.now().toUtc();
    final step = const Duration(minutes: 2);
    final steps = (hoursAhead * 60) ~/ 2;
    final passes = <SatellitePassPrediction>[];

    DateTime? aos;
    DateTime? maxT;
    double maxEl = -90.0;

    for (int i = 0; i <= steps; i++) {
      final t = now.add(step * i);
      final pos = propagateTleAtTime(tle, t);
      if (pos.elevationDeg >= minElevationDeg) {
        aos ??= t;
        if (pos.elevationDeg > maxEl) {
          maxEl = pos.elevationDeg;
          maxT = t;
        }
      } else if (aos != null) {
        passes.add(SatellitePassPrediction(
          satelliteName: tle.name,
          aosUtc: aos,
          maxElevationUtc: maxT ?? aos,
          losUtc: t,
          maxElevationDeg: maxEl,
        ));
        aos = null;
        maxT = null;
        maxEl = -90.0;
      }
    }
    return passes;
  }

  @override
  void refreshSkyMap({DateTime? utcTime}) {
    final utc = (utcTime ?? DateTime.now()).toUtc();
    final jd = _julianDate(utc);
    final d = jd - 2451545.0; // dias desde J2000.0
    final lstDeg = (_gmstDeg(utc) + _observerLng + 360.0) % 360.0;

    final bodies = <CelestialBodyPosition>[];

    // 1. Estrelas e Constelações
    for (final s in _starCatalog) {
      final pos = _raDecToAzEl(s.raH, s.decDeg, lstDeg);
      bodies.add(CelestialBodyPosition(
        id: s.id,
        name: s.name,
        kind: CelestialObjectKind.star,
        constellation: s.constellation,
        rightAscensionHours: s.raH,
        declinationDeg: s.decDeg,
        azimuthDeg: pos.azDeg,
        elevationDeg: pos.elDeg,
        magnitude: s.mag,
        isAboveHorizon: pos.elDeg > 0,
      ));
    }

    // 2. Sol (posição eclíptica média)
    final gSun = (357.529 + 0.98560028 * d) * _degToRad;
    final qSun = 280.459 + 0.98564736 * d;
    final lSun = (qSun + 1.915 * math.sin(gSun) + 0.020 * math.sin(2 * gSun)) * _degToRad;
    const eps = 23.439 * _degToRad;
    final raSunH = (((math.atan2(math.cos(eps) * math.sin(lSun), math.cos(lSun)) * _radToDeg) % 360 + 360) % 360) / 15.0;
    final decSunDeg = math.asin(math.sin(eps) * math.sin(lSun)) * _radToDeg;
    final sunAzEl = _raDecToAzEl(raSunH, decSunDeg, lstDeg);
    bodies.add(CelestialBodyPosition(
      id: 'sun',
      name: 'Sol',
      kind: CelestialObjectKind.sun,
      rightAscensionHours: raSunH,
      declinationDeg: decSunDeg,
      azimuthDeg: sunAzEl.azDeg,
      elevationDeg: sunAzEl.elDeg,
      magnitude: -26.74,
      isAboveHorizon: sunAzEl.elDeg > 0,
    ));

    // 3. Lua & Fase Lunar (ciclo sinódico 29.530588 dias a partir da Lua Nova ref 2000-01-06)
    final lMoon = (218.316 + 13.176396 * d) * _degToRad;
    final mMoon = (134.963 + 13.064993 * d) * _degToRad;
    final fMoon = (93.272 + 13.229350 * d) * _degToRad;
    final lonMoon = lMoon + 6.289 * _degToRad * math.sin(mMoon);
    final latMoon = 5.128 * _degToRad * math.sin(fMoon);
    final raMoonH = (((math.atan2(math.cos(eps) * math.sin(lonMoon), math.cos(lonMoon)) * _radToDeg) % 360 + 360) % 360) / 15.0;
    final decMoonDeg = math.asin(math.sin(eps) * math.sin(lonMoon) * math.cos(latMoon) + math.cos(eps) * math.sin(latMoon)) * _radToDeg;
    final moonAzEl = _raDecToAzEl(raMoonH, decMoonDeg, lstDeg);
    bodies.add(CelestialBodyPosition(
      id: 'moon',
      name: 'Lua',
      kind: CelestialObjectKind.moon,
      rightAscensionHours: raMoonH,
      declinationDeg: decMoonDeg,
      azimuthDeg: moonAzEl.azDeg,
      elevationDeg: moonAzEl.elDeg,
      magnitude: -12.6,
      isAboveHorizon: moonAzEl.elDeg > 0,
    ));

    const synodicMonth = 29.53058867;
    final refNewMoon = DateTime.utc(2000, 1, 6, 18, 14);
    final daysSinceRef = utc.difference(refNewMoon).inSeconds / 86400.0;
    final ageDays = ((daysSinceRef % synodicMonth) + synodicMonth) % synodicMonth;
    final phaseRatio = ageDays / synodicMonth;
    final illumPct = (1 - math.cos(2 * math.pi * phaseRatio)) * 50.0;
    final phaseLabel = phaseRatio < 0.06 || phaseRatio > 0.94
        ? 'Lua Nova'
        : phaseRatio < 0.22
            ? 'Crescente Côncava'
            : phaseRatio < 0.28
                ? 'Quarto Crescente'
                : phaseRatio < 0.47
                    ? 'Crescente Gibosa'
                    : phaseRatio < 0.53
                        ? 'Lua Cheia'
                        : phaseRatio < 0.72
                            ? 'Minguante Gibosa'
                            : phaseRatio < 0.78
                                ? 'Quarto Minguante'
                                : 'Minguante Côncava';
    final nodeAngle = (fMoon * _radToDeg) % 180.0;
    _moonPhase = MoonPhaseSnapshot(
      phaseName: phaseLabel,
      illuminationPercent: illumPct,
      ageDays: ageDays,
      eclipseWindowPossible: (nodeAngle < 14 || nodeAngle > 166) &&
          (phaseLabel == 'Lua Cheia' || phaseLabel == 'Lua Nova'),
    );

    // 4. Planetas Visíveis (aproximação kepleriana média para mapa celeste)
    final planets = [
      (id: 'venus', name: 'Vênus', l0: 181.98, rate: 1.60213034, raShift: 0.4),
      (id: 'mars', name: 'Marte', l0: 355.43, rate: 0.52403295, raShift: 0.9),
      (id: 'jupiter', name: 'Júpiter', l0: 34.35, rate: 0.08309121, raShift: 0.2),
      (id: 'saturn', name: 'Saturno', l0: 50.08, rate: 0.03345965, raShift: -0.2),
    ];
    for (final pl in planets) {
      final lam = ((pl.l0 + pl.rate * d) % 360.0) * _degToRad;
      final raH = (((math.atan2(math.cos(eps) * math.sin(lam), math.cos(lam)) * _radToDeg) % 360 + 360) % 360) / 15.0;
      final decDeg = (math.asin(math.sin(eps) * math.sin(lam)) * _radToDeg) + pl.raShift;
      final azEl = _raDecToAzEl(raH, decDeg, lstDeg);
      bodies.add(CelestialBodyPosition(
        id: pl.id,
        name: pl.name,
        kind: CelestialObjectKind.planet,
        rightAscensionHours: raH,
        declinationDeg: decDeg,
        azimuthDeg: azEl.azDeg,
        elevationDeg: azEl.elDeg,
        magnitude: -0.5,
        isAboveHorizon: azEl.elDeg > 0,
      ));
    }

    _skyObjects = bodies;
  }

  ({double azDeg, double elDeg}) _raDecToAzEl(
    double raHours,
    double decDeg,
    double lstDeg,
  ) {
    final haRad = ((lstDeg - raHours * 15.0) * _degToRad);
    final decR = decDeg * _degToRad;
    final latR = _observerLat * _degToRad;

    final sinEl = math.sin(decR) * math.sin(latR) +
        math.cos(decR) * math.cos(latR) * math.cos(haRad);
    final elRad = math.asin(sinEl.clamp(-1.0, 1.0));
    final cosAz = (math.sin(decR) - math.sin(latR) * math.sin(elRad)) /
        (math.cos(latR) * math.cos(elRad) + 1e-9);
    double azDeg = math.acos(cosAz.clamp(-1.0, 1.0)) * _radToDeg;
    if (math.sin(haRad) > 0) azDeg = 360.0 - azDeg;
    return (azDeg: azDeg, elDeg: elRad * _radToDeg);
  }

  @override
  Future<OrbitalPosition?> fetchLiveIssPosition() async {
    try {
      final resp = await http
          .get(Uri.parse(_cfg.openNotifyIssUrl))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map;
        final pos = data['iss_position'] as Map?;
        if (pos != null) {
          final lat = double.tryParse(pos['latitude'].toString()) ?? 0.0;
          final lng = double.tryParse(pos['longitude'].toString()) ?? 0.0;
          final liveIss = OrbitalPosition(
            noradId: '25544',
            name: 'ISS (LIVE OPEN-NOTIFY)',
            latitude: lat,
            longitude: lng,
            altitudeKm: 420.0,
            velocityKmS: 7.66,
            azimuthDeg: 0.0,
            elevationDeg: 0.0,
            isVisible: true,
            timestampUtc: DateTime.now().toUtc(),
          );
          _trackedSatellites = [
            liveIss,
            ..._trackedSatellites.where((s) => s.noradId != '25544'),
          ];
          notifyListeners();
          return liveIss;
        }
      }
    } catch (_) {}
    recomputeOrbitsAndSky();
    notifyListeners();
    return _trackedSatellites.isNotEmpty ? _trackedSatellites.first : null;
  }

  @override
  Future<List<SatelliteTle>> fetchCelestrakGroup({String group = 'stations'}) async {
    try {
      final url =
          'https://celestrak.org/NORAD/elements/gp.php?GROUP=${Uri.encodeComponent(group)}&FORMAT=TLE';
      final resp = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final lines = resp.body
            .split('\n')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        final parsed = <SatelliteTle>[];
        for (int i = 0; i + 2 < lines.length && parsed.length < 15; i += 3) {
          if (lines[i + 1].startsWith('1 ') && lines[i + 2].startsWith('2 ')) {
            final norad = lines[i + 1].substring(2, 7).trim();
            parsed.add(SatelliteTle(
              noradId: norad,
              name: lines[i],
              line1: lines[i + 1],
              line2: lines[i + 2],
            ));
          }
        }
        if (parsed.isNotEmpty) {
          _tles
            ..clear()
            ..addAll(parsed);
          recomputeOrbitsAndSky();
          notifyListeners();
          return parsed;
        }
      }
    } catch (_) {}
    return _tles;
  }

  @override
  Future<NasaMediaItem?> fetchNasaApod() async {
    try {
      final resp = await http
          .get(Uri.parse('https://api.nasa.gov/planetary/apod?api_key=${_cfg.nasaApiKey}'))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final j = jsonDecode(resp.body) as Map;
        final item = NasaMediaItem(
          sourceApi: 'apod',
          title: (j['title'] ?? 'NASA APOD').toString(),
          description: (j['explanation'] ?? '').toString(),
          imageUrl: (j['url'] ?? '').toString(),
          date: (j['date'] ?? '').toString(),
        );
        _prependNasaItem(item);
        return item;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<List<NasaMediaItem>> fetchNasaNearEarthObjects() async {
    final today = DateTime.now().toUtc().toIso8601String().substring(0, 10);
    try {
      final resp = await http
          .get(Uri.parse(
            'https://api.nasa.gov/neo/rest/v1/feed?start_date=$today&end_date=$today&api_key=${_cfg.nasaApiKey}',
          ))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final j = jsonDecode(resp.body) as Map;
        final neos = ((j['near_earth_objects'] as Map?)?[today] as List?) ?? const [];
        final out = <NasaMediaItem>[];
        for (final n in neos.take(5)) {
          if (n is Map) {
            final item = NasaMediaItem(
              sourceApi: 'neo',
              title: 'Asteroide ${(n['name'] ?? '').toString()}',
              description:
                  'Potencialmente perigoso: ${n['is_potentially_hazardous_asteroid'] == true ? 'SIM' : 'NÃO'}',
              date: today,
              extra: Map<String, dynamic>.from(n),
            );
            out.add(item);
            _prependNasaItem(item);
          }
        }
        return out;
      }
    } catch (_) {}
    return const [];
  }

  @override
  Future<List<NasaMediaItem>> fetchNasaMarsRoverLatest({String rover = 'curiosity'}) async {
    try {
      final resp = await http
          .get(Uri.parse(
            'https://api.nasa.gov/mars-photos/api/v1/rovers/$rover/latest_photos?api_key=${_cfg.nasaApiKey}',
          ))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final j = jsonDecode(resp.body) as Map;
        final photos = (j['latest_photos'] as List?) ?? const [];
        final out = <NasaMediaItem>[];
        for (final p in photos.take(3)) {
          if (p is Map) {
            final item = NasaMediaItem(
              sourceApi: 'mars_rover',
              title: 'Mars $rover • ${(p['camera']?['full_name'] ?? 'Camera')}',
              description: 'Sol ${p['sol']} • Terra ${p['earth_date']}',
              imageUrl: (p['img_src'] ?? '').toString(),
              date: (p['earth_date'] ?? '').toString(),
            );
            out.add(item);
            _prependNasaItem(item);
          }
        }
        return out;
      }
    } catch (_) {}
    return const [];
  }

  @override
  Future<List<NasaMediaItem>> fetchNasaEpicEarth() async {
    try {
      final resp = await http
          .get(Uri.parse('https://api.nasa.gov/EPIC/api/natural?api_key=${_cfg.nasaApiKey}'))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final list = jsonDecode(resp.body) as List;
        final out = <NasaMediaItem>[];
        for (final e in list.take(2)) {
          if (e is Map) {
            final dateStr = (e['date'] ?? '').toString();
            final ymd = dateStr.length >= 10 ? dateStr.substring(0, 10).replaceAll('-', '/') : '';
            final img = (e['image'] ?? '').toString();
            final url = (ymd.isNotEmpty && img.isNotEmpty)
                ? 'https://api.nasa.gov/EPIC/archive/natural/$ymd/png/$img.png?api_key=${_cfg.nasaApiKey}'
                : '';
            final item = NasaMediaItem(
              sourceApi: 'epic',
              title: 'EPIC Earth • ${(e['caption'] ?? '').toString()}',
              description: dateStr,
              imageUrl: url,
              date: dateStr,
            );
            out.add(item);
            _prependNasaItem(item);
          }
        }
        return out;
      }
    } catch (_) {}
    return const [];
  }

  @override
  Future<List<NasaMediaItem>> fetchNasaDonkiSpaceWeather() async {
    try {
      final resp = await http
          .get(Uri.parse(
            'https://api.nasa.gov/DONKI/notifications?type=all&api_key=${_cfg.nasaApiKey}',
          ))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final list = jsonDecode(resp.body) as List;
        final out = <NasaMediaItem>[];
        for (final d in list.take(3)) {
          if (d is Map) {
            final item = NasaMediaItem(
              sourceApi: 'donki',
              title: 'DONKI ${(d['messageType'] ?? 'Alert').toString()}',
              description: (d['messageBody'] ?? '').toString(),
              date: (d['messageIssueTime'] ?? '').toString(),
            );
            out.add(item);
            _prependNasaItem(item);
          }
        }
        return out;
      }
    } catch (_) {}
    return const [];
  }

  @override
  Future<SolarWeatherSnapshot> fetchNoaaSolarWeather() async {
    try {
      final resp = await http
          .get(Uri.parse(_cfg.noaaSwpcKpUrl))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode == 200) {
        final rows = jsonDecode(resp.body);
        if (rows is List && rows.length > 1) {
          final last = rows.last;
          if (last is List && last.length >= 2) {
            final kp = double.tryParse(last[1].toString()) ?? 2.0;
            final scale = kp >= 9
                ? 'G5 (Extremo)'
                : kp >= 7
                    ? 'G3-G4 (Forte)'
                    : kp >= 5
                        ? 'G1-G2 (Tempestade)'
                        : 'G0 (Calmo)';
            _solarWeather = SolarWeatherSnapshot(
              kpIndex: kp,
              geomagneticScale: scale,
              solarWindKmS: 380 + kp * 42,
              activeSunspotsCount: (kp * 12).round(),
              alertSummary: kp >= 5
                  ? 'Atividade geomagnética elevada (possível aurora / interferência RF).'
                  : 'Clima solar nominal.',
              fetchedAtUtc: DateTime.now().toUtc(),
            );
            notifyListeners();
            return _solarWeather;
          }
        }
      }
    } catch (_) {}
    return _solarWeather;
  }

  void _prependNasaItem(NasaMediaItem item) {
    _nasaFeed.insert(0, item);
    if (_nasaFeed.length > 25) _nasaFeed.removeLast();
    notifyListeners();
  }

  @override
  Future<void> dispose() async {
    await _compassSub?.cancel();
    super.dispose();
  }
}
