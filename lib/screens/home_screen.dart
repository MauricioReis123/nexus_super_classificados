import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../modals/biometric_verification_modal.dart';
import '../modals/document_capture_modal.dart';
import '../modals/onboarding_stepper_modal.dart';
import '../modals/safety_emergency_modal.dart';
import '../models/classifieds_models.dart';
import '../providers/nexus_classifieds_provider.dart';
import '../providers/omni_driver_provider.dart';
import '../widgets/omni_bottom_nav.dart';
import '../widgets/omni_navbar.dart';
import '../widgets/voice_call_overlay.dart';
import 'classifieds_explore_screen.dart';
import 'classifieds_favorites_alerts_screen.dart';
import 'classifieds_negotiations_screen.dart';
import 'classifieds_profile_hub_screen.dart';
import 'classifieds_publish_screen.dart';
import 'classifieds_stores_finance_screen.dart';
import 'driver_auth_screen.dart';

/// Shell Principal — Nexus Super Classificados (Auth Gate -> 6 Abas do Super App)
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<OmniDriverProvider>();
    final nx = context.watch<NexusClassifiedsProvider>();

    if (!p.authChecked) {
      return Scaffold(
        backgroundColor: OmniTheme.bgDark,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    colors: [OmniTheme.neonCyan, OmniTheme.neonTeal],
                  ),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'NX',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF05080F),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: OmniTheme.neonCyan,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Iniciando Nexus Super Classificados...',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: OmniTheme.slate400,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!p.isAuthenticated) {
      return const DriverAuthScreen();
    }

    Widget currentBody;
    switch (nx.activeTab) {
      case ClassifiedsMainTab.explorar:
        currentBody = const ClassifiedsExploreScreen();
        break;
      case ClassifiedsMainTab.anunciar:
        currentBody = const ClassifiedsPublishScreen();
        break;
      case ClassifiedsMainTab.negociacoes:
        currentBody = const ClassifiedsNegotiationsScreen();
        break;
      case ClassifiedsMainTab.lojasCaixa:
        currentBody = const ClassifiedsStoresFinanceScreen();
        break;
      case ClassifiedsMainTab.favoritosAlertas:
        currentBody = const ClassifiedsFavoritesAlertsScreen();
        break;
      case ClassifiedsMainTab.perfilHub:
        currentBody = const ClassifiedsProfileHubScreen();
        break;
    }

    final showEmailVerifyBanner = !p.isAuthorizedAppOwner &&
        !p.emailVerified &&
        (p.authSession?.authProvider ?? p.driver.authProvider) == 'credentials';

    return Scaffold(
      backgroundColor: OmniTheme.bgDark,
      body: Stack(
        children: [
          Column(
            children: [
              const OmniNavbar(),
              if (showEmailVerifyBanner)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: OmniTheme.alpha(OmniTheme.neonCyan, 0.10),
                    border: Border(
                      bottom: BorderSide(
                          color: OmniTheme.alpha(OmniTheme.neonCyan, 0.25)),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.mark_email_unread_outlined,
                          size: 14, color: OmniTheme.neonCyan),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Confirme seu e-mail para liberar selo verificado.',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: p.resendVerificationEmail,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const Text(
                          'Reenviar',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: OmniTheme.amber400,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: p.checkEmailVerificationStatus,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: OmniTheme.neonCyan,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Já confirmei',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF05080F),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (nx.statusBannerMessage != null)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: OmniTheme.alpha(OmniTheme.neonEmerald, 0.14),
                    border: Border(
                      bottom: BorderSide(
                          color: OmniTheme.alpha(OmniTheme.neonEmerald, 0.4)),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_rounded,
                          size: 15, color: OmniTheme.neonEmerald),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          nx.statusBannerMessage!,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: nx.clearStatusBanner,
                        child: const Icon(Icons.close_rounded,
                            size: 15, color: OmniTheme.slate400),
                      ),
                    ],
                  ),
                ),
              Expanded(child: currentBody),
              const OmniBottomNav(),
            ],
          ),

          // Overlays Modais Globais
          const SafetyEmergencyModal(),
          if (p.stepperModalOpen) const OnboardingStepperModal(),
          if (p.documentCaptureDocId != null) const DocumentCaptureModal(),
          if (p.biometricModalOpen) const BiometricVerificationModal(),
          const VoiceCallOverlay(),
        ],
      ),
    );
  }
}
