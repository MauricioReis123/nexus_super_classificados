import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/modules/fiscal_printer_module/fiscal_printer_service.dart';
import 'backends_service.dart';
import 'ponte_sincronizacao_service.dart';
import 'segment_context_service.dart';
import 'voice_synthesis_service.dart';

enum HardwareDeviceCategory {
  printerThermalEscPos,
  printerLabelZplEpl,
  printerOfficeA4Ipp,
  scaleDigital,
  pinpadTefPos,
  barcodeQrScanner,
  cashDrawer,
  customerDisplay,
  dataCollector,
  turnstileTimeclock,
}

extension HardwareDeviceCategoryX on HardwareDeviceCategory {
  String get wireValue => name;

  String get displayLabel {
    switch (this) {
      case HardwareDeviceCategory.printerThermalEscPos:
        return 'Impressora Térmica (ESC/POS 58/80mm)';
      case HardwareDeviceCategory.printerLabelZplEpl:
        return 'Impressora de Etiquetas (ZPL/EPL)';
      case HardwareDeviceCategory.printerOfficeA4Ipp:
        return 'Impressora Escritório A4 (IPP/WSD/Wi-Fi)';
      case HardwareDeviceCategory.scaleDigital:
        return 'Balança Digital (Serial/USB/Bluetooth)';
      case HardwareDeviceCategory.pinpadTefPos:
        return 'PDV / Pinpad / Terminal TEF';
      case HardwareDeviceCategory.barcodeQrScanner:
        return 'Leitor de Código de Barras / QR';
      case HardwareDeviceCategory.cashDrawer:
        return 'Gaveta de Dinheiro Automática';
      case HardwareDeviceCategory.customerDisplay:
        return 'Visor de Cliente / KDS';
      case HardwareDeviceCategory.dataCollector:
        return 'Coletor de Dados';
      case HardwareDeviceCategory.turnstileTimeclock:
        return 'Catraca / Relógio de Ponto';
    }
  }

  static HardwareDeviceCategory fromWire(String? raw) {
    final clean = (raw ?? '').trim();
    for (final v in HardwareDeviceCategory.values) {
      if (v.name == clean) return v;
    }
    return HardwareDeviceCategory.printerThermalEscPos;
  }
}

class HardwareDeviceProfile {
  final String id;
  final String brand;
  final String model;
  final HardwareDeviceCategory category;
  final String connectionType; // 'tcp' | 'usb' | 'bluetooth' | 'serial' | 'wifi_ipp'
  final String protocol; // 'esc_pos' | 'zpl' | 'epl' | 'ipp' | 'toledo_p05' | 'hid' | 'tef'
  final String hostOrAddress;
  final int port;
  final String driverUrl;
  final bool isCustomUserAdded;
  final bool driverVerified;

  const HardwareDeviceProfile({
    required this.id,
    required this.brand,
    required this.model,
    required this.category,
    required this.connectionType,
    required this.protocol,
    this.hostOrAddress = '',
    this.port = 9100,
    this.driverUrl = '',
    this.isCustomUserAdded = false,
    this.driverVerified = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'brand': brand,
        'model': model,
        'category': category.wireValue,
        'connection_type': connectionType,
        'protocol': protocol,
        'host_or_address': hostOrAddress,
        'port': port,
        'driver_url': driverUrl,
        'is_custom_user_added': isCustomUserAdded,
        'driver_verified': driverVerified,
      };

  factory HardwareDeviceProfile.fromJson(Map<String, dynamic> json) {
    return HardwareDeviceProfile(
      id: (json['id'] ?? '').toString(),
      brand: (json['brand'] ?? '').toString(),
      model: (json['model'] ?? '').toString(),
      category: HardwareDeviceCategoryX.fromWire(json['category']?.toString()),
      connectionType: (json['connection_type'] ?? 'tcp').toString(),
      protocol: (json['protocol'] ?? 'esc_pos').toString(),
      hostOrAddress: (json['host_or_address'] ?? '').toString(),
      port: (json['port'] as num?)?.toInt() ?? 9100,
      driverUrl: (json['driver_url'] ?? '').toString(),
      isCustomUserAdded: json['is_custom_user_added'] == true,
      driverVerified: json['driver_verified'] != false,
    );
  }
}

class DetectedPeripheralDevice {
  final String name;
  final String transport; // 'usb' | 'bluetooth' | 'tcp_lan'
  final String addressOrPath;
  final int port;
  final String vendorInfo;
  final bool pairedOrPermitted;

  const DetectedPeripheralDevice({
    required this.name,
    required this.transport,
    required this.addressOrPath,
    this.port = 0,
    this.vendorInfo = '',
    this.pairedOrPermitted = false,
  });
}

class PrintJobRecord {
  final String jobId;
  final String title;
  final String targetDeviceId;
  final String protocol;
  final String status; // 'queued' | 'dispatched' | 'completed' | 'failed'
  final DateTime createdAt;

  const PrintJobRecord({
    required this.jobId,
    required this.title,
    required this.targetDeviceId,
    required this.protocol,
    required this.status,
    required this.createdAt,
  });
}

class HardwareDiagnosticResult {
  final bool healthy;
  final String summary;
  final List<String> stepByStepGuide;
  final DateTime diagnosedAt;

  const HardwareDiagnosticResult({
    required this.healthy,
    required this.summary,
    required this.stepByStepGuide,
    required this.diagnosedAt,
  });
}

/// Serviço 18 — Inteligência de Hardwares, Periféricos, Drivers, Balanças, Impressoras & Fila Remota.
class InteligenceHardwaresService extends ChangeNotifier {
  static const MethodChannel _hwChannel =
      MethodChannel('nexus.classificados/hardware');
  static const String _customCatalogPrefsKey = 'omni_custom_hardware_catalog_v1';
  static const String _voiceGuidePrefsKey = 'omni_hw_voice_guide_enabled_v1';
  static const String _visualGuidePrefsKey = 'omni_hw_visual_guide_enabled_v1';

  static const List<HardwareDeviceProfile> builtInCatalog = [
    HardwareDeviceProfile(
      id: 'hw_epson_tmt20x',
      brand: 'Epson',
      model: 'TM-T20X',
      category: HardwareDeviceCategory.printerThermalEscPos,
      connectionType: 'tcp',
      protocol: 'esc_pos',
      port: 9100,
      driverUrl: 'https://epson.com/Support/Point-of-Sale/Thermal-Printers/Epson-TM-T20X/s/SPT_C31CH26032',
    ),
    HardwareDeviceProfile(
      id: 'hw_elgin_i9',
      brand: 'Elgin',
      model: 'i9 Full',
      category: HardwareDeviceCategory.printerThermalEscPos,
      connectionType: 'usb',
      protocol: 'esc_pos',
      port: 9100,
      driverUrl: 'https://www.elgin.com.br/automacao/suporte/downloads',
    ),
    HardwareDeviceProfile(
      id: 'hw_bematech_mp4200',
      brand: 'Bematech',
      model: 'MP-4200 TH',
      category: HardwareDeviceCategory.printerThermalEscPos,
      connectionType: 'tcp',
      protocol: 'esc_pos',
      port: 9100,
      driverUrl: 'https://bematechpartners.com.br/downloads/',
    ),
    HardwareDeviceProfile(
      id: 'hw_zebra_zd220',
      brand: 'Zebra',
      model: 'ZD220 / GC420t',
      category: HardwareDeviceCategory.printerLabelZplEpl,
      connectionType: 'tcp',
      protocol: 'zpl',
      port: 9100,
      driverUrl: 'https://www.zebra.com/us/en/support-downloads/printers/desktop/zd220t.html',
    ),
    HardwareDeviceProfile(
      id: 'hw_toledo_prix4',
      brand: 'Toledo do Brasil',
      model: 'Prix 4 Uno / Prix 3 Fit',
      category: HardwareDeviceCategory.scaleDigital,
      connectionType: 'serial',
      protocol: 'toledo_p05',
      port: 9600,
      driverUrl: 'https://www.toledobrasil.com/suporte/downloads',
    ),
    HardwareDeviceProfile(
      id: 'hw_gertec_ppc930',
      brand: 'Gertec',
      model: 'PPC930 Pinpad TEF',
      category: HardwareDeviceCategory.pinpadTefPos,
      connectionType: 'usb',
      protocol: 'tef',
      driverUrl: 'https://www.gertec.com.br/suporte/downloads/',
    ),
    HardwareDeviceProfile(
      id: 'hw_honeywell_1470g',
      brand: 'Honeywell',
      model: 'Voyager XP 1470g',
      category: HardwareDeviceCategory.barcodeQrScanner,
      connectionType: 'bluetooth',
      protocol: 'hid',
      driverUrl: 'https://sps.honeywell.com/us/en/support/productivity/barcode-scanners',
    ),
    HardwareDeviceProfile(
      id: 'hw_controlid_idclass',
      brand: 'Control iD',
      model: 'iDClass / iDBox',
      category: HardwareDeviceCategory.turnstileTimeclock,
      connectionType: 'tcp',
      protocol: 'http_api',
      port: 80,
      driverUrl: 'https://www.controlid.com.br/suporte/',
    ),
  ];

  final BackendsService _backends;
  final FiscalPrinterService _fiscalPrinter;
  final OmniVoiceSynthesisService _voiceService;
  final SegmentContextService _segmentContext;

  final List<HardwareDeviceProfile> _customDevices = [];
  final List<DetectedPeripheralDevice> _detectedPeripherals = [];
  final List<PrintJobRecord> _printQueue = [];

  bool _voiceStepGuideEnabled = true;
  bool _visualStepGuideEnabled = true;
  bool _scanning = false;
  double _lastScaleWeightKg = 0.0;
  double _tareWeightKg = 0.0;
  HardwareDiagnosticResult? _lastDiagnostic;

  InteligenceHardwaresService({
    required BackendsService backends,
    required FiscalPrinterService fiscalPrinter,
    required OmniVoiceSynthesisService voiceService,
    required SegmentContextService segmentContext,
  })  : _backends = backends,
        _fiscalPrinter = fiscalPrinter,
        _voiceService = voiceService,
        _segmentContext = segmentContext;

  List<HardwareDeviceProfile> get allCatalogDevices =>
      List.unmodifiable([...builtInCatalog, ..._customDevices]);
  List<HardwareDeviceProfile> get customDevices =>
      List.unmodifiable(_customDevices);
  List<DetectedPeripheralDevice> get detectedPeripherals =>
      List.unmodifiable(_detectedPeripherals);
  List<PrintJobRecord> get printQueue => List.unmodifiable(_printQueue);
  bool get voiceStepGuideEnabled => _voiceStepGuideEnabled;
  bool get visualStepGuideEnabled => _visualStepGuideEnabled;
  bool get scanning => _scanning;
  double get lastScaleWeightKg => _lastScaleWeightKg;
  double get tareWeightKg => _tareWeightKg;
  HardwareDiagnosticResult? get lastDiagnostic => _lastDiagnostic;

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _voiceStepGuideEnabled = prefs.getBool(_voiceGuidePrefsKey) ?? true;
      _visualStepGuideEnabled = prefs.getBool(_visualGuidePrefsKey) ?? true;
      final raw = prefs.getString(_customCatalogPrefsKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw);
        if (list is List) {
          _customDevices
            ..clear()
            ..addAll(
              list.whereType<Map>().map(
                    (e) => HardwareDeviceProfile.fromJson(
                      Map<String, dynamic>.from(e),
                    ),
                  ),
            );
        }
      }
      final remote = await _backends.getHardwareCatalog();
      if (remote['success'] == true &&
          remote['data'] is Map &&
          (remote['data'] as Map)['custom_devices'] is List) {
        final serverList = (remote['data'] as Map)['custom_devices'] as List;
        for (final rawItem in serverList.whereType<Map>()) {
          final prof = HardwareDeviceProfile.fromJson(
            Map<String, dynamic>.from(rawItem),
          );
          if (_customDevices.every((d) => d.id != prof.id)) {
            _customDevices.add(prof);
          }
        }
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setGuidancePreferences({
    bool? voiceEnabled,
    bool? visualEnabled,
  }) async {
    _voiceStepGuideEnabled = voiceEnabled ?? _voiceStepGuideEnabled;
    _visualStepGuideEnabled = visualEnabled ?? _visualStepGuideEnabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_voiceGuidePrefsKey, _voiceStepGuideEnabled);
      await prefs.setBool(_visualGuidePrefsKey, _visualStepGuideEnabled);
    } catch (_) {}
    notifyListeners();
  }

  /// Permite que o próprio usuário/estabelecimento cadastre marcas, modelos, portas e drivers novos.
  Future<HardwareDeviceProfile> registerCustomHardwareProfile({
    required String brand,
    required String model,
    required HardwareDeviceCategory category,
    required String connectionType,
    required String protocol,
    String hostOrAddress = '',
    int port = 9100,
    String driverUrl = '',
  }) async {
    final profile = HardwareDeviceProfile(
      id: 'hw_custom_${DateTime.now().millisecondsSinceEpoch}',
      brand: brand.trim(),
      model: model.trim(),
      category: category,
      connectionType: connectionType.trim(),
      protocol: protocol.trim(),
      hostOrAddress: hostOrAddress.trim(),
      port: port,
      driverUrl: driverUrl.trim(),
      isCustomUserAdded: true,
      driverVerified: driverUrl.trim().startsWith('https://'),
    );
    _customDevices.insert(0, profile);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _customCatalogPrefsKey,
        jsonEncode(_customDevices.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
    await _backends.saveCustomHardwareProfile(profile.toJson());
    notifyListeners();
    return profile;
  }

  /// Varre periféricos USB, Bluetooth pareados e portas TCP comuns em rede local.
  Future<List<DetectedPeripheralDevice>> autoDetectPeripherals({
    List<String> probeHosts = const [],
  }) async {
    _scanning = true;
    notifyListeners();
    final found = <DetectedPeripheralDevice>[];

    try {
      if (!kIsWeb && Platform.isAndroid) {
        try {
          final usbList = await _hwChannel.invokeMethod<List<dynamic>>(
            'listUsbDevices',
          );
          if (usbList != null) {
            for (final item in usbList.whereType<Map>()) {
              final m = Map<String, dynamic>.from(item);
              found.add(
                DetectedPeripheralDevice(
                  name: (m['product_name'] ?? 'Dispositivo USB').toString(),
                  transport: 'usb',
                  addressOrPath: (m['device_name'] ?? '').toString(),
                  vendorInfo:
                      'VID:${m['vendor_id']} PID:${m['product_id']} ${(m['manufacturer_name'] ?? '')}',
                  pairedOrPermitted: m['has_permission'] == true,
                ),
              );
            }
          }
        } catch (_) {}

        try {
          final btList = await _hwChannel.invokeMethod<List<dynamic>>(
            'listBluetoothDevices',
          );
          if (btList != null) {
            for (final item in btList.whereType<Map>()) {
              final m = Map<String, dynamic>.from(item);
              found.add(
                DetectedPeripheralDevice(
                  name: (m['name'] ?? 'Bluetooth Peripheral').toString(),
                  transport: 'bluetooth',
                  addressOrPath: (m['address'] ?? '').toString(),
                  vendorInfo: 'Bluetooth Pareado',
                  pairedOrPermitted: true,
                ),
              );
            }
          }
        } catch (_) {}
      }

      // Testa hosts TCP informados ou configurados no catálogo
      final hostsToProbe = <String>{
        ...probeHosts.where((h) => h.trim().isNotEmpty),
        ...allCatalogDevices
            .where((d) => d.connectionType == 'tcp' && d.hostOrAddress.isNotEmpty)
            .map((d) => d.hostOrAddress),
      };

      for (final host in hostsToProbe) {
        for (final port in const [9100, 631]) {
          final reachable = await _probeTcpSocket(host, port);
          if (reachable) {
            found.add(
              DetectedPeripheralDevice(
                name: 'Impressora/Periférico Rede ($host:$port)',
                transport: 'tcp_lan',
                addressOrPath: host,
                port: port,
                vendorInfo: port == 9100 ? 'RAW ESC/POS / ZPL' : 'IPP',
                pairedOrPermitted: true,
              ),
            );
          }
        }
      }
    } finally {
      _detectedPeripherals
        ..clear()
        ..addAll(found);
      _scanning = false;
      notifyListeners();
    }
    return detectedPeripherals;
  }

  Future<bool> _probeTcpSocket(String host, int port) async {
    try {
      final sock = await Socket.connect(
        host,
        port,
        timeout: const Duration(milliseconds: 900),
      );
      await sock.close();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Diagnóstico comportamental completo com guia passo a passo (visual e voz opcional).
  Future<HardwareDiagnosticResult> runBehavioralDiagnosis(
    HardwareDeviceProfile device, {
    bool speakGuide = true,
  }) async {
    final steps = <String>[];
    bool ok = true;

    steps.add(
      '1. Verifique alimentação elétrica e cabo/pareamento (${device.connectionType.toUpperCase()}) do equipamento ${device.brand} ${device.model}.',
    );

    if (device.connectionType == 'tcp' || device.connectionType == 'wifi_ipp') {
      if (device.hostOrAddress.trim().isEmpty) {
        ok = false;
        steps.add(
          '2. IP não configurado: acesse as configurações do hardware e informe o endereço IP local e a porta (${device.port}).',
        );
      } else {
        final connected = await _probeTcpSocket(device.hostOrAddress, device.port);
        if (connected) {
          steps.add(
            '2. Conexão TCP confirmada com ${device.hostOrAddress}:${device.port}.',
          );
        } else {
          ok = false;
          steps.add(
            '2. Falha ao alcançar ${device.hostOrAddress}:${device.port}. Confirme se aparelho e equipamento estão no mesmo Wi-Fi/rede local.',
          );
        }
      }
    } else if (device.connectionType == 'usb') {
      final usbDetected = _detectedPeripherals.any((p) => p.transport == 'usb');
      if (!usbDetected && !kIsWeb && Platform.isAndroid) {
        ok = false;
        steps.add(
          '2. Nenhum cabo OTG/USB detectado. Conecte o adaptador OTG e aceite a permissão USB na tela.',
        );
      } else {
        steps.add('2. Interface USB verificada no barramento local.');
      }
    } else if (device.connectionType == 'bluetooth') {
      final btDetected =
          _detectedPeripherals.any((p) => p.transport == 'bluetooth');
      if (!btDetected) {
        ok = false;
        steps.add(
          '2. Pareie o equipamento via Bluetooth nas configurações do sistema (PIN padrão geralmente 0000 ou 1234).',
        );
      } else {
        steps.add('2. Dispositivo Bluetooth pareado encontrado.');
      }
    }

    steps.add(
      device.driverUrl.isNotEmpty
          ? '3. Driver oficial disponível para instalação/verificação em ${device.driverUrl}.'
          : '3. Comunicação direta por protocolo ${device.protocol.toUpperCase()} sem driver proprietário externo obrigatório.',
    );

    final summary = ok
        ? '${device.brand} ${device.model} pronto para operação no segmento ${_segmentContext.profile.displayName}.'
        : '${device.brand} ${device.model} requer atenção em um passo de conexão.';

    _lastDiagnostic = HardwareDiagnosticResult(
      healthy: ok,
      summary: summary,
      stepByStepGuide: steps,
      diagnosedAt: DateTime.now(),
    );

    if (speakGuide && _voiceStepGuideEnabled) {
      final speech = '$summary ${steps.join(' ')}';
      await _voiceService.speakIncomingMessage(
        messageId: 'hw_diag_${DateTime.now().millisecondsSinceEpoch}',
        text: speech,
        source: 'preview',
        forcePreview: true,
        testPaidIfConfigured: _voiceService.config.isPaidReady,
      );
    }

    notifyListeners();
    return _lastDiagnostic!;
  }

  Future<bool> openDriverInstaller(HardwareDeviceProfile device) async {
    final rawUrl = device.driverUrl.trim();
    if (rawUrl.isEmpty) return false;
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return false;
    }
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void tareScale() {
    _tareWeightKg = _lastScaleWeightKg;
    notifyListeners();
  }

  double readScaleNetWeightKg({double? rawSensorWeightKg}) {
    if (rawSensorWeightKg != null) {
      _lastScaleWeightKg = rawSensorWeightKg;
      notifyListeners();
    }
    return (_lastScaleWeightKg - _tareWeightKg).clamp(0.0, 99999.0);
  }

  /// "Enviar para impressão" — imprime local via TCP ESC/POS, Spooler HTML ou fila remota PHP/RTDB.
  Future<PrintJobRecord> sendToPrint({
    required String title,
    required String contentTextOrEscPos,
    HardwareDeviceProfile? targetDevice,
    String tenantOrUserId = 'default_user',
    bool htmlPrintFallback = false,
  }) async {
    final jobId = 'prt_${DateTime.now().millisecondsSinceEpoch}';
    final protocol = targetDevice?.protocol ?? 'esc_pos';
    var status = 'queued';

    if (targetDevice != null &&
        targetDevice.connectionType == 'tcp' &&
        targetDevice.hostOrAddress.trim().isNotEmpty &&
        (protocol == 'esc_pos' || protocol == 'zpl' || protocol == 'epl')) {
      final ok = await _sendRawTcpPayload(
        host: targetDevice.hostOrAddress.trim(),
        port: targetDevice.port,
        content: contentTextOrEscPos,
        appendCutCommand: protocol == 'esc_pos',
      );
      status = ok ? 'completed' : 'queued';
    } else if (htmlPrintFallback) {
      final printed = await _fiscalPrinter.printViaAndroidPrintManager(
        title,
        '<html><body style="font-family:monospace;white-space:pre-wrap;padding:16px;">$contentTextOrEscPos</body></html>',
      );
      status = printed ? 'dispatched' : 'queued';
    }

    // Sempre registra/enfileira na fila remota (ideal para celular -> PC/caixa balcão)
    await _backends.dispatchRemotePrintJob({
      'job_id': jobId,
      'tenant_or_user_id': tenantOrUserId,
      'title': title,
      'device_id': targetDevice?.id ?? 'default_printer',
      'protocol': protocol,
      'payload': contentTextOrEscPos,
      'status': status,
    });
    await _backends.syncRtdb(
      PonteSincronizacaoService.pathHardwarePrintJob(tenantOrUserId, jobId),
      {
        'job_id': jobId,
        'title': title,
        'protocol': protocol,
        'status': status,
        'created_at_ms': DateTime.now().millisecondsSinceEpoch,
      },
    );

    final record = PrintJobRecord(
      jobId: jobId,
      title: title,
      targetDeviceId: targetDevice?.id ?? 'remote_queue',
      protocol: protocol,
      status: status,
      createdAt: DateTime.now(),
    );
    _printQueue.insert(0, record);
    notifyListeners();
    return record;
  }

  Future<bool> _sendRawTcpPayload({
    required String host,
    required int port,
    required String content,
    bool appendCutCommand = true,
  }) async {
    try {
      final sock = await Socket.connect(
        host,
        port,
        timeout: const Duration(seconds: 3),
      );
      final bytes = <int>[
        if (appendCutCommand) ...[0x1B, 0x40], // ESC @ Init
        ...utf8.encode('$content\n\n\n'),
        if (appendCutCommand) ...[0x1D, 0x56, 0x00], // GS V Full Cut
      ];
      sock.add(bytes);
      await sock.flush();
      await sock.close();
      return true;
    } catch (_) {
      return false;
    }
  }
}
