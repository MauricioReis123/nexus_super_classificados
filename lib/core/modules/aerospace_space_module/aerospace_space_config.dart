import '../../../config/matriz_plugavel_config.dart';

class AerospaceSpaceConfig {
  final bool enabled;
  final String nasaApiKey;
  final String celestrakGroup;
  final String openNotifyIssUrl;
  final String noaaSwpcKpUrl;
  final double observerLat;
  final double observerLng;
  final double observerAltMeters;

  const AerospaceSpaceConfig({
    this.enabled = true,
    this.nasaApiKey = 'DEMO_KEY',
    this.celestrakGroup = 'stations',
    this.openNotifyIssUrl = 'http://api.open-notify.org/iss-now.json',
    this.noaaSwpcKpUrl = 'https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json',
    this.observerLat = -23.5505,
    this.observerLng = -46.6333,
    this.observerAltMeters = 760.0,
  });

  factory AerospaceSpaceConfig.fromMatriz(MatrizPlugavelConfig config) {
    final mod = config.modules['aerospace_space_module'];
    final enabled = mod?.enabled ?? true;

    String cred(String key, [String def = '']) {
      final v = (mod?.credentials[key] ?? '').trim();
      return v.isEmpty ? def : v;
    }

    return AerospaceSpaceConfig(
      enabled: enabled,
      nasaApiKey: cred('nasa_api_key', 'DEMO_KEY'),
      celestrakGroup: cred('celestrak_group', 'stations'),
      openNotifyIssUrl: cred('open_notify_iss_url', 'http://api.open-notify.org/iss-now.json'),
      noaaSwpcKpUrl: cred(
        'noaa_swpc_kp_url',
        'https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json',
      ),
      observerLat: double.tryParse(cred('observer_lat', '-23.5505')) ?? -23.5505,
      observerLng: double.tryParse(cred('observer_lng', '-46.6333')) ?? -46.6333,
      observerAltMeters: double.tryParse(cred('observer_alt_m', '760.0')) ?? 760.0,
    );
  }
}
