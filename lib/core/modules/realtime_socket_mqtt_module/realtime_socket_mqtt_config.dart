import '../../../config/matriz_plugavel_config.dart';

class RealtimeSocketMqttConfig {
  final bool enabled;
  final String wsUrl;
  final String mqttBrokerHost;
  final int mqttBrokerPort;
  final String mqttWsUrl;
  final String mqttClientId;
  final String mqttUsername;
  final String mqttPassword;
  final int heartbeatSeconds;
  final int reconnectDelayMs;
  final List<String> defaultTopics;

  const RealtimeSocketMqttConfig({
    this.enabled = true,
    this.wsUrl = '',
    this.mqttBrokerHost = '',
    this.mqttBrokerPort = 1883,
    this.mqttWsUrl = '',
    this.mqttClientId = 'matriz_core_client',
    this.mqttUsername = '',
    this.mqttPassword = '',
    this.heartbeatSeconds = 20,
    this.reconnectDelayMs = 3000,
    this.defaultTopics = const ['matriz/events/#', 'kds/orders/+', 'iot/telemetry/+'],
  });

  factory RealtimeSocketMqttConfig.fromMatriz(MatrizPlugavelConfig config) {
    final mod = config.modules['realtime_socket_mqtt_module'];
    final fallbackChat = config.modules['comm_realtime_chat'];
    final enabled = mod?.enabled ?? (fallbackChat?.enabled ?? true);

    String cred(String key, [String def = '']) {
      final v = (mod?.credentials[key] ?? '').trim();
      return v.isEmpty ? def : v;
    }

    final rawTopics = cred('default_topics', 'matriz/events/#,kds/orders/+,iot/telemetry/+');
    final topics = rawTopics
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    return RealtimeSocketMqttConfig(
      enabled: enabled,
      wsUrl: cred('ws_url'),
      mqttBrokerHost: cred('mqtt_broker_host'),
      mqttBrokerPort: int.tryParse(cred('mqtt_broker_port', '1883')) ?? 1883,
      mqttWsUrl: cred('mqtt_ws_url'),
      mqttClientId: cred('mqtt_client_id', 'matriz_core_client'),
      mqttUsername: cred('mqtt_username'),
      mqttPassword: cred('mqtt_password'),
      heartbeatSeconds: (int.tryParse(cred('heartbeat_seconds', '20')) ?? 20).clamp(5, 300),
      reconnectDelayMs: (int.tryParse(cred('reconnect_delay_ms', '3000')) ?? 3000).clamp(500, 60000),
      defaultTopics: topics.isEmpty
          ? const ['matriz/events/#', 'kds/orders/+', 'iot/telemetry/+']
          : topics,
    );
  }
}
