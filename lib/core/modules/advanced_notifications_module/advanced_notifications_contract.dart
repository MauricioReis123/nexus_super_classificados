import '../matriz_module_contract.dart';

enum NotificationCategoryProfile {
  criticalAlarm,
  dispatchBell,
  cashierCoin,
  chatChime,
  marketingPulse,
}

class NotificationActionSpec {
  final String actionId;
  final String label;
  final bool showsUserInterface;
  final bool destructive;

  const NotificationActionSpec({
    required this.actionId,
    required this.label,
    this.showsUserInterface = false,
    this.destructive = false,
  });
}

class NotificationActionEvent {
  final String notificationId;
  final String actionId;
  final String payloadJson;
  final DateTime triggeredAt;

  const NotificationActionEvent({
    required this.notificationId,
    required this.actionId,
    required this.payloadJson,
    required this.triggeredAt,
  });
}

abstract class AdvancedNotificationsContract extends MatrizCoreModuleContract {
  List<NotificationActionEvent> get actionHistory;
  Stream<NotificationActionEvent> get actionStream;
  NotificationCategoryProfile get activeSoundProfile;

  Future<void> dispatchInteractiveHeadsUp({
    required String title,
    required String body,
    required NotificationCategoryProfile profile,
    List<NotificationActionSpec> actions = const [],
    Map<String, dynamic> data = const {},
  });

  Future<void> playCategorySoundProfile(NotificationCategoryProfile profile);
  void simulateOrHandleActionTap(String notificationId, String actionId, {String payloadJson = '{}'});
}
