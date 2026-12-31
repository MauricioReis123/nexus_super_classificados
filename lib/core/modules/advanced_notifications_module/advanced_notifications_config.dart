import '../../../config/matriz_plugavel_config.dart';

class AdvancedNotificationsConfig {
  final bool enabled;
  final String defaultChannelId;
  final String actionAcceptLabel;
  final String actionDeclineLabel;
  final bool enableActionButtons;
  final String defaultSoundProfile;

  const AdvancedNotificationsConfig({
    this.enabled = true,
    this.defaultChannelId = 'omni_matriz_high_channel',
    this.actionAcceptLabel = 'Aceitar',
    this.actionDeclineLabel = 'Recusar',
    this.enableActionButtons = true,
    this.defaultSoundProfile = 'dispatchBell',
  });

  factory AdvancedNotificationsConfig.fromMatriz(MatrizPlugavelConfig config) {
    final mod = config.modules['advanced_notifications_module'];
    final baseFcm = config.modules['comm_fcm_push'];
    final enabled = mod?.enabled ?? (baseFcm?.enabled ?? true);

    String cred(String key, [String def = '']) {
      final v = (mod?.credentials[key] ?? '').trim();
      if (v.isNotEmpty) return v;
      final b = (baseFcm?.credentials[key] ?? '').trim();
      return b.isEmpty ? def : b;
    }

    return AdvancedNotificationsConfig(
      enabled: enabled,
      defaultChannelId: cred('default_channel_id', 'omni_matriz_high_channel'),
      actionAcceptLabel: cred('action_accept_label', 'Aceitar'),
      actionDeclineLabel: cred('action_decline_label', 'Recusar'),
      enableActionButtons: cred('enable_action_buttons', 'true').toLowerCase() != 'false',
      defaultSoundProfile: cred('sound_profile', 'dispatchBell'),
    );
  }
}
