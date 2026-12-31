import 'dart:typed_data';
import '../matriz_module_contract.dart';

enum AppointmentStatus {
  scheduled,
  confirmed,
  completed,
  cancelled,
}

class AppointmentSlot {
  final String appointmentId;
  final String title;
  final String resourceId;
  final String customerName;
  final DateTime startAt;
  final DateTime endAt;
  final AppointmentStatus status;
  final bool blockedSlot;
  final String? recurrenceRule; // DAILY | WEEKLY | MONTHLY

  const AppointmentSlot({
    required this.appointmentId,
    required this.title,
    this.resourceId = 'recurso_padrao',
    this.customerName = '',
    required this.startAt,
    required this.endAt,
    this.status = AppointmentStatus.scheduled,
    this.blockedSlot = false,
    this.recurrenceRule,
  });
}

class InventoryItem {
  final String sku;
  final String name;
  final String unit;
  final double quantityOnHand;
  final double minThreshold;
  final double unitCost;

  const InventoryItem({
    required this.sku,
    required this.name,
    this.unit = 'un',
    required this.quantityOnHand,
    this.minThreshold = 5.0,
    this.unitCost = 0.0,
  });

  bool get isLowStock => quantityOnHand <= minThreshold;

  InventoryItem adjust(double delta) => InventoryItem(
        sku: sku,
        name: name,
        unit: unit,
        quantityOnHand: (quantityOnHand + delta).clamp(0.0, 1000000.0),
        minThreshold: minThreshold,
        unitCost: unitCost,
      );
}

class TechnicalBomComponent {
  final String componentSku;
  final double quantityPerUnit;

  const TechnicalBomComponent({
    required this.componentSku,
    required this.quantityPerUnit,
  });
}

class TechnicalRecipeBom {
  final String productSku;
  final String productName;
  final List<TechnicalBomComponent> components;

  const TechnicalRecipeBom({
    required this.productSku,
    required this.productName,
    required this.components,
  });
}

class CouponRule {
  final String code;
  final double discountPercent;
  final double fixedDiscount;
  final double minOrderValue;
  final DateTime expiresAt;
  final bool active;

  const CouponRule({
    required this.code,
    this.discountPercent = 0.0,
    this.fixedDiscount = 0.0,
    this.minOrderValue = 0.0,
    required this.expiresAt,
    this.active = true,
  });
}

class DynamicThemeBrandConfig {
  final String brandTitle;
  final String primaryHex;
  final String accentHex;
  final String fontFamily;
  final String themeMode;

  const DynamicThemeBrandConfig({
    required this.brandTitle,
    required this.primaryHex,
    required this.accentHex,
    required this.fontFamily,
    required this.themeMode,
  });

  Map<String, dynamic> toJson() => {
        'brand_title': brandTitle,
        'primary_hex': primaryHex,
        'accent_hex': accentHex,
        'font_family': fontFamily,
        'theme_mode': themeMode,
      };
}

class AnalyticalDashboardSnapshot {
  final int totalAppointments;
  final int lowStockItemsCount;
  final double inventoryTotalCostValue;
  final double loyaltyPointsIssued;
  final double totalCashbackGranted;
  final DateTime generatedAt;

  const AnalyticalDashboardSnapshot({
    required this.totalAppointments,
    required this.lowStockItemsCount,
    required this.inventoryTotalCostValue,
    required this.loyaltyPointsIssued,
    required this.totalCashbackGranted,
    required this.generatedAt,
  });
}

abstract class BusinessEnginesContract extends MatrizCoreModuleContract {
  List<AppointmentSlot> get appointments;
  List<InventoryItem> get inventory;
  List<InventoryItem> get lowStockAlerts;
  List<TechnicalRecipeBom> get recipes;
  DynamicThemeBrandConfig get dynamicThemeConfig;

  Future<AppointmentSlot?> scheduleAppointment(AppointmentSlot slot);
  void upsertInventoryItem(InventoryItem item);
  void registerTechnicalBom(TechnicalRecipeBom bom);
  bool deductStockByBom(String productSku, {double quantitySold = 1.0});

  double applyCouponAndCalculatePrice({
    required double basePrice,
    String? couponCode,
    double dynamicDemandMultiplier = 1.0,
  });
  ({double cashbackAmount, int loyaltyPoints}) grantCashbackAndLoyalty(
    String customerId,
    double orderTotal,
  );

  AnalyticalDashboardSnapshot buildAnalyticsSnapshot();
  String exportReportCsv(List<Map<String, dynamic>> rows);
  String exportReportExcelXml(List<Map<String, dynamic>> rows, {String sheetName = 'Matriz'});
  Uint8List exportReportPdfBytes(String title, List<Map<String, dynamic>> rows);
  Future<String?> saveExportBundle(String baseName, List<Map<String, dynamic>> rows);
}
