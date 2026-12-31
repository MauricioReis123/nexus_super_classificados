import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/music_accessibility_contracts.dart';
import '../config/omni_theme.dart';
import '../services/music_accessibility_engine.dart';

/// Espelho em Dart do painel PHP isolado do Dono para
/// Reconhecimento Musical + Libras + TTS + FCM.
class MusicAccessibilityOwnerPanel extends StatefulWidget {
  const MusicAccessibilityOwnerPanel({super.key});

  @override
  State<MusicAccessibilityOwnerPanel> createState() =>
      _MusicAccessibilityOwnerPanelState();
}

class _MusicAccessibilityOwnerPanelState
    extends State<MusicAccessibilityOwnerPanel> {
  final _panelUrlCtrl = TextEditingController();
  final _wpUserCtrl = TextEditingController();
  final _wpPassCtrl = TextEditingController();
  final _webhookCtrl = TextEditingController();
  final _listenSecCtrl = TextEditingController();
  final _pauseSecCtrl = TextEditingController();
  final _dedupSecCtrl = TextEditingController();

  final Map<String, TextEditingController> _endpointCtrls = {};
  final Map<String, TextEditingController> _voiceCtrls = {};
  final Map<String, TextEditingController> _langCtrls = {};
  final Map<String, TextEditingController> _regionCtrls = {};
  final Map<String, TextEditingController> _timeoutCtrls = {};
  final Map<String, TextEditingController> _apiKeyCtrls = {};
  final Map<String, TextEditingController> _apiSecretCtrls = {};
  final Set<String> _clearCreds = {};

  bool _hydrated = false;
  bool _saving = false;
  AppOutputConfig _outputs = const AppOutputConfig();
  ProviderRegistryConfig _registry = ProviderRegistryConfig.defaults();

  void _hydrate(MusicAccessibilityEngine engine) {
    _panelUrlCtrl.text = engine.phpPanelUrl;
    _outputs = engine.ownerOutputs;
    _registry = engine.providerRegistry;
    _webhookCtrl.text = _outputs.webhookUrl;
    _listenSecCtrl.text = _outputs.listenDurationSeconds.toString();
    _pauseSecCtrl.text = _outputs.listenPauseSeconds.toString();
    _dedupSecCtrl.text = _outputs.dedupWindowSeconds.toString();

    for (final p in [..._registry.music, ..._registry.libras, ..._registry.tts]) {
      _endpointCtrls.putIfAbsent(
        p.providerId,
        () => TextEditingController(text: p.endpointUrl),
      );
      _voiceCtrls.putIfAbsent(
        p.providerId,
        () => TextEditingController(text: p.voiceId),
      );
      _langCtrls.putIfAbsent(
        p.providerId,
        () => TextEditingController(text: p.languageCode),
      );
      _regionCtrls.putIfAbsent(
        p.providerId,
        () => TextEditingController(text: p.region),
      );
      _timeoutCtrls.putIfAbsent(
        p.providerId,
        () => TextEditingController(text: p.timeoutMs.toString()),
      );
      _apiKeyCtrls.putIfAbsent(p.providerId, () => TextEditingController());
      _apiSecretCtrls.putIfAbsent(p.providerId, () => TextEditingController());
    }
    _hydrated = true;
  }

  @override
  void dispose() {
    _panelUrlCtrl.dispose();
    _wpUserCtrl.dispose();
    _wpPassCtrl.dispose();
    _webhookCtrl.dispose();
    _listenSecCtrl.dispose();
    _pauseSecCtrl.dispose();
    _dedupSecCtrl.dispose();
    for (final m in [
      _endpointCtrls,
      _voiceCtrls,
      _langCtrls,
      _regionCtrls,
      _timeoutCtrls,
      _apiKeyCtrls,
      _apiSecretCtrls,
    ]) {
      for (final c in m.values) {
        c.dispose();
      }
    }
    super.dispose();
  }

  ProviderEndpointConfig _mergeCtrls(ProviderEndpointConfig p) {
    final t = int.tryParse(_timeoutCtrls[p.providerId]?.text.trim() ?? '') ??
        p.timeoutMs;
    return p.copyWith(
      endpointUrl: _endpointCtrls[p.providerId]?.text.trim() ?? p.endpointUrl,
      voiceId: _voiceCtrls[p.providerId]?.text.trim() ?? p.voiceId,
      languageCode: _langCtrls[p.providerId]?.text.trim() ?? p.languageCode,
      region: _regionCtrls[p.providerId]?.text.trim() ?? p.region,
      timeoutMs: t.clamp(1000, 30000),
    );
  }

  Future<void> _saveAll(MusicAccessibilityEngine engine) async {
    setState(() => _saving = true);
    try {
      await engine.setPhpPanelUrl(_panelUrlCtrl.text.trim());
      final nextOutputs = _outputs.copyWith(
        listenDurationSeconds:
            int.tryParse(_listenSecCtrl.text.trim()) ?? _outputs.listenDurationSeconds,
        listenPauseSeconds:
            int.tryParse(_pauseSecCtrl.text.trim()) ?? _outputs.listenPauseSeconds,
        dedupWindowSeconds:
            int.tryParse(_dedupSecCtrl.text.trim()) ?? _outputs.dedupWindowSeconds,
        webhookUrl: _webhookCtrl.text.trim(),
      );
      final nextRegistry = _registry.copyWith(
        music: _registry.music.map(_mergeCtrls).toList(),
        libras: _registry.libras.map(_mergeCtrls).toList(),
        tts: _registry.tts.map(_mergeCtrls).toList(),
      );
      final keyOverrides = <String, String>{};
      final secOverrides = <String, String>{};
      for (final e in _apiKeyCtrls.entries) {
        if (e.value.text.trim().isNotEmpty) {
          keyOverrides[e.key] = e.value.text.trim();
        }
      }
      for (final e in _apiSecretCtrls.entries) {
        if (e.value.text.trim().isNotEmpty) {
          secOverrides[e.key] = e.value.text.trim();
        }
      }

      await engine.saveOwnerConfig(
        outputs: nextOutputs,
        providers: nextRegistry,
        apiKeyOverrides: keyOverrides,
        apiSecretOverrides: secOverrides,
        clearCredentialIds: Set<String>.from(_clearCreds),
      );
      for (final c in _apiKeyCtrls.values) {
        c.clear();
      }
      for (final c in _apiSecretCtrls.values) {
        c.clear();
      }
      _clearCreds.clear();
      _outputs = engine.ownerOutputs;
      _registry = engine.providerRegistry;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(engine.lastStatusMessage)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final engine = context.watch<MusicAccessibilityEngine>();
    if (!_hydrated) {
      _hydrate(engine);
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(
            borderColor: OmniTheme.alpha(OmniTheme.neonCyan, 0.45),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Reconhecimento Musical, Libras & TTS (Dono)',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                engine.lastStatusMessage,
                style: const TextStyle(fontSize: 11.5, color: OmniTheme.slate300),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _panelUrlCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                decoration: const InputDecoration(
                  labelText:
                      'URL do painel PHP isolado (painel_musica_acessibilidade_classificados.php)',
                  hintText: 'https://seu-dominio.com/.../painel_musica_acessibilidade_classificados.php',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _wpUserCtrl,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                      decoration: const InputDecoration(
                        labelText: 'Usuário WP Admin',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _wpPassCtrl,
                      obscureText: true,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                      decoration: const InputDecoration(
                        labelText: 'Senha WP Admin',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () async {
                      await engine.setPhpPanelUrl(_panelUrlCtrl.text.trim());
                      final ok = await engine.loginOwnerOnPhpPanel(
                        username: _wpUserCtrl.text.trim(),
                        password: _wpPassCtrl.text,
                      );
                      if (ok) {
                        _wpPassCtrl.clear();
                        setState(() => _hydrated = false);
                      }
                    },
                    icon: const Icon(Icons.lock_open_rounded, size: 16),
                    label: Text(
                      engine.hasOwnerPhpSession
                          ? 'Revalidar WP Admin'
                          : 'Autenticar WP Admin',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await engine.setPhpPanelUrl(_panelUrlCtrl.text.trim());
                      await engine.syncPublicConfigFromPhp();
                      setState(() => _hydrated = false);
                    },
                    icon: const Icon(Icons.sync_rounded, size: 16),
                    label: const Text('Sincronizar PHP'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _buildMasterFlagsCard(),
        const SizedBox(height: 12),
        _buildProviderSection(
          title: 'Provedores de Reconhecimento Musical',
          activeId: _registry.activeMusicProviderId,
          items: _registry.music,
          onSelectActive: (id) =>
              setState(() => _registry = _registry.copyWith(activeMusicProviderId: id)),
          onToggleEnabled: (id, en) => setState(
            () => _registry = _registry.copyWith(
              music: _registry.music
                  .map((p) => p.providerId == id ? p.copyWith(enabled: en) : p)
                  .toList(),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _buildProviderSection(
          title: 'Provedores de Libras',
          activeId: _registry.activeLibrasProviderId,
          items: _registry.libras,
          onSelectActive: (id) =>
              setState(() => _registry = _registry.copyWith(activeLibrasProviderId: id)),
          onToggleEnabled: (id, en) => setState(
            () => _registry = _registry.copyWith(
              libras: _registry.libras
                  .map((p) => p.providerId == id ? p.copyWith(enabled: en) : p)
                  .toList(),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _buildProviderSection(
          title: 'Provedores de TTS / Síntese de Voz',
          activeId: _registry.activeTtsProviderId,
          items: _registry.tts,
          onSelectActive: (id) =>
              setState(() => _registry = _registry.copyWith(activeTtsProviderId: id)),
          onToggleEnabled: (id, en) => setState(
            () => _registry = _registry.copyWith(
              tts: _registry.tts
                  .map((p) => p.providerId == id ? p.copyWith(enabled: en) : p)
                  .toList(),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _saving ? null : () => _saveAll(engine),
                style: ElevatedButton.styleFrom(
                  backgroundColor: OmniTheme.neonEmerald,
                  foregroundColor: const Color(0xFF04111D),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                icon: const Icon(Icons.save_rounded),
                label: Text(
                  _saving ? 'Salvando...' : 'Salvar configurações',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => engine.testTtsAndLibrasPreview(),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Testar TTS/Libras'),
            ),
          ],
        ),
        const SizedBox(height: 18),
      ],
    );
  }

  Widget _buildMasterFlagsCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: OmniTheme.neonCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Flags Mestras (Precedência Máxima do Dono)',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          CheckboxListTile(
            dense: true,
            value: _outputs.enableMusicRecognition,
            title: const Text('Habilitar reconhecimento musical',
                style: TextStyle(color: Colors.white, fontSize: 12.5)),
            onChanged: (v) => setState(
                () => _outputs = _outputs.copyWith(enableMusicRecognition: v ?? false)),
          ),
          CheckboxListTile(
            dense: true,
            value: _outputs.sourceMicAmbient,
            title: const Text('Permitir microfone ambiente',
                style: TextStyle(color: Colors.white, fontSize: 12.5)),
            onChanged: (v) =>
                setState(() => _outputs = _outputs.copyWith(sourceMicAmbient: v ?? false)),
          ),
          CheckboxListTile(
            dense: true,
            value: _outputs.sourceInternalAudio,
            title: const Text(
                'Permitir áudio interno (AudioPlaybackCapture, sujeito a DRM)',
                style: TextStyle(color: Colors.white, fontSize: 12.5)),
            onChanged: (v) => setState(
                () => _outputs = _outputs.copyWith(sourceInternalAudio: v ?? false)),
          ),
          CheckboxListTile(
            dense: true,
            value: _outputs.outputFcmPush,
            title: const Text('Permitir saída FCM Push',
                style: TextStyle(color: Colors.white, fontSize: 12.5)),
            onChanged: (v) =>
                setState(() => _outputs = _outputs.copyWith(outputFcmPush: v ?? false)),
          ),
          CheckboxListTile(
            dense: true,
            value: _outputs.outputLocalBanner,
            title: const Text('Permitir banner / notificação local',
                style: TextStyle(color: Colors.white, fontSize: 12.5)),
            onChanged: (v) =>
                setState(() => _outputs = _outputs.copyWith(outputLocalBanner: v ?? false)),
          ),
          CheckboxListTile(
            dense: true,
            value: _outputs.outputTts,
            title: const Text('Permitir TTS (ler título + artista)',
                style: TextStyle(color: Colors.white, fontSize: 12.5)),
            onChanged: (v) =>
                setState(() => _outputs = _outputs.copyWith(outputTts: v ?? false)),
          ),
          CheckboxListTile(
            dense: true,
            value: _outputs.outputLibras,
            title: const Text('Permitir Libras (legenda / datilologia / avatar)',
                style: TextStyle(color: Colors.white, fontSize: 12.5)),
            onChanged: (v) =>
                setState(() => _outputs = _outputs.copyWith(outputLibras: v ?? false)),
          ),
          CheckboxListTile(
            dense: true,
            value: _outputs.outputWebhookOrLog,
            title: const Text('Habilitar webhook / log interno',
                style: TextStyle(color: Colors.white, fontSize: 12.5)),
            onChanged: (v) => setState(
                () => _outputs = _outputs.copyWith(outputWebhookOrLog: v ?? false)),
          ),
          CheckboxListTile(
            dense: true,
            value: _outputs.useServerProxyForPaid,
            title: const Text(
                'Usar proxy PHP no servidor para APIs pagas (recomendado)',
                style: TextStyle(color: OmniTheme.neonEmerald, fontSize: 12.5)),
            onChanged: (v) => setState(
                () => _outputs = _outputs.copyWith(useServerProxyForPaid: v ?? true)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _listenSecCtrl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: const InputDecoration(
                    labelText: 'Escuta (s)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _pauseSecCtrl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: const InputDecoration(
                    labelText: 'Pausa (s)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _dedupSecCtrl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: const InputDecoration(
                    labelText: 'Dedup (s)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _webhookCtrl,
            style: const TextStyle(color: Colors.white, fontSize: 12),
            decoration: const InputDecoration(
              labelText: 'Webhook HTTPS opcional',
              hintText: 'https://seu-dominio.com/webhook',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProviderSection({
    required String title,
    required String activeId,
    required List<ProviderEndpointConfig> items,
    required ValueChanged<String> onSelectActive,
    required void Function(String id, bool enabled) onToggleEnabled,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: OmniTheme.neonCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          ...items.map((p) {
            final isSelected = p.providerId == activeId;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: OmniTheme.slate950,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelected ? OmniTheme.neonCyan : OmniTheme.slate800,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Checkbox(
                        value: isSelected,
                        onChanged: (_) => onSelectActive(p.providerId),
                      ),
                      Expanded(
                        child: Text(
                          'Usar esta API: ${p.label} (${p.tier})',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Switch(
                        value: p.enabled,
                        onChanged: (v) => onToggleEnabled(p.providerId, v),
                      ),
                    ],
                  ),
                  Text(
                    (p.endpointConfirmed ? 'Confirmado: ' : 'Pendente: ') +
                        p.verificationNote,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: p.endpointConfirmed
                          ? OmniTheme.neonEmerald
                          : OmniTheme.amber400,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _endpointCtrls[p.providerId],
                    style: const TextStyle(color: Colors.white, fontSize: 11.5),
                    decoration: const InputDecoration(
                      labelText: 'endpointUrl',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _voiceCtrls[p.providerId],
                          style:
                              const TextStyle(color: Colors.white, fontSize: 11.5),
                          decoration: const InputDecoration(
                            labelText: 'voiceId / avatar',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _langCtrls[p.providerId],
                          style:
                              const TextStyle(color: Colors.white, fontSize: 11.5),
                          decoration: const InputDecoration(
                            labelText: 'languageCode',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _regionCtrls[p.providerId],
                          style:
                              const TextStyle(color: Colors.white, fontSize: 11.5),
                          decoration: const InputDecoration(
                            labelText: 'region',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _timeoutCtrls[p.providerId],
                          keyboardType: TextInputType.number,
                          style:
                              const TextStyle(color: Colors.white, fontSize: 11.5),
                          decoration: const InputDecoration(
                            labelText: 'timeoutMs',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (p.authType != 'none') ...[
                    const SizedBox(height: 6),
                    TextField(
                      controller: _apiKeyCtrls[p.providerId],
                      obscureText: true,
                      style: const TextStyle(color: Colors.white, fontSize: 11.5),
                      decoration: InputDecoration(
                        labelText: p.hasCredentials
                            ? 'API Key / Token (Salvo: ${p.apiKeyMasked})'
                            : 'API Key / Token',
                        border: const OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _apiSecretCtrls[p.providerId],
                      obscureText: true,
                      style: const TextStyle(color: Colors.white, fontSize: 11.5),
                      decoration: const InputDecoration(
                        labelText: 'API Secret (se aplicável, ex.: ACRCloud)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: _clearCreds.contains(p.providerId),
                      title: const Text('Limpar credenciais salvas',
                          style: TextStyle(color: OmniTheme.slate400, fontSize: 11)),
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          _clearCreds.add(p.providerId);
                        } else {
                          _clearCreds.remove(p.providerId);
                        }
                      }),
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
