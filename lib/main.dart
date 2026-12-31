import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'config/omni_theme.dart';
import 'providers/matriz_plugavel_controller.dart';
import 'providers/nexus_classifieds_provider.dart';
import 'providers/omni_driver_provider.dart';
import 'screens/home_screen.dart';
import 'services/ai_engine_service.dart';
import 'services/auth_service.dart';
import 'services/automacao_fluxos_service.dart';
import 'services/backend_service.dart';
import 'services/backends_service.dart';
import 'services/classifieds_creative_adapters_service.dart';
import 'services/classifieds_weather_service.dart';
import 'services/compilance_service.dart';
import 'services/driver_notification_service.dart';
import 'services/entitlements_and_billing_service.dart';
import 'services/firebase_service.dart';
import 'services/formularios_service.dart';
import 'services/help_service.dart';
import 'services/i18n_service.dart';
import 'services/inteligence_hardwares_service.dart';
import 'services/inteligence_marketing_service.dart';
import 'services/location_service.dart';
import 'services/media_player_service.dart';
import 'services/music_accessibility_engine.dart';
import 'services/payment_gateway_service.dart';
import 'services/pdf_service.dart';
import 'services/projeto_generico_matriz_core_service.dart';
import 'services/relatorios_metricas_service.dart';
import 'services/segment_context_service.dart';
import 'services/seguranca_acesso_service.dart';
import 'services/sql_service.dart';
import 'services/updates_service.dart';
import 'services/vision_service.dart';
import 'services/voice_synthesis_service.dart';
import 'tools/i18n.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final backendService = OmniBackendService();
  final firebaseService = OmniFirebaseService();
  final locationService = OmniLocationService();
  final notificationService = DriverNotificationService();
  final matrizController = MatrizPlugavelController();
  final authService = OmniAuthService();
  final voiceService = OmniVoiceSynthesisService();
  final visionService = OmniVisionService();

  await backendService.loadConfiguredDomain();
  await matrizController.initialize(backendService);
  final i18nController = I18nController(
    globalLocalizationService: matrizController.i18nGlobal,
  );
  await i18nController.initialize(matrizController.config);
  locationService.addListener(() {
    final cc = locationService.detectedCountryCode;
    if (cc != null && cc.isNotEmpty) {
      i18nController.syncFromGeolocation(
        countryCode: cc,
        countryName: locationService.detectedCountryName,
      );
    }
  });
  await firebaseService.initialize();
  try {
    FirebaseMessaging.onBackgroundMessage(omniFirebaseMessagingBackgroundHandler);
  } catch (_) {}
  await locationService.startTracking();

  // Camada Modular Unificada (Serviços 0..20)
  final segmentContextService = SegmentContextService();
  await segmentContextService.initialize(
    plugavelConfig: matrizController.config,
  );
  final backendsFacade = BackendsService(backendService);
  final i18nFacade = I18nService(
    toolsController: i18nController,
    globalLocalization: matrizController.i18nGlobal,
  );
  final sqlService = SqlService(
    offlineSync: matrizController.offlineSync,
    backends: backendsFacade,
  );
  final segurancaAcessoService = SegurancaAcessoService(
    authService: authService,
    rbacAudit: matrizController.rbacAudit,
    backends: backendsFacade,
  );
  final entitlementsService = EntitlementsAndBillingService(
    segmentContext: segmentContextService,
    security: segurancaAcessoService,
    backends: backendsFacade,
  );
  await entitlementsService.initialize(userId: '');

  final compilanceService = CompilanceService(
    backends: backendsFacade,
    segmentContext: segmentContextService,
    entitlements: entitlementsService,
    security: segurancaAcessoService,
  );
  await compilanceService.initialize(userId: '');

  final matrizCoreService = ProjetoGenericoMatrizCoreService(
    segmentContext: segmentContextService,
    backends: backendsFacade,
    sql: sqlService,
    security: segurancaAcessoService,
    firebase: firebaseService,
  );
  final mediaPlayerService = MediaPlayerService(matrizController.mediaCapturePlayer);
  final paymentGatewayService = PaymentGatewayService(
    backends: backendsFacade,
    splitService: matrizController.paymentSplit,
    fiscalPrinter: matrizController.fiscalPrinter,
    segmentContext: segmentContextService,
    security: segurancaAcessoService,
  );
  final aiEngineService = AiEngineService(
    orchestrator: matrizController.aiOrchestrator,
    visionService: visionService,
    segmentContext: segmentContextService,
    entitlements: entitlementsService,
    security: segurancaAcessoService,
    backends: backendsFacade,
  );
  await aiEngineService.initialize();

  final formulariosService = FormulariosService(segmentContextService);
  final updatesService = UpdatesService(backendsFacade);
  final helpService = HelpService(
    backends: backendsFacade,
    segmentContext: segmentContextService,
    entitlements: entitlementsService,
    security: segurancaAcessoService,
    voiceService: voiceService,
    locationService: locationService,
    notificationService: notificationService,
  );
  await helpService.initialize();

  final automacaoFluxosService = AutomacaoFluxosService(
    segmentContext: segmentContextService,
    sqlService: sqlService,
  );
  final relatoriosMetricasService = RelatoriosMetricasService(
    businessEngines: matrizController.businessEngines,
    cashRegister: matrizController.cashRegister,
    segmentContext: segmentContextService,
  );
  final inteligenceHardwaresService = InteligenceHardwaresService(
    backends: backendsFacade,
    fiscalPrinter: matrizController.fiscalPrinter,
    voiceService: voiceService,
    segmentContext: segmentContextService,
  );
  await inteligenceHardwaresService.initialize();

  final pdfService = PdfService(
    backends: backendsFacade,
    fiscalPrinter: matrizController.fiscalPrinter,
    scannerSignature: matrizController.scannerSignature,
    hardwaresService: inteligenceHardwaresService,
    segmentContext: segmentContextService,
    entitlements: entitlementsService,
  );
  final inteligenceMarketingService = InteligenceMarketingService(
    backends: backendsFacade,
    aiEngine: aiEngineService,
    segmentContext: segmentContextService,
    entitlements: entitlementsService,
    security: segurancaAcessoService,
  );

  // Motores Especializados Nexus Super Classificados
  final weatherService = ClassifiedsWeatherService(
    aerospace: matrizController.aerospaceSpace,
    location: locationService,
  );
  final creativeAdaptersService = ClassifiedsCreativeAdaptersService(
    musicStudio: matrizController.multimediaMusicStudio,
    businessEngines: matrizController.businessEngines,
    geoLogistics: matrizController.geoLogistics,
    hardwares: inteligenceHardwaresService,
    fiscalPrinter: matrizController.fiscalPrinter,
    weather: weatherService,
  );
  final musicAccessibilityEngine = MusicAccessibilityEngine();
  await musicAccessibilityEngine.initialize(
    notificationService: notificationService,
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: backendService),
        ChangeNotifierProvider.value(value: firebaseService),
        ChangeNotifierProvider.value(value: locationService),
        ChangeNotifierProvider.value(value: notificationService),
        ChangeNotifierProvider.value(value: matrizController),
        ChangeNotifierProvider.value(value: i18nController),
        Provider.value(value: backendsFacade),
        Provider.value(value: i18nFacade),
        ChangeNotifierProvider.value(value: segmentContextService),
        ChangeNotifierProvider.value(value: sqlService),
        ChangeNotifierProvider.value(value: segurancaAcessoService),
        ChangeNotifierProvider.value(value: entitlementsService),
        ChangeNotifierProvider.value(value: compilanceService),
        ChangeNotifierProvider.value(value: matrizCoreService),
        ChangeNotifierProvider.value(value: mediaPlayerService),
        ChangeNotifierProvider.value(value: paymentGatewayService),
        ChangeNotifierProvider.value(value: aiEngineService),
        ChangeNotifierProvider.value(value: formulariosService),
        ChangeNotifierProvider.value(value: updatesService),
        ChangeNotifierProvider.value(value: helpService),
        ChangeNotifierProvider.value(value: automacaoFluxosService),
        ChangeNotifierProvider.value(value: relatoriosMetricasService),
        ChangeNotifierProvider.value(value: inteligenceHardwaresService),
        ChangeNotifierProvider.value(value: pdfService),
        ChangeNotifierProvider.value(value: inteligenceMarketingService),
        ChangeNotifierProvider.value(value: weatherService),
        ChangeNotifierProvider.value(value: creativeAdaptersService),
        ChangeNotifierProvider.value(value: musicAccessibilityEngine),
        ChangeNotifierProvider(
          create: (_) => NexusClassifiedsProvider(
            backends: backendsFacade,
            locationService: locationService,
            firebaseService: firebaseService,
            notificationService: notificationService,
            securityService: segurancaAcessoService,
            paymentGateway: paymentGatewayService,
            weatherService: weatherService,
            creativeAdapters: creativeAdaptersService,
          ),
        ),
        ChangeNotifierProvider(
          create: (_) => OmniDriverProvider(
            backend: backendService,
            locationService: locationService,
            firebaseService: firebaseService,
            notificationService: notificationService,
            authService: authService,
            voiceService: voiceService,
          ),
        ),
      ],
      child: const NexusSuperClassificadosApp(),
    ),
  );
}

class NexusSuperClassificadosApp extends StatefulWidget {
  const NexusSuperClassificadosApp({super.key});

  @override
  State<NexusSuperClassificadosApp> createState() =>
      _NexusSuperClassificadosAppState();
}

class _NexusSuperClassificadosAppState
    extends State<NexusSuperClassificadosApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Ao minimizar, perder foco ou fechar o app, garante gravação imediata da sessão, aba e cenário completo
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      try {
        final provider = context.read<OmniDriverProvider>();
        unawaited(provider.updateDriverAppLifecycleState(false));
        unawaited(provider.persistStateNow());
      } catch (_) {}
      try {
        unawaited(
          context
              .read<MusicAccessibilityEngine>()
              .handleAppLifecycleChanged(false),
        );
      } catch (_) {}
      return;
    }

    // Ao abrir/retornar ao app, marca notificações acumuladas como vistas, zera o badge e reconcilia negociações/anúncios
    if (state == AppLifecycleState.resumed) {
      try {
        final provider = context.read<OmniDriverProvider>();
        unawaited(provider.updateDriverAppLifecycleState(true));
        if (provider.notificationService?.initialized == true) {
          unawaited(
            provider.markAllNotificationsAsSeen(
              clearInAppAlerts: false,
              clearSystemTray: true,
              forceCancelAll: true,
            ),
          );
        }
        if (provider.isAuthenticated) {
          unawaited(provider.reconcileRuntimeStateOnResume());
        }
      } catch (_) {
        try {
          final notifSvc = context.read<DriverNotificationService>();
          if (notifSvc.initialized) {
            unawaited(
              notifSvc.markAllNotificationsSeen(
                clearSystemTray: true,
                forceCancelAll: true,
              ),
            );
          }
        } catch (_) {}
      }
      try {
        unawaited(
          context
              .read<MusicAccessibilityEngine>()
              .handleAppLifecycleChanged(true),
        );
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final matrizCtrl = context.watch<MatrizPlugavelController>();
    final i18nCtrl = context.watch<I18nController>();
    final driverProv = context.watch<OmniDriverProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        context.read<SegurancaAcessoService>().syncExternalOwnerState(
              isOwnerVerified: driverProv.isAuthorizedAppOwner,
              ownerLabel: driverProv.driver.email ??
                  driverProv.authSession?.username ??
                  'wp-admin',
              sessionToken: driverProv.authSession?.sessionToken ?? '',
              userId: driverProv.driver.id,
              email: driverProv.driver.email ?? '',
            );
      } catch (_) {}
    });

    return MaterialApp(
      title: matrizCtrl.appDisplayTitle,
      debugShowCheckedModeBanner: false,
      theme: OmniTheme.themeForMode(matrizCtrl.themeMode),
      locale: i18nCtrl.materialAppLocale,
      builder: (context, child) {
        if (i18nCtrl.isBrazilOriginExempt || child == null) {
          return child ?? const SizedBox.shrink();
        }
        return Directionality(
          textDirection: i18nCtrl.materialTextDirection,
          child: child,
        );
      },
      home: const HomeScreen(),
    );
  }
}
