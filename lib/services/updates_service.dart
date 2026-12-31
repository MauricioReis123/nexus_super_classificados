import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/omni_integration_contracts.dart';
import 'backends_service.dart';

class AppUpdateStatus {
  final String currentVersion;
  final String latestVersion;
  final bool updateAvailable;
  final bool mandatory;
  final String releaseNotes;
  final String storeUrl;

  const AppUpdateStatus({
    required this.currentVersion,
    required this.latestVersion,
    required this.updateAvailable,
    this.mandatory = false,
    this.releaseNotes = '',
    this.storeUrl = '',
  });
}

/// Serviço 08 — Gerenciador de Atualizações do App e In-App Updates (Google Play / Store).
class UpdatesService extends ChangeNotifier {
  static const String currentAppVersion = '1.0.0+1';

  final BackendsService _backends;
  AppUpdateStatus _status = const AppUpdateStatus(
    currentVersion: currentAppVersion,
    latestVersion: currentAppVersion,
    updateAvailable: false,
  );
  bool _checking = false;

  UpdatesService(this._backends);

  AppUpdateStatus get status => _status;
  bool get checking => _checking;

  Future<AppUpdateStatus> checkForUpdates() async {
    _checking = true;
    notifyListeners();
    try {
      final resp = await _backends.executeRouter(
        method: OmniBackendMethods.matrizGetPublicUpgradeCatalog,
        arguments: {'check_version': currentAppVersion},
      );
      if (resp['success'] == true && resp['data'] is Map) {
        final data = Map<String, dynamic>.from(resp['data'] as Map);
        final latest =
            (data['latest_app_version'] ?? currentAppVersion).toString();
        final mandatory = data['force_app_update'] == true;
        final available = latest.isNotEmpty && latest != currentAppVersion;
        _status = AppUpdateStatus(
          currentVersion: currentAppVersion,
          latestVersion: latest,
          updateAvailable: available,
          mandatory: mandatory,
          releaseNotes: (data['release_notes'] ?? '').toString(),
          storeUrl: (data['store_url'] ?? '').toString(),
        );
      }
    } catch (_) {}
    _checking = false;
    notifyListeners();
    return _status;
  }

  Future<bool> openStoreForUpdate() async {
    final url = _status.storeUrl.trim().isNotEmpty
        ? _status.storeUrl.trim()
        : 'https://play.google.com/store/apps/details?id=br.com.omni.matriz';
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
