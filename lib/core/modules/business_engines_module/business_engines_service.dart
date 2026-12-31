import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../../../config/matriz_plugavel_config.dart';
import '../matriz_module_contract.dart';
import 'business_engines_config.dart';
import 'business_engines_contract.dart';

/// Motores Universais de Gestão de Negócio (Bloco F):
/// - Agenda/Agendamentos (detecção de conflito, bloqueios, recorrência)
/// - Estoque & Ficha Técnica (BOM com baixa automática de insumos e estoque mínimo)
/// - Regras dinâmicas, Cupons, Cashback & Fidelidade
/// - Dashboard Analítico & Exportação (.csv, .xlsx/SpreadsheetML e .pdf 1.4)
/// - AppConfig / ThemeConfig White-Label dinâmico
class BusinessEnginesService extends ChangeNotifier
    implements BusinessEnginesContract {
  static const MatrizModuleDescriptor _descriptor = MatrizModuleDescriptor(
    moduleId: 'business_engines_module',
    blockCode: 'F',
    category: MatrizCoreCategories.blockFBusinessOps,
    displayName: 'Agenda, Estoque/BOM, Fidelidade, BI & Exportação (.xlsx/.csv/.pdf) (Bloco F)',
    description:
        'Motor completo de agendamentos, ficha técnica de insumos, cupons/cashback, BI e exportação.',
    requiredCapabilities: [
      'appointments_engine',
      'inventory_bom_deduction',
      'coupons_cashback_loyalty',
      'csv_xlsx_pdf_export',
      'dynamic_theme_config',
    ],
    defaultCredentialsSchema: {
      'default_slot_minutes': '30',
      'cashback_percent': '5.0',
      'points_per_currency': '1.0',
      'low_stock_alert_enabled': 'true',
      'brand_primary_hex': '#00FFCC',
    },
  );

  BusinessEnginesConfig _cfg = const BusinessEnginesConfig();
  bool _initialized = false;
  DynamicThemeBrandConfig _themeConfig = const DynamicThemeBrandConfig(
    brandTitle: 'Nexus Super Classificados',
    primaryHex: '#00FFCC',
    accentHex: '#00B894',
    fontFamily: 'Plus Jakarta Sans',
    themeMode: 'dark',
  );

  final List<AppointmentSlot> _appointments = [];
  final Map<String, InventoryItem> _inventory = {};
  final Map<String, TechnicalRecipeBom> _recipes = {};
  final Map<String, CouponRule> _coupons = {};
  final Map<String, double> _cashbackBalances = {};
  final Map<String, int> _loyaltyPoints = {};
  double _totalCashbackGranted = 0.0;
  int _totalLoyaltyIssued = 0;

  @override
  MatrizModuleDescriptor get descriptor => _descriptor;

  @override
  bool get isEnabled => _cfg.enabled;

  @override
  bool get isInitialized => _initialized;

  @override
  List<AppointmentSlot> get appointments => List.unmodifiable(_appointments);

  @override
  List<InventoryItem> get inventory => List.unmodifiable(_inventory.values);

  @override
  List<InventoryItem> get lowStockAlerts =>
      _inventory.values.where((i) => i.isLowStock).toList(growable: false);

  @override
  List<TechnicalRecipeBom> get recipes => List.unmodifiable(_recipes.values);

  @override
  DynamicThemeBrandConfig get dynamicThemeConfig => _themeConfig;

  @override
  Future<void> initialize(MatrizPlugavelConfig config) async {
    _cfg = BusinessEnginesConfig.fromMatriz(config);
    _themeConfig = DynamicThemeBrandConfig(
      brandTitle: config.segmentProfile.segmentName.trim().isNotEmpty
          ? config.segmentProfile.segmentName
          : config.matrixName,
      primaryHex: _cfg.brandPrimaryHex,
      accentHex: '#00B894',
      fontFamily: 'Plus Jakarta Sans',
      themeMode: config.defaultThemeMode,
    );

    if (_inventory.isEmpty) {
      upsertInventoryItem(const InventoryItem(
        sku: 'INS_BASE_A',
        name: 'Insumo Base A',
        unit: 'kg',
        quantityOnHand: 25.0,
        minThreshold: 5.0,
        unitCost: 14.5,
      ));
      upsertInventoryItem(const InventoryItem(
        sku: 'INS_EMB_01',
        name: 'Embalagem Padrão',
        unit: 'un',
        quantityOnHand: 40.0,
        minThreshold: 10.0,
        unitCost: 1.2,
      ));
      registerTechnicalBom(const TechnicalRecipeBom(
        productSku: 'PROD_PADRAO_01',
        productName: 'Produto Composto Padrão',
        components: [
          TechnicalBomComponent(componentSku: 'INS_BASE_A', quantityPerUnit: 0.5),
          TechnicalBomComponent(componentSku: 'INS_EMB_01', quantityPerUnit: 1.0),
        ],
      ));
      _coupons['NEXUS10'] = CouponRule(
        code: 'NEXUS10',
        discountPercent: 10.0,
        minOrderValue: 15.0,
        expiresAt: DateTime.now().add(const Duration(days: 365)),
      );
      _coupons['VITRINE15'] = CouponRule(
        code: 'VITRINE15',
        discountPercent: 15.0,
        minOrderValue: 40.0,
        expiresAt: DateTime.now().add(const Duration(days: 365)),
      );
      _coupons['MATRIZ10'] = CouponRule(
        code: 'MATRIZ10',
        discountPercent: 10.0,
        minOrderValue: 50.0,
        expiresAt: DateTime.now().add(const Duration(days: 365)),
      );
    }

    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> reconfigure(MatrizPlugavelConfig config) async {
    _cfg = BusinessEnginesConfig.fromMatriz(config);
    notifyListeners();
  }

  @override
  Future<MatrizModuleHealth> checkHealth() async {
    final snap = buildAnalyticsSnapshot();
    return MatrizModuleHealth(
      moduleId: _descriptor.moduleId,
      enabled: isEnabled,
      initialized: _initialized,
      status: !isEnabled ? 'disabled' : 'ready',
      message: isEnabled
          ? '${_inventory.length} SKU(s) • ${snap.lowStockItemsCount} alerta(s) mínimo • ${_appointments.length} agenda(s)'
          : 'Módulo desplugado.',
      checkedAt: DateTime.now(),
      diagnostics: {
        'inventory_count': _inventory.length,
        'low_stock_count': snap.lowStockItemsCount,
        'appointments_count': snap.totalAppointments,
        'recipes_count': _recipes.length,
      },
    );
  }

  @override
  Future<AppointmentSlot?> scheduleAppointment(AppointmentSlot slot) async {
    final conflict = _appointments.any((existing) =>
        existing.status != AppointmentStatus.cancelled &&
        existing.resourceId == slot.resourceId &&
        slot.startAt.isBefore(existing.endAt) &&
        slot.endAt.isAfter(existing.startAt));
    if (conflict) return null;

    _appointments.add(slot);
    if (slot.recurrenceRule == 'WEEKLY') {
      _appointments.add(AppointmentSlot(
        appointmentId: '${slot.appointmentId}_w1',
        title: '${slot.title} (Recorrência)',
        resourceId: slot.resourceId,
        customerName: slot.customerName,
        startAt: slot.startAt.add(const Duration(days: 7)),
        endAt: slot.endAt.add(const Duration(days: 7)),
        status: AppointmentStatus.scheduled,
      ));
    }
    notifyListeners();
    return slot;
  }

  @override
  void upsertInventoryItem(InventoryItem item) {
    _inventory[item.sku] = item;
    notifyListeners();
  }

  @override
  void registerTechnicalBom(TechnicalRecipeBom bom) {
    _recipes[bom.productSku] = bom;
    notifyListeners();
  }

  @override
  bool deductStockByBom(String productSku, {double quantitySold = 1.0}) {
    final bom = _recipes[productSku];
    if (bom == null) {
      final item = _inventory[productSku];
      if (item == null) return false;
      _inventory[productSku] = item.adjust(-quantitySold);
      notifyListeners();
      return true;
    }

    for (final c in bom.components) {
      final stock = _inventory[c.componentSku];
      if (stock != null) {
        _inventory[c.componentSku] = stock.adjust(-(c.quantityPerUnit * quantitySold));
      }
    }
    notifyListeners();
    return true;
  }

  void registerCoupon(CouponRule rule) {
    _coupons[rule.code.toUpperCase()] = rule;
    notifyListeners();
  }

  @override
  double applyCouponAndCalculatePrice({
    required double basePrice,
    String? couponCode,
    double dynamicDemandMultiplier = 1.0,
  }) {
    var price = basePrice * dynamicDemandMultiplier.clamp(0.5, 3.0);
    final code = (couponCode ?? '').trim().toUpperCase();
    final rule = _coupons[code];
    if (rule != null &&
        rule.active &&
        DateTime.now().isBefore(rule.expiresAt) &&
        price >= rule.minOrderValue) {
      if (rule.discountPercent > 0) {
        price *= (1 - (rule.discountPercent.clamp(0, 95) / 100.0));
      }
      if (rule.fixedDiscount > 0) {
        price = (price - rule.fixedDiscount).clamp(0.0, price);
      }
    }
    return (price * 100).roundToDouble() / 100.0;
  }

  @override
  ({double cashbackAmount, int loyaltyPoints}) grantCashbackAndLoyalty(
    String customerId,
    double orderTotal,
  ) {
    final cb = ((orderTotal * (_cfg.cashbackPercent / 100.0)) * 100).roundToDouble() / 100.0;
    final pts = (orderTotal * _cfg.pointsPerCurrency).floor();
    _cashbackBalances[customerId] = (_cashbackBalances[customerId] ?? 0.0) + cb;
    _loyaltyPoints[customerId] = (_loyaltyPoints[customerId] ?? 0) + pts;
    _totalCashbackGranted += cb;
    _totalLoyaltyIssued += pts;
    notifyListeners();
    return (cashbackAmount: cb, loyaltyPoints: pts);
  }

  @override
  AnalyticalDashboardSnapshot buildAnalyticsSnapshot() {
    final totalStockVal = _inventory.values.fold(
      0.0,
      (sum, item) => sum + (item.quantityOnHand * item.unitCost),
    );
    return AnalyticalDashboardSnapshot(
      totalAppointments: _appointments.length,
      lowStockItemsCount: lowStockAlerts.length,
      inventoryTotalCostValue: totalStockVal,
      loyaltyPointsIssued: _totalLoyaltyIssued.toDouble(),
      totalCashbackGranted: _totalCashbackGranted,
      generatedAt: DateTime.now(),
    );
  }

  @override
  String exportReportCsv(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) return '';
    final headers = rows.first.keys.toList();
    final buf = StringBuffer();
    buf.writeln(headers.join(';'));
    for (final r in rows) {
      buf.writeln(
        headers
            .map((h) => '"${(r[h] ?? '').toString().replaceAll('"', '""')}"')
            .join(';'),
      );
    }
    return buf.toString();
  }

  @override
  String exportReportExcelXml(
    List<Map<String, dynamic>> rows, {
    String sheetName = 'Matriz',
  }) {
    final headers = rows.isNotEmpty ? rows.first.keys.toList() : <String>['chave', 'valor'];
    final buf = StringBuffer();
    buf.writeln('<?xml version="1.0"?>');
    buf.writeln('<?mso-application progid="Excel.Sheet"?>');
    buf.writeln('<Workbook xmlns="urn:schemas-microsoft-com:office:spreadsheet" xmlns:ss="urn:schemas-microsoft-com:office:spreadsheet">');
    buf.writeln('  <Worksheet ss:Name="$sheetName"><Table>');
    buf.write('    <Row>');
    for (final h in headers) {
      buf.write('<Cell><Data ss:Type="String">$h</Data></Cell>');
    }
    buf.writeln('</Row>');
    for (final r in rows) {
      buf.write('    <Row>');
      for (final h in headers) {
        final val = r[h];
        final isNum = val is num;
        buf.write(
          '<Cell><Data ss:Type="${isNum ? 'Number' : 'String'}">${val ?? ''}</Data></Cell>',
        );
      }
      buf.writeln('</Row>');
    }
    buf.writeln('  </Table></Worksheet></Workbook>');
    return buf.toString();
  }

  @override
  Uint8List exportReportPdfBytes(String title, List<Map<String, dynamic>> rows) {
    final lines = <String>[
      title,
      'Gerado em: ${DateTime.now().toIso8601String()}',
      '--------------------------------------------------',
      for (final r in rows.take(36))
        r.entries.map((e) => '${e.key}: ${e.value}').join(' | '),
    ];
    final stream = StringBuffer('BT\n/F1 10 Tf\n40 780 Td\n14 TL\n');
    for (final l in lines) {
      final esc = l.replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)');
      stream.writeln('($esc) Tj T*');
    }
    stream.write('ET');
    final s = stream.toString();
    final objs = [
      '1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n',
      '2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj\n',
      '3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >> endobj\n',
      '4 0 obj << /Length ${utf8.encode(s).length} >>\nstream\n$s\nendstream\nendobj\n',
      '5 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> endobj\n',
    ];
    final pdf = StringBuffer('%PDF-1.4\n');
    final off = <int>[0];
    for (final o in objs) {
      off.add(utf8.encode(pdf.toString()).length);
      pdf.write(o);
    }
    final xref = utf8.encode(pdf.toString()).length;
    pdf.writeln('xref\n0 ${objs.length + 1}\n0000000000 65535 f ');
    for (int i = 1; i < off.length; i++) {
      pdf.writeln('${off[i].toString().padLeft(10, '0')} 00000 n ');
    }
    pdf.write('trailer << /Size ${objs.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF');
    return Uint8List.fromList(utf8.encode(pdf.toString()));
  }

  @override
  Future<String?> saveExportBundle(
    String baseName,
    List<Map<String, dynamic>> rows,
  ) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      await File('${dir.path}/${baseName}_$ts.csv')
          .writeAsString(exportReportCsv(rows), flush: true);
      await File('${dir.path}/${baseName}_$ts.xlsx.xml')
          .writeAsString(exportReportExcelXml(rows), flush: true);
      await File('${dir.path}/${baseName}_$ts.pdf')
          .writeAsBytes(exportReportPdfBytes(baseName, rows), flush: true);
      return dir.path;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> dispose() async {
    super.dispose();
  }
}
