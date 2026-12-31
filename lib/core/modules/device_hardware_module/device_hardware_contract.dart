import '../matriz_module_contract.dart';

enum AudioOutputRoute {
  earpiece('earpiece'),
  speaker('speaker'),
  bluetooth('bluetooth'),
  wiredHeadset('wired_headset');

  final String code;
  const AudioOutputRoute(this.code);
}

enum HapticPatternType {
  lightTap,
  confirmPulse,
  warningDouble,
  criticalAlert,
}

class BatteryStatusSnapshot {
  final int levelPercent;
  final bool isCharging;
  final bool isPowerSaveMode;
  final bool isCritical;
  final DateTime checkedAt;

  const BatteryStatusSnapshot({
    required this.levelPercent,
    required this.isCharging,
    required this.isPowerSaveMode,
    required this.isCritical,
    required this.checkedAt,
  });

  Map<String, dynamic> toJson() => {
        'level_percent': levelPercent,
        'is_charging': isCharging,
        'is_power_save_mode': isPowerSaveMode,
        'is_critical': isCritical,
        'checked_at': checkedAt.toIso8601String(),
      };
}

class SensorMotionSnapshot {
  final double accelX;
  final double accelY;
  final double accelZ;
  final double gyroX;
  final double gyroY;
  final double gyroZ;
  final double compassHeadingDeg;
  final bool proximityNear;
  final bool shakeDetected;
  final DateTime timestamp;

  const SensorMotionSnapshot({
    this.accelX = 0,
    this.accelY = 0,
    this.accelZ = 9.81,
    this.gyroX = 0,
    this.gyroY = 0,
    this.gyroZ = 0,
    this.compassHeadingDeg = 0,
    this.proximityNear = false,
    this.shakeDetected = false,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'accel': {'x': accelX, 'y': accelY, 'z': accelZ},
        'gyro': {'x': gyroX, 'y': gyroY, 'z': gyroZ},
        'compass_heading_deg': compassHeadingDeg,
        'proximity_near': proximityNear,
        'shake_detected': shakeDetected,
        'timestamp': timestamp.toIso8601String(),
      };
}

class ConnectivityStatusSnapshot {
  final String connectionType; // wifi | mobile | ethernet | offline | unknown
  final bool isOnline;
  final int latencyMs;
  final DateTime checkedAt;

  const ConnectivityStatusSnapshot({
    required this.connectionType,
    required this.isOnline,
    required this.latencyMs,
    required this.checkedAt,
  });

  Map<String, dynamic> toJson() => {
        'connection_type': connectionType,
        'is_online': isOnline,
        'latency_ms': latencyMs,
        'checked_at': checkedAt.toIso8601String(),
      };
}

class DeviceSystemInfo {
  final String brand;
  final String model;
  final String osName;
  final String osVersion;
  final double availableStorageMb;
  final double totalStorageMb;
  final String documentsDirectoryPath;

  const DeviceSystemInfo({
    required this.brand,
    required this.model,
    required this.osName,
    required this.osVersion,
    required this.availableStorageMb,
    required this.totalStorageMb,
    required this.documentsDirectoryPath,
  });

  Map<String, dynamic> toJson() => {
        'brand': brand,
        'model': model,
        'os_name': osName,
        'os_version': osVersion,
        'available_storage_mb': availableStorageMb,
        'total_storage_mb': totalStorageMb,
        'documents_dir': documentsDirectoryPath,
      };
}

abstract class DeviceHardwareContract implements MatrizCoreModuleContract {
  Future<BatteryStatusSnapshot> getBatteryStatus();
  Stream<BatteryStatusSnapshot> watchBatteryCriticalAlerts({
    Duration interval = const Duration(seconds: 30),
  });

  Future<SensorMotionSnapshot> getMotionSnapshot();
  Stream<SensorMotionSnapshot> watchSensors();
  Stream<double> watchCompassHeading();
  Stream<SensorMotionSnapshot> watchShakeEvents();

  Future<bool> setTorchEnabled(bool enabled);
  bool get isTorchOn;
  Future<List<String>> listAvailableCameraLens();
  Future<String?> pickMediaFromGallery({bool video = false});
  Future<String?> pickAnyDocumentPath({List<String>? allowedExtensions});

  Future<void> triggerHapticPattern(HapticPatternType pattern);
  Future<bool> setAudioOutputRoute(AudioOutputRoute route);
  Future<int> getSystemVolumePercent();
  Future<bool> setSystemVolumePercent(int percent);

  Future<ConnectivityStatusSnapshot> getConnectivityStatus();
  Future<DeviceSystemInfo> getDeviceInfo();
  Future<bool> shareContent({required String text, String subject = ''});
  Future<bool> openDeepLink(String pathAndQuery);
  Future<bool> authenticateBiometrics({
    String reason = 'Confirme sua identidade biométrica para continuar.',
  });
  Future<bool> printHtmlContent({
    required String jobName,
    required String htmlContent,
  });
  Future<bool> requestRuntimePermission(String permissionKey);
}
