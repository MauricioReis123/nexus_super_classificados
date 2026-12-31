import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../models/classifieds_models.dart';
import '../providers/nexus_classifieds_provider.dart';
import '../providers/omni_driver_provider.dart';
import '../screens/matriz_control_view.dart';
import '../screens/matriz_services_hub_screen.dart';
import '../screens/owner_admin_dashboard_screen.dart';
import '../services/classifieds_weather_service.dart';
import '../widgets/backend_domain_config_card.dart';
import 'driver_avatar.dart';

/// Barra Superior Executiva — Nexus Super Classificados (Neon Luxuoso)
class OmniNavbar extends StatelessWidget {
  const OmniNavbar({super.key});

  void _showWeatherAdvisorySheet(
    BuildContext context,
    ClassifiedsWeatherService weather,
  ) {
    final adv = weather.currentAdvisory;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OmniTheme.slate950,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: OmniTheme.alpha(OmniTheme.neonCyan, 0.45)),
        ),
        title: Row(
          children: [
            const Icon(Icons.wb_sunny_rounded, color: OmniTheme.amber400),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Radar Climático & Solar • ${adv?.city ?? 'Local'}',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content: adv == null
            ? const Text('Carregando telemetria climática...',
                style: TextStyle(color: OmniTheme.slate300))
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      OmniPillBadge(
                        text:
                            '${adv.temperatureC.toStringAsFixed(1)}°C • ${adv.conditionLabel}',
                        color: OmniTheme.neonCyan,
                      ),
                      OmniPillBadge(
                        text: 'Umidade ${adv.humidityPct}%',
                        color: OmniTheme.sky400,
                      ),
                      OmniPillBadge(
                        text: 'NOAA Kp ${adv.kpSolarIndex.toStringAsFixed(1)}',
                        color: OmniTheme.amber400,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    adv.advisoryHeadline,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _AdvisoryRow(
                    title: 'Veículos & Test-Drive',
                    text: adv.vehicleAlert,
                    color: OmniTheme.amber400,
                  ),
                  const SizedBox(height: 8),
                  _AdvisoryRow(
                    title: 'Imóveis & Vistorias',
                    text: adv.realEstateAlert,
                    color: OmniTheme.neonEmerald,
                  ),
                  const SizedBox(height: 8),
                  _AdvisoryRow(
                    title: 'Produtos & Entregas',
                    text: adv.outdoorProductAlert,
                    color: OmniTheme.neonCyan,
                  ),
                ],
              ),
        actions: [
          TextButton.icon(
            onPressed: () {
              weather.refreshAdvisory();
              Navigator.of(ctx).pop();
            },
            icon: const Icon(Icons.refresh_rounded,
                size: 16, color: OmniTheme.neonCyan),
            label: const Text('Atualizar Clima',
                style: TextStyle(color: OmniTheme.neonCyan)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<OmniDriverProvider>();
    final nx = context.watch<NexusClassifiedsProvider>();
    final weather = context.watch<ClassifiedsWeatherService>();
    final adv = weather.currentAdvisory;
    final driver = p.driver;
    final isAuthorizedOwner = p.isAuthorizedAppOwner;

    return Container(
      decoration: BoxDecoration(
        color: OmniTheme.alpha(OmniTheme.bgDark, 0.97),
        border: Border(
          bottom: BorderSide(color: OmniTheme.alpha(OmniTheme.slate800, 0.9)),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              // Identidade Nexus Super Classificados
              InkWell(
                borderRadius: BorderRadius.circular(11),
                onTap: () => nx.setActiveTab(ClassifiedsMainTab.explorar),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [OmniTheme.neonCyan, OmniTheme.neonTeal],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: OmniTheme.alpha(OmniTheme.neonCyan, 0.4),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'NX',
                        style: TextStyle(
                          color: Color(0xFF05080F),
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RichText(
                          text: const TextSpan(
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.4,
                              color: Colors.white,
                            ),
                            children: [
                              TextSpan(text: 'NEXUS '),
                              TextSpan(
                                text: 'CLASSIFICADOS',
                                style: TextStyle(color: OmniTheme.neonCyan),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          nx.activeRole.label.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 8.5,
                            color: OmniTheme.slate400,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),

              // Ações rápidas com scroll horizontal seguro
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isAuthorizedOwner) ...[
                          InkWell(
                            borderRadius: BorderRadius.circular(99),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const OwnerAdminDashboardScreen(),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(99),
                                color:
                                    OmniTheme.alpha(OmniTheme.amber400, 0.18),
                                border: Border.all(color: OmniTheme.amber400),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.admin_panel_settings_rounded,
                                    size: 13,
                                    color: OmniTheme.amber400,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'ADMIN',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      color: OmniTheme.amber400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],

                        // Clima & Estação (Meteorologia aplicada a classificados)
                        InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: () => _showWeatherAdvisorySheet(context, weather),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(99),
                              color: OmniTheme.alpha(
                                (adv?.isOutdoorSafe ?? true)
                                    ? OmniTheme.neonCyan
                                    : OmniTheme.amber400,
                                0.14,
                              ),
                              border: Border.all(
                                color: OmniTheme.alpha(
                                  (adv?.isOutdoorSafe ?? true)
                                      ? OmniTheme.neonCyan
                                      : OmniTheme.amber400,
                                  0.55,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  (adv?.conditionCode == 'rain' ||
                                          adv?.conditionCode == 'storm')
                                      ? Icons.umbrella_rounded
                                      : Icons.wb_sunny_rounded,
                                  size: 13,
                                  color: (adv?.isOutdoorSafe ?? true)
                                      ? OmniTheme.neonCyan
                                      : OmniTheme.amber400,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  adv != null
                                      ? '${adv.temperatureC.toStringAsFixed(0)}°C • ${adv.city}'
                                      : 'Clima',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),

                        // Caixa & Carteira (atalho para aba Lojas & Caixa)
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () =>
                              nx.setActiveTab(ClassifiedsMainTab.lojasCaixa),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 6),
                            decoration: BoxDecoration(
                              color: OmniTheme.slate900,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: OmniTheme.slate800),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.account_balance_wallet_rounded,
                                  size: 13,
                                  color: OmniTheme.neonCyan,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'R\$ ${driver.walletBalance.toStringAsFixed(2)}',
                                  style: OmniTheme.monoStyle(
                                    fontSize: 11,
                                    color: OmniTheme.neonCyan,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),

                        // Ajuda Live (Gemini / Câmera / GPS dentro da Ajuda)
                        _IconActionPill(
                          icon: Icons.support_agent_rounded,
                          color: OmniTheme.neonEmerald,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const MatrizServicesHubScreen(
                                    initialTabIndex: 0),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 5),

                        // Domínio Backend / Servidor
                        _IconActionPill(
                          icon: Icons.public_rounded,
                          color: p.hasCustomBackendDomain
                              ? OmniTheme.neonCyan
                              : OmniTheme.slate300,
                          onTap: () => showBackendDomainDialog(context),
                        ),
                        const SizedBox(width: 5),

                        // Módulos Plugáveis & Diagnóstico
                        _IconActionPill(
                          icon: Icons.tune_rounded,
                          color: OmniTheme.neonCyan,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const MatrizControlView(),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 5),

                        // Avatar -> Perfil & Hub
                        InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: () =>
                              nx.setActiveTab(ClassifiedsMainTab.perfilHub),
                          child: DriverAvatar(
                            driver: driver,
                            radius: 14,
                            borderColor: driver.isBiometricVerified
                                ? OmniTheme.neonEmerald
                                : OmniTheme.neonCyan,
                            borderWidth: 1.6,
                          ),
                        ),
                        const SizedBox(width: 6),

                        // Segurança / Denúncia / Emergência
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => p.setSafetyModalOpen(true),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 6),
                            decoration: BoxDecoration(
                              color:
                                  OmniTheme.alpha(OmniTheme.neonRose, 0.16),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color:
                                    OmniTheme.alpha(OmniTheme.neonRose, 0.65),
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.shield_rounded,
                                    size: 13, color: OmniTheme.neonRose),
                                SizedBox(width: 3),
                                Text(
                                  'SOS',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    color: OmniTheme.neonRose,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdvisoryRow extends StatelessWidget {
  final String title;
  final String text;
  final Color color;

  const _AdvisoryRow({
    required this.title,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: OmniTheme.slate900,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: OmniTheme.alpha(color, 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            text,
            style: const TextStyle(fontSize: 11, color: OmniTheme.slate300),
          ),
        ],
      ),
    );
  }
}

class _IconActionPill extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _IconActionPill({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6.5),
        decoration: BoxDecoration(
          color: OmniTheme.slate900,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: OmniTheme.slate800),
        ),
        child: Icon(icon, size: 15, color: color),
      ),
    );
  }
}
