import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'realtime_socket_mqtt_config.dart';
import 'realtime_socket_mqtt_contract.dart';

/// Cliente WebSocket Bidirecional + Broker MQTT 3.1.1 (TCP/WS) com QoS,
/// matching de wildcards (+ e #), heartbeat automático e fila offline de publicação.
class RealtimeSocketMqttService extends ChangeNotifier
    implements RealtimeSocketMqttContract {
  static const MatrizModuleDescriptor _descriptor = MatrizModuleDescriptor(
    moduleId: 'realtime_socket_mqtt_module',
    blockCode: 'A',
    category: MatrizCoreCategories.blockACommunication,
    displayName: 'WebSocket Bidirecional & Broker MQTT (Bloco A)',
    description:
        'Conexão persistente WebSocket/MQTT com tópicos QoS, wildcards, heartbeat e fila offline.',
    requiredCapabilities: ['ws_bidirectional', 'mqtt_311', 'qos_topics', 'auto_reconnect'],
    defaultCredentialsSchema: {
      'ws_url': '',
      'mqtt_broker_host': '',
      'mqtt_broker_port': '1883',
      'mqtt_ws_url': '',
      'mqtt_client_id': 'matriz_core_client',
      'mqtt_username': '',
      'mqtt_password': '',
      'heartbeat_seconds': '20',
      'reconnect_delay_ms': '3000',
      'default_topics': 'matriz/events/#,kds/orders/+,iot/telemetry/+',
    },
  );

  RealtimeSocketMqttConfig _cfg = const RealtimeSocketMqttConfig();
  bool _initialized = false;
  RealtimeSocketState _state = RealtimeSocketState.disconnected;
  RealtimeTransportProtocol _protocol = RealtimeTransportProtocol.websocket;

  WebSocket? _ws;
  Socket? _mqttTcpSocket;
  StreamSubscription? _transportSub;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  int _packetIdCounter = 1;
  bool _manualDisconnect = false;
  String _lastTransportNote = 'Desconectado (pronto para conectar)';

  final Map<String, RealtimeSubscription> _subscriptions = {};
  final List<RealtimePacket> _history = [];
  final List<RealtimePacket> _outboundBuffer = [];
  final List<int> _mqttRxBuffer = [];
  final StreamController<RealtimePacket> _inboundController =
      StreamController<RealtimePacket>.broadcast();

  @override
  MatrizModuleDescriptor get descriptor => _descriptor;

  @override
  bool get isEnabled => _cfg.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  RealtimeSocketState get connectionState => _state;

  @override
  RealtimeTransportProtocol get activeProtocol => _protocol;

  @override
  List<RealtimeSubscription> get activeSubscriptions =>
      List.unmodifiable(_subscriptions.values);

  @override
  List<RealtimePacket> get packetHistory => List.unmodifiable(_history);

  @override
  Stream<RealtimePacket> get inboundPackets => _inboundController.stream;

  String get lastTransportNote => _lastTransportNote;
  int get pendingOutboundCount => _outboundBuffer.length;

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _cfg = RealtimeSocketMqttConfig.fromMatriz(config);
    for (final t in _cfg.defaultTopics) {
      _subscriptions.putIfAbsent(
        t,
        () => RealtimeSubscription(topicFilter: t, subscribedAt: DateTime.now()),
      );
    }
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    final prevWs = _cfg.wsUrl;
    final prevHost = _cfg.mqttBrokerHost;
    _cfg = RealtimeSocketMqttConfig.fromMatriz(config);
    if (!_cfg.enabled && _state == RealtimeSocketState.connected) {
      await disconnect();
    } else if (_cfg.enabled &&
        _state == RealtimeSocketState.connected &&
        (prevWs != _cfg.wsUrl || prevHost != _cfg.mqttBrokerHost)) {
      await disconnect();
      await connect(protocol: _protocol);
    }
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
          ? 'Transporte ${_protocol.name.toUpperCase()} (${_state.name}) • ${_subscriptions.length} tópico(s)'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'protocol': _protocol.name,
        'state': _state.name,
        'subscriptions': _subscriptions.length,
        'history_count': _history.length,
        'outbound_buffered': _outboundBuffer.length,
      },
    );
  }

  void setProtocol(RealtimeTransportProtocol protocol) {
    if (_protocol == protocol) return;
    _protocol = protocol;
    notifyListeners();
  }

  @override
  Future<bool> connect({RealtimeTransportProtocol? protocol}) async {
    if (!_cfg.enabled) return false;
    if (protocol != null) _protocol = protocol;
    _manualDisconnect = false;
    _reconnectTimer?.cancel();
    _state = RealtimeSocketState.connecting;
    _lastTransportNote = 'Conectando via ${_protocol.name.toUpperCase()}...';
    notifyListeners();

    try {
      if (_protocol == RealtimeTransportProtocol.websocket) {
        if (_cfg.wsUrl.isEmpty) {
          // Modo barramento local em memória quando endpoint ainda está em branco
          _state = RealtimeSocketState.connected;
          _lastTransportNote = 'Barramento local WS ativo (configure ws_url para servidor remoto)';
          _startHeartbeat();
          await _flushOutboundBuffer();
          notifyListeners();
          return true;
        }
        _ws = await WebSocket.connect(_cfg.wsUrl).timeout(const Duration(seconds: 8));
        _transportSub = _ws!.listen(
          _onWebSocketFrame,
          onError: (err) => _handleTransportDrop('Erro WS: $err'),
          onDone: () => _handleTransportDrop('Conexão WS encerrada'),
        );
        _state = RealtimeSocketState.connected;
        _lastTransportNote = 'WebSocket conectado em ${_cfg.wsUrl}';
        for (final sub in _subscriptions.values) {
          _ws!.add(jsonEncode({
            'action': 'subscribe',
            'topic': sub.topicFilter,
            'qos': sub.qos.code,
          }));
        }
      } else {
        if (_cfg.mqttBrokerHost.isEmpty && _cfg.mqttWsUrl.isEmpty) {
          _state = RealtimeSocketState.connected;
          _lastTransportNote =
              'Broker Loopback MQTT 3.1.1 ativo (configure mqtt_broker_host para broker remoto)';
          _startHeartbeat();
          await _flushOutboundBuffer();
          notifyListeners();
          return true;
        }
        if (_cfg.mqttBrokerHost.isNotEmpty) {
          _mqttTcpSocket = await Socket.connect(
            _cfg.mqttBrokerHost,
            _cfg.mqttBrokerPort,
            timeout: const Duration(seconds: 8),
          );
          _mqttRxBuffer.clear();
          _transportSub = _mqttTcpSocket!.listen(
            _onMqttRawBytes,
            onError: (err) => _handleTransportDrop('Erro MQTT TCP: $err'),
            onDone: () => _handleTransportDrop('Socket MQTT encerrado'),
          );
          _mqttTcpSocket!.add(_buildMqttConnectPacket());
          _state = RealtimeSocketState.connected;
          _lastTransportNote =
              'MQTT TCP conectado em ${_cfg.mqttBrokerHost}:${_cfg.mqttBrokerPort}';
          for (final sub in _subscriptions.values) {
            _mqttTcpSocket!.add(_buildMqttSubscribePacket(sub.topicFilter, sub.qos));
          }
        } else {
          _ws = await WebSocket.connect(
            _cfg.mqttWsUrl,
            protocols: const ['mqtt'],
          ).timeout(const Duration(seconds: 8));
          _mqttRxBuffer.clear();
          _transportSub = _ws!.listen(
            (data) {
              if (data is List<int>) _onMqttRawBytes(Uint8List.fromList(data));
            },
            onError: (err) => _handleTransportDrop('Erro MQTT WS: $err'),
            onDone: () => _handleTransportDrop('MQTT WS encerrado'),
          );
          _ws!.add(_buildMqttConnectPacket());
          _state = RealtimeSocketState.connected;
          _lastTransportNote = 'MQTT over WS conectado em ${_cfg.mqttWsUrl}';
        }
      }

      _startHeartbeat();
      await _flushOutboundBuffer();
      notifyListeners();
      return true;
    } catch (e) {
      _state = RealtimeSocketState.error;
      _lastTransportNote = 'Falha ao conectar: $e';
      _scheduleReconnect();
      notifyListeners();
      return false;
    }
  }

  @override
  Future<void> disconnect() async {
    _manualDisconnect = true;
    _heartbeatTimer?.cancel();
    _reconnectTimer?.cancel();
    await _transportSub?.cancel();
    _transportSub = null;
    try {
      await _ws?.close();
    } catch (_) {}
    try {
      _mqttTcpSocket?.add(const [0xE0, 0x00]); // DISCONNECT
      await _mqttTcpSocket?.close();
    } catch (_) {}
    _ws = null;
    _mqttTcpSocket = null;
    _state = RealtimeSocketState.disconnected;
    _lastTransportNote = 'Desconectado manualmente';
    notifyListeners();
  }

  @override
  Future<bool> subscribe(
    String topicFilter, {
    MqttQosLevel qos = MqttQosLevel.atLeastOnce,
  }) async {
    final clean = topicFilter.trim();
    if (clean.isEmpty) return false;
    _subscriptions[clean] = RealtimeSubscription(
      topicFilter: clean,
      qos: qos,
      subscribedAt: DateTime.now(),
    );

    if (_state == RealtimeSocketState.connected) {
      if (_ws != null && _protocol == RealtimeTransportProtocol.websocket) {
        _ws!.add(jsonEncode({'action': 'subscribe', 'topic': clean, 'qos': qos.code}));
      } else if (_mqttTcpSocket != null) {
        _mqttTcpSocket!.add(_buildMqttSubscribePacket(clean, qos));
      } else if (_ws != null && _protocol == RealtimeTransportProtocol.mqtt) {
        _ws!.add(_buildMqttSubscribePacket(clean, qos));
      }
    }
    notifyListeners();
    return true;
  }

  @override
  Future<void> unsubscribe(String topicFilter) async {
    _subscriptions.remove(topicFilter.trim());
    if (_state == RealtimeSocketState.connected &&
        _ws != null &&
        _protocol == RealtimeTransportProtocol.websocket) {
      _ws!.add(jsonEncode({'action': 'unsubscribe', 'topic': topicFilter.trim()}));
    }
    notifyListeners();
  }

  @override
  Future<bool> publish({
    required String topic,
    required String payload,
    MqttQosLevel qos = MqttQosLevel.atLeastOnce,
    bool retained = false,
  }) async {
    final cleanTopic = topic.trim();
    if (cleanTopic.isEmpty) return false;
    final packet = RealtimePacket(
      packetId: 'pkt_${DateTime.now().microsecondsSinceEpoch}',
      topic: cleanTopic,
      payload: payload,
      qos: qos,
      retained: retained,
      timestamp: DateTime.now(),
      direction: 'outbound',
    );

    if (_state != RealtimeSocketState.connected) {
      _outboundBuffer.add(packet);
      if (_outboundBuffer.length > 200) _outboundBuffer.removeAt(0);
      _recordHistory(packet);
      notifyListeners();
      return false;
    }

    final sent = _sendRawPacket(packet);
    _recordHistory(packet);
    // Se operando em modo loopback local (sem URL remota), entrega aos assinantes locais
    if ((_protocol == RealtimeTransportProtocol.websocket && _cfg.wsUrl.isEmpty) ||
        (_protocol == RealtimeTransportProtocol.mqtt &&
            _cfg.mqttBrokerHost.isEmpty &&
            _cfg.mqttWsUrl.isEmpty)) {
      _deliverIfSubscribed(RealtimePacket(
        packetId: '${packet.packetId}_loop',
        topic: cleanTopic,
        payload: payload,
        qos: qos,
        retained: retained,
        timestamp: DateTime.now(),
        direction: 'inbound',
      ));
    }
    notifyListeners();
    return sent;
  }

  bool _sendRawPacket(RealtimePacket packet) {
    try {
      if (_protocol == RealtimeTransportProtocol.websocket) {
        if (_ws != null) {
          _ws!.add(jsonEncode({
            'action': 'publish',
            'topic': packet.topic,
            'payload': packet.payload,
            'qos': packet.qos.code,
            'retained': packet.retained,
            'ts': packet.timestamp.toIso8601String(),
          }));
        }
        return true;
      } else {
        final mqttBytes = _buildMqttPublishPacket(
          packet.topic,
          packet.payload,
          packet.qos,
          packet.retained,
        );
        if (_mqttTcpSocket != null) {
          _mqttTcpSocket!.add(mqttBytes);
        } else if (_ws != null) {
          _ws!.add(mqttBytes);
        }
        return true;
      }
    } catch (_) {
      return false;
    }
  }

  Future<void> _flushOutboundBuffer() async {
    if (_outboundBuffer.isEmpty || _state != RealtimeSocketState.connected) return;
    final pending = List<RealtimePacket>.from(_outboundBuffer);
    _outboundBuffer.clear();
    for (final pkt in pending) {
      if (!_sendRawPacket(pkt)) {
        _outboundBuffer.add(pkt);
      }
    }
  }

  void _onWebSocketFrame(dynamic raw) {
    final text = raw is String ? raw : utf8.decode(raw as List<int>);
    String topic = 'matriz/events/ws';
    String payload = text;
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) {
        topic = (decoded['topic'] ?? topic).toString();
        final p = decoded['payload'];
        payload = p is String ? p : jsonEncode(p ?? decoded);
      }
    } catch (_) {}

    final pkt = RealtimePacket(
      packetId: 'in_${DateTime.now().microsecondsSinceEpoch}',
      topic: topic,
      payload: payload,
      timestamp: DateTime.now(),
      direction: 'inbound',
    );
    _deliverIfSubscribed(pkt);
    notifyListeners();
  }

  void _onMqttRawBytes(Uint8List chunk) {
    _mqttRxBuffer.addAll(chunk);
    while (_mqttRxBuffer.length >= 2) {
      final header = _mqttRxBuffer[0];
      int multiplier = 1;
      int remLen = 0;
      int idx = 1;
      bool lenComplete = false;
      while (idx < _mqttRxBuffer.length) {
        final encodedByte = _mqttRxBuffer[idx++];
        remLen += (encodedByte & 127) * multiplier;
        if ((encodedByte & 128) == 0) {
          lenComplete = true;
          break;
        }
        multiplier *= 128;
        if (multiplier > 128 * 128 * 128) break;
      }
      if (!lenComplete || _mqttRxBuffer.length < idx + remLen) return;

      final body = _mqttRxBuffer.sublist(idx, idx + remLen);
      _mqttRxBuffer.removeRange(0, idx + remLen);

      final packetType = (header >> 4) & 0x0F;
      if (packetType == 3 && body.length >= 2) {
        // PUBLISH
        final qosVal = (header >> 1) & 0x03;
        final topicLen = (body[0] << 8) | body[1];
        if (2 + topicLen <= body.length) {
          final topic = utf8.decode(body.sublist(2, 2 + topicLen));
          int payloadStart = 2 + topicLen;
          if (qosVal > 0 && payloadStart + 2 <= body.length) {
            final msgId = (body[payloadStart] << 8) | body[payloadStart + 1];
            payloadStart += 2;
            if (qosVal == 1 && _mqttTcpSocket != null) {
              _mqttTcpSocket!.add([0x40, 0x02, (msgId >> 8) & 0xFF, msgId & 0xFF]);
            }
          }
          final payload = utf8.decode(body.sublist(payloadStart), allowMalformed: true);
          _deliverIfSubscribed(RealtimePacket(
            packetId: 'mqtt_${DateTime.now().microsecondsSinceEpoch}',
            topic: topic,
            payload: payload,
            qos: MqttQosLevel.values[qosVal.clamp(0, 2)],
            retained: (header & 0x01) == 1,
            timestamp: DateTime.now(),
            direction: 'inbound',
          ));
          notifyListeners();
        }
      }
    }
  }

  void _deliverIfSubscribed(RealtimePacket packet) {
    _recordHistory(packet);
    final interested = _subscriptions.isEmpty ||
        _subscriptions.keys.any((f) => matchesMqttTopic(f, packet.topic));
    if (interested && !_inboundController.isClosed) {
      _inboundController.add(packet);
    }
  }

  void _recordHistory(RealtimePacket packet) {
    _history.insert(0, packet);
    if (_history.length > 120) _history.removeLast();
  }

  @override
  bool matchesMqttTopic(String filter, String topic) {
    if (filter == '#' || filter == topic) return true;
    final fParts = filter.split('/');
    final tParts = topic.split('/');
    for (int i = 0; i < fParts.length; i++) {
      final f = fParts[i];
      if (f == '#') return true;
      if (i >= tParts.length) return false;
      if (f != '+' && f != tParts[i]) return false;
    }
    return fParts.length == tParts.length;
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(
      Duration(seconds: _cfg.heartbeatSeconds),
      (_) {
        if (_state != RealtimeSocketState.connected) return;
        try {
          if (_protocol == RealtimeTransportProtocol.websocket && _ws != null) {
            _ws!.add(jsonEncode({'action': 'ping', 'ts': DateTime.now().millisecondsSinceEpoch}));
          } else if (_protocol == RealtimeTransportProtocol.mqtt) {
            if (_mqttTcpSocket != null) {
              _mqttTcpSocket!.add(const [0xC0, 0x00]); // PINGREQ
            } else if (_ws != null) {
              _ws!.add(Uint8List.fromList(const [0xC0, 0x00]));
            }
          }
        } catch (_) {}
      },
    );
  }

  void _handleTransportDrop(String reason) {
    if (_manualDisconnect) return;
    _heartbeatTimer?.cancel();
    _state = RealtimeSocketState.reconnecting;
    _lastTransportNote = '$reason • reconectando...';
    notifyListeners();
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_manualDisconnect || !_cfg.enabled) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(milliseconds: _cfg.reconnectDelayMs), () {
      if (!_manualDisconnect) connect(protocol: _protocol);
    });
  }

  Uint8List _encodeMqttString(String value) {
    final bytes = utf8.encode(value);
    return Uint8List.fromList([(bytes.length >> 8) & 0xFF, bytes.length & 0xFF, ...bytes]);
  }

  List<int> _encodeRemainingLength(int len) {
    final out = <int>[];
    var x = len;
    do {
      var digit = x % 128;
      x ~/= 128;
      if (x > 0) digit |= 0x80;
      out.add(digit);
    } while (x > 0);
    return out;
  }

  Uint8List _buildMqttConnectPacket() {
    final varHeader = <int>[
      0x00, 0x04, 0x4D, 0x51, 0x54, 0x54, // "MQTT"
      0x04, // Level 4 (3.1.1)
    ];
    int flags = 0x02; // Clean session
    final payload = <int>[..._encodeMqttString(_cfg.mqttClientId)];
    if (_cfg.mqttUsername.isNotEmpty) {
      flags |= 0x80;
      payload.addAll(_encodeMqttString(_cfg.mqttUsername));
    }
    if (_cfg.mqttPassword.isNotEmpty) {
      flags |= 0x40;
      payload.addAll(_encodeMqttString(_cfg.mqttPassword));
    }
    varHeader.add(flags);
    varHeader.add((_cfg.heartbeatSeconds >> 8) & 0xFF);
    varHeader.add(_cfg.heartbeatSeconds & 0xFF);
    final rem = varHeader.length + payload.length;
    return Uint8List.fromList([0x10, ..._encodeRemainingLength(rem), ...varHeader, ...payload]);
  }

  Uint8List _buildMqttSubscribePacket(String topicFilter, MqttQosLevel qos) {
    final id = _packetIdCounter++;
    final body = <int>[
      (id >> 8) & 0xFF,
      id & 0xFF,
      ..._encodeMqttString(topicFilter),
      qos.code,
    ];
    return Uint8List.fromList([0x82, ..._encodeRemainingLength(body.length), ...body]);
  }

  Uint8List _buildMqttPublishPacket(
    String topic,
    String payloadText,
    MqttQosLevel qos,
    bool retained,
  ) {
    final headerByte = 0x30 | ((qos.code & 0x03) << 1) | (retained ? 0x01 : 0x00);
    final body = <int>[..._encodeMqttString(topic)];
    if (qos.code > 0) {
      final id = _packetIdCounter++;
      body.add((id >> 8) & 0xFF);
      body.add(id & 0xFF);
    }
    body.addAll(utf8.encode(payloadText));
    return Uint8List.fromList([headerByte, ..._encodeRemainingLength(body.length), ...body]);
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    await _inboundController.close();
    super.dispose();
  }
}
