import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'realtime_socket_mqtt_contract.dart';
import 'realtime_socket_mqtt_service.dart';

/// Painel visual Neon Luxuoso para WebSocket Bidirecional e Broker MQTT (Bloco A).
class RealtimeSocketMqttControlCard extends StatefulWidget {
  final RealtimeSocketMqttService service;

  const RealtimeSocketMqttControlCard({super.key, required this.service});

  @override
  State<RealtimeSocketMqttControlCard> createState() =>
      _RealtimeSocketMqttControlCardState();
}

class _RealtimeSocketMqttControlCardState
    extends State<RealtimeSocketMqttControlCard> {
  final TextEditingController _topicCtrl =
      TextEditingController(text: 'matriz/events/ping');
  final TextEditingController _payloadCtrl =
      TextEditingController(text: '{"status":"ok","source":"projeto_matriz"}');

  @override
  void dispose() {
    _topicCtrl.dispose();
    _payloadCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.service,
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final cardBg = isDark ? OmniTheme.bgCard : Colors.white;
        final borderCol = isDark
            ? OmniTheme.alpha(OmniTheme.neonCyan, 0.25)
            : const Color(0xFFE2E8F0);
        final accent = isDark ? OmniTheme.neonCyan : OmniTheme.neonTeal;
        final muted = isDark ? OmniTheme.slate400 : OmniTheme.slate500;

        if (!widget.service.isEnabled) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Row(
              children: [
                Icon(Icons.cable_rounded, color: muted, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'WebSocket & Broker MQTT (Bloco A) desplugado.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }

        final connected =
            widget.service.connectionState == RealtimeSocketState.connected;
        final stateColor = connected
            ? OmniTheme.neonEmerald
            : (widget.service.connectionState == RealtimeSocketState.error
                ? OmniTheme.neonRose
                : OmniTheme.neonAmber);

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.hub_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bloco A • WebSocket & Broker MQTT',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  OmniPillBadge(
                    text: widget.service.connectionState.name.toUpperCase(),
                    color: stateColor,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                widget.service.lastTransportNote,
                style: TextStyle(fontSize: 11, color: muted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('WebSocket'),
                    selected: widget.service.activeProtocol ==
                        RealtimeTransportProtocol.websocket,
                    onSelected: (_) => widget.service
                        .setProtocol(RealtimeTransportProtocol.websocket),
                  ),
                  ChoiceChip(
                    label: const Text('MQTT 3.1.1'),
                    selected: widget.service.activeProtocol ==
                        RealtimeTransportProtocol.mqtt,
                    onSelected: (_) => widget.service
                        .setProtocol(RealtimeTransportProtocol.mqtt),
                  ),
                  ElevatedButton.icon(
                    onPressed: () {
                      if (connected) {
                        widget.service.disconnect();
                      } else {
                        widget.service.connect();
                      }
                    },
                    icon: Icon(
                      connected ? Icons.link_off_rounded : Icons.link_rounded,
                      size: 15,
                    ),
                    label: Text(connected ? 'Desconectar' : 'Conectar'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _topicCtrl,
                      decoration: const InputDecoration(labelText: 'Tópico'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _payloadCtrl,
                      decoration: const InputDecoration(labelText: 'Payload'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => widget.service.publish(
                      topic: _topicCtrl.text,
                      payload: _payloadCtrl.text,
                    ),
                    child: const Text('Publicar'),
                  ),
                ],
              ),
              if (widget.service.packetHistory.isNotEmpty) ...[
                const SizedBox(height: 8),
                ...widget.service.packetHistory.take(3).map(
                      (pkt) => Text(
                        '[${pkt.direction == 'outbound' ? 'TX' : 'RX'}] ${pkt.topic}: ${pkt.payload}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: OmniTheme.monoStyle(fontSize: 10.5, color: accent),
                      ),
                    ),
              ],
            ],
          ),
        );
      },
    );
  }
}
