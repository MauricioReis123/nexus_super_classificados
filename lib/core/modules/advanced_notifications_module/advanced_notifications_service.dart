import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'advanced_notifications_config.dart';
import 'advanced_notifications_contract.dart';

/// Complemento avançado de notificações sobre o `DriverNotificationService`:
/// - Botões de ação direta (`Aceitar`/`Recusar`) sem abrir a tela principal
/// - Perfis sonoros por categoria (campainha, alerta crítico, caixa, chat)
/// - Roteamento de canais prioritários Android/iOS
class AdvancedNotificationsService extends ChangeNotifier
    implements AdvancedNotificationsContract {
  static const MatrizModuleDescriptor _descriptor = MatrizModuleDescriptor(
    moduleId: 'advanced_notifications_module',
    blockCode: 'A',
    category: MatrizCoreCategories.blockACommunication,
    displayName: 'Notificações Interativas & Perfis Sonoros (Bloco A)',
    description:
        'Botões de ação rápida direto na bandeja (Aceitar/Recusar), perfis sonoros por categoria e roteamento prioritário.',
    requiredCapabilities: ['interactive_actions', 'category_sound_profiles', 'priority_channels'],
    defaultCredentialsSchema: {
      'default_channel_id': 'omni_matriz_high_channel',
      'action_accept_label': 'Aceitar',
      'action_decline_label': 'Recusar',
      'enable_action_buttons': 'true',
      'sound_profile': 'dispatchBell',
    },
  );

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final AudioPlayer _soundPlayer = AudioPlayer();
  final StreamController<NotificationActionEvent> _actionController =
      StreamController<NotificationActionEvent>.broadcast();

  AdvancedNotificationsConfig _cfg = const AdvancedNotificationsConfig();
  bool _initialized = false;
  NotificationCategoryProfile _activeProfile = NotificationCategoryProfile.dispatchBell;
  final List<NotificationActionEvent> _actionHistory = [];

  @override
  MatrizModuleDescriptor get descriptor => _descriptor;

  @override
  bool get isEnabled => _cfg.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  List<NotificationActionEvent> get actionHistory => List.unmodifiable(_actionHistory);

  @override
  Stream<NotificationActionEvent> get actionStream => _actionController.stream;

  @override
  NotificationCategoryProfile get activeSoundProfile => _activeProfile;

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _cfg = AdvancedNotificationsConfig.fromMatriz(config);
    _activeProfile = NotificationCategoryProfile.values.firstWhere(
      (e) => e.name == _cfg.defaultSoundProfile,
      orElse: () => NotificationCategoryProfile.dispatchBell,
    );
    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosInit = DarwinInitializationSettings();
      await _plugin.initialize(
        const InitializationSettings(android: androidInit, iOS: iosInit),
        onDidReceiveNotificationResponse: (details) {
          final actionId = (details.actionId ?? 'tap_open').trim();
          simulateOrHandleActionTap(
            (details.id ?? 0).toString(),
            actionId.isEmpty ? 'tap_open' : actionId,
            payloadJson: details.payload ?? '{}',
          );
        },
      );
    } catch (_) {}
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    _cfg = AdvancedNotificationsConfig.fromMatriz(config);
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
          ? 'Canal ${_cfg.defaultChannelId} • Perfil ${_activeProfile.name}'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'channel_id': _cfg.defaultChannelId,
        'sound_profile': _activeProfile.name,
        'actions_recorded': _actionHistory.length,
      },
    );
  }

  void setSoundProfile(NotificationCategoryProfile profile) {
    _activeProfile = profile;
    notifyListeners();
  }

  String _channelForProfile(NotificationCategoryProfile profile) {
    switch (profile) {
      case NotificationCategoryProfile.criticalAlarm:
        return 'matriz_critical_alarm_ch';
      case NotificationCategoryProfile.cashierCoin:
        return 'matriz_cashier_events_ch';
      case NotificationCategoryProfile.chatChime:
        return 'matriz_chat_priority_ch';
      case NotificationCategoryProfile.marketingPulse:
        return 'matriz_marketing_ch';
      case NotificationCategoryProfile.dispatchBell:
        return _cfg.defaultChannelId;
    }
  }

  @override
  Future<void> dispatchInteractiveHeadsUp({
    required String title,
    required String body,
    required NotificationCategoryProfile profile,
    List<NotificationActionSpec> actions = const [],
    Map<String, dynamic> data = const {},
  }) async {
    if (!_cfg.enabled) return;
    _activeProfile = profile;
    unawaited(playCategorySoundProfile(profile));

    final effectiveActions = actions.isNotEmpty
        ? actions
        : (_cfg.enableActionButtons
            ? [
                NotificationActionSpec(
                  actionId: 'accept',
                  label: _cfg.actionAcceptLabel,
                  showsUserInterface: true,
                ),
                NotificationActionSpec(
                  actionId: 'decline',
                  label: _cfg.actionDeclineLabel,
                  destructive: true,
                ),
              ]
            : const <NotificationActionSpec>[]);

    try {
      final androidActions = effectiveActions
          .map(
            (a) => AndroidNotificationAction(
              a.actionId,
              a.label,
              showsUserInterface: a.showsUserInterface,
              cancelNotification: true,
              titleColor: a.destructive
                  ? const Color(0xFFFF3366)
                  : const Color(0xFF00FFCC),
            ),
          )
          .toList();

      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelForProfile(profile),
          'Matriz Prioritário (${profile.name})',
          importance: Importance.max,
          priority: Priority.high,
          color: const Color(0xFF00FFCC),
          actions: androidActions,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      final notifId = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      await _plugin.show(
        notifId,
        title,
        body,
        details,
        payload: jsonEncode({'profile': profile.name, ...data}),
      );
    } catch (_) {}
    notifyListeners();
  }

  @override
  Future<void> playCategorySoundProfile(NotificationCategoryProfile profile) async {
    _activeProfile = profile;
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}
    final notes = switch (profile) {
      NotificationCategoryProfile.criticalAlarm => const [(987.77, 130), (0.0, 40), (987.77, 180)],
      NotificationCategoryProfile.dispatchBell => const [(783.99, 100), (1046.50, 170)],
      NotificationCategoryProfile.cashierCoin => const [(1318.5, 80), (1760.0, 140)],
      NotificationCategoryProfile.chatChime => const [(587.33, 95), (880.0, 110)],
      NotificationCategoryProfile.marketingPulse => const [(523.25, 85), (659.25, 110)],
    };
    try {
      await _soundPlayer.stop();
      await _soundPlayer.play(BytesSource(_buildToneWav(notes)));
    } catch (_) {}
    notifyListeners();
  }

  @override
  void simulateOrHandleActionTap(
    String notificationId,
    String actionId, {
    String payloadJson = '{}',
  }) {
    final evt = NotificationActionEvent(
      notificationId: notificationId,
      actionId: actionId,
      payloadJson: payloadJson,
      triggeredAt: DateTime.now(),
    );
    _actionHistory.insert(0, evt);
    if (_actionHistory.length > 50) _actionHistory.removeLast();
    if (!_actionController.isClosed) _actionController.add(evt);
    notifyListeners();
  }

  Uint8List _buildToneWav(List<(double, int)> notes) {
    const rate = 22050;
    final pcm = <int>[];
    for (final n in notes) {
      final count = (rate * n.$2 / 1000).round();
      for (int i = 0; i < count; i++) {
        final env = math.sin(math.pi * i / count);
        final v = n.$1 <= 0 ? 0.0 : math.sin(2 * math.pi * n.$1 * (i / rate));
        pcm.add((v * env * 18000).round().clamp(-32767, 32767));
      }
    }
    final dataLen = pcm.length * 2;
    final hdr = ByteData(44 + dataLen);
    void w(int off, String s) {
      for (int i = 0; i < s.length; i++) {
        hdr.setUint8(off + i, s.codeUnitAt(i));
      }
    }

    w(0, 'RIFF');
    hdr.setUint32(4, 36 + dataLen, Endian.little);
    w(8, 'WAVE');
    w(12, 'fmt ');
    hdr.setUint32(16, 16, Endian.little);
    hdr.setUint16(20, 1, Endian.little);
    hdr.setUint16(22, 1, Endian.little);
    hdr.setUint32(24, rate, Endian.little);
    hdr.setUint32(28, rate * 2, Endian.little);
    hdr.setUint16(32, 2, Endian.little);
    hdr.setUint16(34, 16, Endian.little);
    w(36, 'data');
    hdr.setUint32(40, dataLen, Endian.little);
    for (int i = 0; i < pcm.length; i++) {
      hdr.setInt16(44 + i * 2, pcm[i], Endian.little);
    }
    return hdr.buffer.asUint8List();
  }

  @override
  Future<void> dispose() async {
    await _soundPlayer.dispose();
    await _actionController.close();
    super.dispose();
  }
}
