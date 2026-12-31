import '../../../config/matriz_plugavel_config.dart';

class DeviceHardwareConfig {
  final bool enabled;
  final int criticalBatteryThresholdPercent;
  final double shakeThresholdG;
  final bool enableAccelerometer;
  final bool enableGyroscope;
  final bool enableMagnetometer;
  final bool enableProximity;
  final String defaultAudioRoute;
  final String deepLinkScheme;
  final String deepLinkHost;

  const DeviceHardwareConfig({
    this.enabled = true,
    this.criticalBatteryThresholdPercent = 15,
    this.shakeThresholdG = 2.4,
    this.enableAccelerometer = true,
    this.enableGyroscope = true,
    this.enableMagnetometer = true,
    this.enableProximity = true,
    this.defaultAudioRoute = 'speaker',
    this.deepLinkScheme = 'projetomatriz',
    this.deepLinkHost = '',
  });

  factory DeviceHardwareConfig.fromMatriz(MatrizPlugavelConfig matriz) {
    final enabled = matriz.isEnabled(
      'device_hardware_module',
      fallback: matriz.isEnabled(
        'hw_device_sensors_utilities',
        fallback: matriz.isEnabled('hw_camera_gallery_audio', fallback: true),
      ),
    );

    String cred(String key, {String fallback = ''}) {
      final primary = matriz.credential('device_hardware_module', key);
      if (primary.isNotEmpty) return primary;
      return matriz.credential(
        'hw_device_sensors_utilities',
        key,
        fallback: fallback,
      );
    }

    final thresholdRaw = int.tryParse(
          cred('critical_battery_threshold_percent', fallback: '15'),
        ) ??
        15;
    final shakeRaw = double.tryParse(
          cred('shake_threshold_g', fallback: '2.4'),
        ) ??
        2.4;

    return DeviceHardwareConfig(
      enabled: enabled,
      criticalBatteryThresholdPercent: thresholdRaw.clamp(5, 50),
      shakeThresholdG: shakeRaw.clamp(1.3, 6.0),
      enableAccelerometer:
          cred('enable_accelerometer', fallback: 'true') != 'false',
      enableGyroscope: cred('enable_gyroscope', fallback: 'true') != 'false',
      enableMagnetometer:
          cred('enable_magnetometer', fallback: 'true') != 'false',
      enableProximity: cred('enable_proximity', fallback: 'true') != 'false',
      defaultAudioRoute: cred('default_audio_route', fallback: 'speaker'),
      deepLinkScheme: cred('deep_link_scheme', fallback: 'projetomatriz'),
      deepLinkHost: cred('deep_link_host'),
    );
  }
}
