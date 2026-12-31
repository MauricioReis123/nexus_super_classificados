import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'device_hardware_contract.dart';
import 'device_hardware_service.dart';

/// Painel visual reutilizável (Tema Neon Luxuoso) do Bloco C — Hardware Nativo Mobile.
class DeviceHardwareControlCard extends StatefulWidget {
  final DeviceHardwareService service;

  const DeviceHardwareControlCard({
    super.key,
    required this.service,
  });

  @override
  State<DeviceHardwareControlCard> createState() =>
      _DeviceHardwareControlCardState();
}

class _DeviceHardwareControlCardState extends State<DeviceHardwareControlCard> {
  BatteryStatusSnapshot? _battery;
  ConnectivityStatusSnapshot? _net;
  DeviceSystemInfo? _info;
  String _statusMsg = '';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _refreshSnapshots();
  }

  Future<void> _refreshSnapshots() async {
    if (!widget.service.isEnabled) return;
    setState(() => _loading = true);
    try {
      final bat = await widget.service.getBatteryStatus();
      final net = await widget.service.getConnectivityStatus();
      final info = await widget.service.getDeviceInfo();
      if (!mounted) return;
      setState(() {
        _battery = bat;
        _net = net;
        _info = info;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
            Icon(Icons.phonelink_off_rounded, color: muted, size: 18),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Hardware Mobile Completo (Bloco C) desplugado.',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    }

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
              Icon(Icons.memory_rounded, color: accent, size: 19),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Bloco C • Hardware Nativo Mobile',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
              ),
              OmniPillBadge(
                text: _net?.isOnline == true ? 'ONLINE' : 'OFFLINE',
                color: _net?.isOnline == true
                    ? OmniTheme.neonEmerald
                    : OmniTheme.neonAmber,
              ),
              IconButton(
                onPressed: _loading ? null : _refreshSnapshots,
                icon: Icon(Icons.refresh_rounded, size: 17, color: accent),
                tooltip: 'Atualizar telemetria física',
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Bateria: ${_battery?.levelPercent ?? '--'}%'
            '${_battery?.isCharging == true ? ' (Carregando)' : ''}'
            ' • Rede: ${_net?.connectionType ?? '--'} (${_net?.latencyMs ?? 0}ms)'
            ' • ${_info?.model ?? 'Dispositivo'} (${_info?.osName ?? ''})',
            style: TextStyle(fontSize: 11.5, color: muted),
          ),
          if (_statusMsg.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _statusMsg,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final ok = await widget.service
                      .setTorchEnabled(!widget.service.isTorchOn);
                  if (!mounted) return;
                  setState(() {
                    _statusMsg = ok
                        ? 'Lanterna: ${widget.service.isTorchOn ? "LIGADA" : "DESLIGADA"}'
                        : 'Canal nativo da lanterna indisponível neste dispositivo.';
                  });
                },
                icon: Icon(
                  widget.service.isTorchOn
                      ? Icons.flashlight_on_rounded
                      : Icons.flashlight_off_rounded,
                  size: 15,
                ),
                label: Text(widget.service.isTorchOn ? 'Desligar Flash' : 'Lanterna'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await widget.service
                      .triggerHapticPattern(HapticPatternType.confirmPulse);
                  if (!mounted) return;
                  setState(() => _statusMsg = 'Pulso háptico disparado.');
                },
                icon: const Icon(Icons.vibration_rounded, size: 15),
                label: const Text('Haptics'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final ok = await widget.service.authenticateBiometrics();
                  if (!mounted) return;
                  setState(() {
                    _statusMsg = ok
                        ? 'Biometria validada com sucesso.'
                        : 'Biometria cancelada ou indisponível.';
                  });
                },
                icon: const Icon(Icons.fingerprint_rounded, size: 15),
                label: const Text('Biometria'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final snap = await widget.service.getMotionSnapshot();
                  if (!mounted) return;
                  setState(() {
                    _statusMsg =
                        'Accel(${snap.accelX.toStringAsFixed(1)}, ${snap.accelY.toStringAsFixed(1)}, ${snap.accelZ.toStringAsFixed(1)}) • Bússola ${snap.compassHeadingDeg.toStringAsFixed(0)}°';
                  });
                },
                icon: const Icon(Icons.explore_rounded, size: 15),
                label: const Text('Sensores'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
