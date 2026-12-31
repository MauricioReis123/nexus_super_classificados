import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'device_hardware_config.dart';
import 'device_hardware_contract.dart';

class DeviceHardwareService extends ChangeNotifier
    implements DeviceHardwareContract {
  static const String moduleId = 'device_hardware_module';
  static const MethodChannel _channel =
      MethodChannel('nexus.classificados/hardware');
  static const EventChannel _sensorEventChannel =
      EventChannel('nexus.classificados/sensors');

  static const MatrizModuleDescriptor moduleDescriptor = MatrizModuleDescriptor(
    moduleId: moduleId,
    blockCode: 'C',
    category: MatrizCoreCategories.blockCHardware,
    displayName: 'Hardware Nativo Mobile Completo (Bloco C)',
    description:
        'Bateria, sensores (acelerômetro, giroscópio, bússola, proximidade, shake), câmera/lanterna, haptics, áudio Bluetooth/viva-voz, conectividade, share, deep links, biometria e impressão.',
    requiredCapabilities: [
      'battery',
      'sensors',
      'camera_torch',
      'haptics_audio',
      'connectivity',
      'share_deeplink_print',
    ],
    defaultCredentialsSchema: {
      'critical_battery_threshold_percent': '15',
      'shake_threshold_g': '2.4',
      'enable_accelerometer': 'true',
      'enable_gyroscope': 'true',
      'enable_magnetometer': 'true',
      'enable_proximity': 'true',
      'default_audio_route': 'speaker',
      'deep_link_scheme': 'projetomatriz',
      'deep_link_host': '',
    },
  );

  final LocalAuthentication _localAuth = LocalAuthentication();
  final ImagePicker _imagePicker = ImagePicker();

  DeviceHardwareConfig _config = const DeviceHardwareConfig();
  bool _initialized = false;
  bool _torchOn = false;
  double _lastHeading = 0;
  Stream<SensorMotionSnapshot>? _cachedSensorStream;

  @override
  MatrizModuleDescriptor get descriptor => moduleDescriptor;

  @override
  bool get isEnabled => _config.enabled;

  @override
  bool get isInitialized => _initialized;

  DeviceHardwareConfig get config => _config;

  @override
  bool get isTorchOn => _torchOn;

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _config = DeviceHardwareConfig.fromMatriz(config);
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    await initialize(config);
  }

  @override
  Future<MatrizModuleHealth> checkHealth() async {
    if (!isEnabled) {
      return MatrizModuleHealth(
        moduleId: moduleId,
        enabled: false,
        initialized: _initialized,
        status: 'disabled',
        message: 'Módulo de hardware desplugado na configuração.',
        checkedAt: DateTime.now(),
      );
    }
    final battery = await getBatteryStatus();
    final net = await getConnectivityStatus();
    return MatrizModuleHealth(
      moduleId: moduleId,
      enabled: true,
      initialized: _initialized,
      status: 'ready',
      message:
          'Hardware operacional (${battery.levelPercent}% bateria, rede: ${net.connectionType}).',
      checkedAt: DateTime.now(),
      diagnostics: {
        'battery': battery.toJson(),
        'connectivity': net.toJson(),
        'torch_on': _torchOn,
      },
    );
  }

  @override
  Future<BatteryStatusSnapshot> getBatteryStatus() async {
    if (!isEnabled) {
      return BatteryStatusSnapshot(
        levelPercent: 100,
        isCharging: false,
        isPowerSaveMode: false,
        isCritical: false,
        checkedAt: DateTime.now(),
      );
    }
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('getBatteryStatus');
      if (res != null) {
        final lvl = ((res['level_percent'] as num?)?.toInt() ?? 100).clamp(0, 100);
        final charging = res['is_charging'] == true;
        final powerSave = res['is_power_save_mode'] == true;
        return BatteryStatusSnapshot(
          levelPercent: lvl,
          isCharging: charging,
          isPowerSaveMode: powerSave,
          isCritical: !charging && lvl <= _config.criticalBatteryThresholdPercent,
          checkedAt: DateTime.now(),
        );
      }
    } catch (_) {}

    return BatteryStatusSnapshot(
      levelPercent: 100,
      isCharging: false,
      isPowerSaveMode: false,
      isCritical: false,
      checkedAt: DateTime.now(),
    );
  }

  @override
  Stream<BatteryStatusSnapshot> watchBatteryCriticalAlerts({
    Duration interval = const Duration(seconds: 30),
  }) async* {
    while (_initialized) {
      final snap = await getBatteryStatus();
      if (snap.isCritical) {
        yield snap;
      }
      await Future<void>.delayed(interval);
    }
  }

  @override
  Stream<double> watchCompassHeading() {
    if (!isEnabled || !_config.enableMagnetometer) {
      return const Stream<double>.empty();
    }
    try {
      final events = FlutterCompass.events;
      if (events == null) return const Stream<double>.empty();
      return events
          .where((e) => e.heading != null)
          .map((e) {
            _lastHeading = e.heading!;
            return _lastHeading;
          })
          .handleError((_) {});
    } catch (_) {
      return const Stream<double>.empty();
    }
  }

  @override
  Future<SensorMotionSnapshot> getMotionSnapshot() async {
    if (!isEnabled) {
      return SensorMotionSnapshot(timestamp: DateTime.now());
    }
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('getMotionSnapshot');
      if (res != null) {
        return _parseMotionMap(res);
      }
    } catch (_) {}
    return SensorMotionSnapshot(
      compassHeadingDeg: _lastHeading,
      timestamp: DateTime.now(),
    );
  }

  @override
  Stream<SensorMotionSnapshot> watchSensors() {
    if (!isEnabled) return const Stream<SensorMotionSnapshot>.empty();
    _cachedSensorStream ??= _sensorEventChannel
        .receiveBroadcastStream()
        .map((event) {
          if (event is Map) {
            return _parseMotionMap(Map<String, dynamic>.from(event));
          }
          return SensorMotionSnapshot(
            compassHeadingDeg: _lastHeading,
            timestamp: DateTime.now(),
          );
        })
        .handleError((_) {})
        .asBroadcastStream();
    return _cachedSensorStream!;
  }

  @override
  Stream<SensorMotionSnapshot> watchShakeEvents() {
    return watchSensors().where((snap) => snap.shakeDetected);
  }

  SensorMotionSnapshot _parseMotionMap(Map<String, dynamic> map) {
    final ax = (map['ax'] as num?)?.toDouble() ?? 0.0;
    final ay = (map['ay'] as num?)?.toDouble() ?? 0.0;
    final az = (map['az'] as num?)?.toDouble() ?? 9.81;
    final gx = (map['gx'] as num?)?.toDouble() ?? 0.0;
    final gy = (map['gy'] as num?)?.toDouble() ?? 0.0;
    final gz = (map['gz'] as num?)?.toDouble() ?? 0.0;
    final prox = map['proximity_near'] == true;
    final heading = (map['heading'] as num?)?.toDouble() ?? _lastHeading;
    final gForce = math.sqrt(ax * ax + ay * ay + az * az) / 9.80665;
    final shake = gForce >= _config.shakeThresholdG;

    return SensorMotionSnapshot(
      accelX: ax,
      accelY: ay,
      accelZ: az,
      gyroX: gx,
      gyroY: gy,
      gyroZ: gz,
      compassHeadingDeg: heading,
      proximityNear: prox,
      shakeDetected: shake,
      timestamp: DateTime.now(),
    );
  }

  @override
  Future<bool> setTorchEnabled(bool enabled) async {
    if (!isEnabled) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'setTorch',
        {'enabled': enabled},
      );
      _torchOn = ok == true ? enabled : false;
      notifyListeners();
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<String>> listAvailableCameraLens() async {
    if (!isEnabled) return const [];
    try {
      final cams = await availableCameras();
      return cams
          .map((c) => '${c.name}:${c.lensDirection.name}')
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<String?> pickMediaFromGallery({bool video = false}) async {
    if (!isEnabled) return null;
    try {
      final XFile? file = video
          ? await _imagePicker.pickVideo(source: ImageSource.gallery)
          : await _imagePicker.pickImage(source: ImageSource.gallery);
      return file?.path;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> pickAnyDocumentPath({List<String>? allowedExtensions}) async {
    if (!isEnabled) return null;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: allowedExtensions == null ? FileType.any : FileType.custom,
        allowedExtensions: allowedExtensions,
      );
      return result?.files.single.path;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> triggerHapticPattern(HapticPatternType pattern) async {
    if (!isEnabled) return;
    try {
      final nativeDone = await _channel.invokeMethod<bool>(
        'vibratePattern',
        {'pattern': pattern.name},
      );
      if (nativeDone == true) return;
    } catch (_) {}

    switch (pattern) {
      case HapticPatternType.lightTap:
        await HapticFeedback.selectionClick();
        break;
      case HapticPatternType.confirmPulse:
        await HapticFeedback.mediumImpact();
        break;
      case HapticPatternType.warningDouble:
        await HapticFeedback.heavyImpact();
        await Future<void>.delayed(const Duration(milliseconds: 90));
        await HapticFeedback.heavyImpact();
        break;
      case HapticPatternType.criticalAlert:
        for (int i = 0; i < 3; i++) {
          await HapticFeedback.vibrate();
          await Future<void>.delayed(const Duration(milliseconds: 140));
        }
        break;
    }
  }

  @override
  Future<bool> setAudioOutputRoute(AudioOutputRoute route) async {
    if (!isEnabled) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'setAudioRoute',
        {'route': route.code},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<int> getSystemVolumePercent() async {
    if (!isEnabled) return 100;
    try {
      final v = await _channel.invokeMethod<int>('getVolumePercent');
      return (v ?? 100).clamp(0, 100);
    } catch (_) {
      return 100;
    }
  }

  @override
  Future<bool> setSystemVolumePercent(int percent) async {
    if (!isEnabled) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'setVolumePercent',
        {'percent': percent.clamp(0, 100)},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<ConnectivityStatusSnapshot> getConnectivityStatus() async {
    try {
      final res =
          await _channel.invokeMapMethod<String, dynamic>('getConnectivityStatus');
      if (res != null) {
        return ConnectivityStatusSnapshot(
          connectionType: (res['connection_type'] ?? 'unknown').toString(),
          isOnline: res['is_online'] == true,
          latencyMs: (res['latency_ms'] as num?)?.toInt() ?? 0,
          checkedAt: DateTime.now(),
        );
      }
    } catch (_) {}

    final sw = Stopwatch()..start();
    try {
      if (!kIsWeb) {
        final lookup = await InternetAddress.lookup('dns.google')
            .timeout(const Duration(seconds: 3));
        sw.stop();
        return ConnectivityStatusSnapshot(
          connectionType: lookup.isNotEmpty ? 'online' : 'offline',
          isOnline: lookup.isNotEmpty,
          latencyMs: sw.elapsedMilliseconds,
          checkedAt: DateTime.now(),
        );
      }
    } catch (_) {}
    sw.stop();
    return ConnectivityStatusSnapshot(
      connectionType: 'offline',
      isOnline: false,
      latencyMs: sw.elapsedMilliseconds,
      checkedAt: DateTime.now(),
    );
  }

  @override
  Future<DeviceSystemInfo> getDeviceInfo() async {
    String docsPath = '';
    try {
      final dir = await getApplicationDocumentsDirectory();
      docsPath = dir.path;
    } catch (_) {}

    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('getDeviceInfo');
      if (res != null) {
        return DeviceSystemInfo(
          brand: (res['brand'] ?? 'Generic').toString(),
          model: (res['model'] ?? 'Device').toString(),
          osName: (res['os_name'] ?? Platform.operatingSystem).toString(),
          osVersion:
              (res['os_version'] ?? Platform.operatingSystemVersion).toString(),
          availableStorageMb:
              (res['available_storage_mb'] as num?)?.toDouble() ?? 0,
          totalStorageMb: (res['total_storage_mb'] as num?)?.toDouble() ?? 0,
          documentsDirectoryPath: docsPath,
        );
      }
    } catch (_) {}

    return DeviceSystemInfo(
      brand: kIsWeb ? 'Web' : Platform.operatingSystem,
      model: defaultTargetPlatform.name,
      osName: kIsWeb ? 'browser' : Platform.operatingSystem,
      osVersion: kIsWeb ? 'web' : Platform.operatingSystemVersion,
      availableStorageMb: 0,
      totalStorageMb: 0,
      documentsDirectoryPath: docsPath,
    );
  }

  @override
  Future<bool> shareContent({required String text, String subject = ''}) async {
    if (!isEnabled || text.trim().isEmpty) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'shareText',
        {'text': text, 'subject': subject},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> openDeepLink(String pathAndQuery) async {
    if (!isEnabled) return false;
    final scheme = _config.deepLinkScheme.trim().isNotEmpty
        ? _config.deepLinkScheme.trim()
        : 'projetomatriz';
    final hostPart = _config.deepLinkHost.trim();
    final cleanPath = pathAndQuery.startsWith('/')
        ? pathAndQuery.substring(1)
        : pathAndQuery;
    final uriStr = hostPart.isNotEmpty
        ? '$scheme://$hostPart/$cleanPath'
        : '$scheme://$cleanPath';
    try {
      return await launchUrl(
        Uri.parse(uriStr),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticateBiometrics({
    String reason = 'Confirme sua identidade biométrica para continuar.',
  }) async {
    if (!isEnabled) return false;
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (!supported && !canCheck) return false;
      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> printHtmlContent({
    required String jobName,
    required String htmlContent,
  }) async {
    if (!isEnabled) return false;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'printHtml',
        {'job_name': jobName, 'html': htmlContent},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestRuntimePermission(String permissionKey) async {
    Permission? perm;
    switch (permissionKey) {
      case 'camera':
        perm = Permission.camera;
        break;
      case 'microphone':
        perm = Permission.microphone;
        break;
      case 'location':
        perm = Permission.locationWhenInUse;
        break;
      case 'location_always':
        perm = Permission.locationAlways;
        break;
      case 'bluetooth':
        perm = Permission.bluetoothConnect;
        break;
      case 'notifications':
        perm = Permission.notification;
        break;
      case 'storage':
        perm = Permission.photos;
        break;
    }
    if (perm == null) return false;
    final status = await perm.request();
    return status.isGranted || status.isLimited;
  }

  @override
  Future<void> dispose() async {
    if (_torchOn) {
      await setTorchEnabled(false);
    }
    super.dispose();
  }
}
