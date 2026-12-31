import '../matriz_module_contract.dart';

enum RealtimeTransportProtocol {
  websocket,
  mqtt,
}

enum RealtimeSocketState {
  disconnected,
  connecting,
  connected,
  reconnecting,
  error,
}

enum MqttQosLevel {
  atMostOnce(0),
  atLeastOnce(1),
  exactlyOnce(2);

  final int code;
  const MqttQosLevel(this.code);
}

class RealtimePacket {
  final String packetId;
  final String topic;
  final String payload;
  final MqttQosLevel qos;
  final bool retained;
  final DateTime timestamp;
  final String direction; // inbound | outbound

  const RealtimePacket({
    required this.packetId,
    required this.topic,
    required this.payload,
    this.qos = MqttQosLevel.atLeastOnce,
    this.retained = false,
    required this.timestamp,
    this.direction = 'inbound',
  });

  Map<String, dynamic> toJson() => {
        'packet_id': packetId,
        'topic': topic,
        'payload': payload,
        'qos': qos.code,
        'retained': retained,
        'timestamp': timestamp.toIso8601String(),
        'direction': direction,
      };
}

class RealtimeSubscription {
  final String topicFilter;
  final MqttQosLevel qos;
  final DateTime subscribedAt;

  const RealtimeSubscription({
    required this.topicFilter,
    this.qos = MqttQosLevel.atLeastOnce,
    required this.subscribedAt,
  });
}

abstract class RealtimeSocketMqttContract extends MatrizCoreModuleContract {
  RealtimeSocketState get connectionState;
  RealtimeTransportProtocol get activeProtocol;
  List<RealtimeSubscription> get activeSubscriptions;
  List<RealtimePacket> get packetHistory;
  Stream<RealtimePacket> get inboundPackets;

  Future<bool> connect({RealtimeTransportProtocol? protocol});
  Future<void> disconnect();
  Future<bool> subscribe(String topicFilter, {MqttQosLevel qos = MqttQosLevel.atLeastOnce});
  Future<void> unsubscribe(String topicFilter);
  Future<bool> publish({
    required String topic,
    required String payload,
    MqttQosLevel qos = MqttQosLevel.atLeastOnce,
    bool retained = false,
  });
  bool matchesMqttTopic(String filter, String topic);
}
