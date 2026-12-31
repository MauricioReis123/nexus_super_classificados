import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../core/modules/business_engines_module/business_engines_service.dart';
import '../core/modules/cash_register_module/cash_register_service.dart';
import 'segment_context_service.dart';

enum ExportFileFormat {
  csv,
  excelXml,
  pdf,
}

class ExportedReportArtifact {
  final ExportFileFormat format;
  final String filePath;
  final Uint8List bytes;
  final DateTime generatedAt;

  const ExportedReportArtifact({
    required this.format,
    required this.filePath,
    required this.bytes,
    required this.generatedAt,
  });
}

class SegmentKpiReport {
  final String segmentId;
  final String segmentName;
  final double grossRevenue;
  final double netCashBalance;
  final double projectedMonthlyRevenue;
  final int activeOrdersOrCases;
  final int lowStockAlertsCount;
  final int appointmentsCount;
  final DateTime generatedAt;

  const SegmentKpiReport({
    required this.segmentId,
    required this.segmentName,
    required this.grossRevenue,
    required this.netCashBalance,
    required this.projectedMonthlyRevenue,
    required this.activeOrdersOrCases,
    required this.lowStockAlertsCount,
    required this.appointmentsCount,
    required this.generatedAt,
  });
}

/// Serviço 16 — Relatórios, KPIs, Indicadores Financeiros/Operacionais/Tributários e Projeções.
class RelatoriosMetricasService extends ChangeNotifier {
  final BusinessEnginesService _businessEngines;
  final CashRegisterService _cashRegister;
  final SegmentContextService _segmentContext;

  SegmentKpiReport? _lastReport;

  RelatoriosMetricasService({
    required BusinessEnginesService businessEngines,
    required CashRegisterService cashRegister,
    required SegmentContextService segmentContext,
  })  : _businessEngines = businessEngines,
        _cashRegister = cashRegister,
        _segmentContext = segmentContext;

  SegmentKpiReport? get lastReport => _lastReport;

  SegmentKpiReport buildCurrentReport({
    double extraRevenue = 0.0,
    int activeOrdersCount = 0,
  }) {
    final dre = _cashRegister.generateDre();
    final bi = _businessEngines.buildAnalyticsSnapshot();
    final grossRevenue = dre.grossRevenue + extraRevenue;
    final netBalance = dre.netProfit + extraRevenue;
    final projection = netBalance * 1.15;
    _lastReport = SegmentKpiReport(
      segmentId: _segmentContext.profile.segmentId,
      segmentName: _segmentContext.profile.displayName,
      grossRevenue: grossRevenue,
      netCashBalance: netBalance,
      projectedMonthlyRevenue: projection > 0 ? projection : grossRevenue,
      activeOrdersOrCases: activeOrdersCount,
      lowStockAlertsCount: bi.lowStockItemsCount,
      appointmentsCount: bi.totalAppointments,
      generatedAt: DateTime.now(),
    );
    notifyListeners();
    return _lastReport!;
  }

  Future<ExportedReportArtifact> exportReport({
    required ExportFileFormat format,
    required List<List<String>> rows,
    String title = 'Relatório Gerencial Matriz',
  }) async {
    const headers = ['Indicador', 'Valor', 'Observação'];
    final mappedRows = rows
        .map(
          (r) => <String, dynamic>{
            headers[0]: r.isNotEmpty ? r[0] : '',
            headers[1]: r.length > 1 ? r[1] : '',
            headers[2]: r.length > 2 ? r[2] : '',
          },
        )
        .toList();
    final fullTitle = '$title • ${_segmentContext.profile.displayName}';
    final Uint8List bytes;
    final String ext;
    switch (format) {
      case ExportFileFormat.csv:
        bytes = Uint8List.fromList(
          utf8.encode(_businessEngines.exportReportCsv(mappedRows)),
        );
        ext = 'csv';
        break;
      case ExportFileFormat.excelXml:
        bytes = Uint8List.fromList(
          utf8.encode(
            _businessEngines.exportReportExcelXml(
              mappedRows,
              sheetName: 'Relatorio',
            ),
          ),
        );
        ext = 'xls';
        break;
      case ExportFileFormat.pdf:
        bytes = _businessEngines.exportReportPdfBytes(fullTitle, mappedRows);
        ext = 'pdf';
        break;
    }

    String filePath = '';
    try {
      final dir = await getApplicationDocumentsDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final file = File('${dir.path}/relatorio_nexus_$ts.$ext');
      await file.writeAsBytes(bytes, flush: true);
      filePath = file.path;
    } catch (_) {}

    return ExportedReportArtifact(
      format: format,
      filePath: filePath,
      bytes: bytes,
      generatedAt: DateTime.now(),
    );
  }
}
