import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../models/classifieds_models.dart';
import '../models/omni_models.dart';
import '../providers/nexus_classifieds_provider.dart';
import '../providers/omni_driver_provider.dart';
import '../tools/i18n.dart';
import '../widgets/backend_domain_config_card.dart';
import '../widgets/driver_avatar.dart';
import '../widgets/music_accessibility_user_panel.dart';
import 'matriz_control_view.dart';
import 'matriz_services_hub_screen.dart';
import 'owner_admin_dashboard_screen.dart';
import 'profile_documents_view.dart';

/// Aba 6 — Perfil, Papéis RBAC, i18n, Verificação KYC & Hub Completo de Motores PRO
class ClassifiedsProfileHubScreen extends StatelessWidget {
  const ClassifiedsProfileHubScreen({super.key});

  void _openFullPage(BuildContext context, String title, Widget body) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: OmniTheme.bgDark,
          appBar: AppBar(
            backgroundColor: OmniTheme.bgDark,
            title: Text(
              title,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
          ),
          body: body,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<OmniDriverProvider>();
    final nx = context.watch<NexusClassifiedsProvider>();
    final i18n = context.watch<I18nController>();
    final driver = p.driver;

    final availableRoles = ClassifiedUserRole.values
        .where((r) => r != ClassifiedUserRole.appOwner || p.isAuthorizedAppOwner)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 26),
      children: [
        // Cartão Principal do Usuário & KYC
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(
            borderColor: OmniTheme.alpha(OmniTheme.neonCyan, 0.5),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  DriverAvatar(
                    driver: driver,
                    radius: 26,
                    borderColor: OmniTheme.neonCyan,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          driver.name.trim().isNotEmpty
                              ? driver.name
                              : nx.currentActorName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          driver.email ?? 'anunciante@nexusclassificados.com',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: OmniTheme.slate400,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            OmniPillBadge(
                              text: nx.activeRole.label,
                              color: OmniTheme.neonCyan,
                            ),
                            OmniPillBadge(
                              text: p.emailVerified
                                  ? 'KYC Ativo'
                                  : 'Verificação Pendente',
                              color: p.emailVerified
                                  ? OmniTheme.neonEmerald
                                  : OmniTheme.amber400,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openFullPage(
                        context,
                        'Documentos, Cadastro & LGPD',
                        const ProfileDocumentsView(),
                      ),
                      icon: const Icon(Icons.badge_rounded,
                          size: 15, color: OmniTheme.neonCyan),
                      label: const Text('Docs & KYC',
                          style:
                              TextStyle(fontSize: 11.5, color: Colors.white)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => p.setBiometricModalOpen(true),
                      icon: const Icon(Icons.fingerprint_rounded,
                          size: 16, color: OmniTheme.neonEmerald),
                      label: const Text('Biometria',
                          style:
                              TextStyle(fontSize: 11.5, color: Colors.white)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => p.openStepperModal(),
                      icon: const Icon(Icons.checklist_rounded,
                          size: 15, color: OmniTheme.amber400),
                      label: const Text('Etapas',
                          style:
                              TextStyle(fontSize: 11.5, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),
        const _HubHeader(title: 'Papel Ativo no Ecossistema (RBAC)'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: availableRoles.map((role) {
            final selected = nx.activeRole == role;
            return ChoiceChip(
              selected: selected,
              label: Text(role.label),
              labelStyle: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: selected ? const Color(0xFF05080F) : OmniTheme.slate200,
              ),
              selectedColor: OmniTheme.neonCyan,
              backgroundColor: OmniTheme.slate900,
              side: BorderSide(
                color: selected ? OmniTheme.neonCyan : OmniTheme.slate700,
              ),
              onSelected: (_) => nx.setActiveRole(role),
            );
          }).toList(),
        ),

        const SizedBox(height: 14),
        const _HubHeader(title: 'Internacionalização (i18n) & Região'),
        const SizedBox(height: 8),
        const I18nComplianceAdaptationBanner(),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: OmniTheme.neonCardDecoration(radius: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              I18nCountryFlagDropdown(
                value: i18n.effectiveProductionCountryCode,
                onChanged: (code) async {
                  if (code == 'BR') {
                    await i18n.resetToAutomaticGeolocation();
                  } else {
                    await i18n.applySavedFormAddress(
                      countryCode: code,
                      address: DriverAddress(
                        cep: '',
                        street: '',
                        number: '',
                        neighborhood: '',
                        city: nx.myStorefront?.city ?? 'Global',
                        state: nx.myStorefront?.stateCode ?? '',
                        countryCode: code,
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 6),
              Text(
                i18n.isBrazilOriginExempt
                    ? 'Origem Brasil (BR): moeda BRL (R\$), métricas km/kg e legislação LGPD originais ativas.'
                    : 'Modo Internacional Ativo (${i18n.activeRulePack.countryNamePt}): ${i18n.activeRulePack.currencyCode} • ${i18n.activeRulePack.privacyLawCode}.',
                style:
                    const TextStyle(fontSize: 11, color: OmniTheme.slate400),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        const _HubHeader(title: 'Hub Completo de Motores PRO da Matriz'),
        const SizedBox(height: 8),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.75,
          children: [
            _HubTile(
              icon: Icons.support_agent_rounded,
              title: 'Ajuda & Live AI',
              subtitle: 'Suporte com voz/câmera',
              color: OmniTheme.neonCyan,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const MatrizServicesHubScreen(initialTabIndex: 0),
                ),
              ),
            ),
            _HubTile(
              icon: Icons.workspace_premium_rounded,
              title: 'Planos & Upgrade',
              subtitle: 'Assinaturas Vitrine PRO',
              color: OmniTheme.amber400,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const MatrizServicesHubScreen(initialTabIndex: 1),
                ),
              ),
            ),
            _HubTile(
              icon: Icons.print_rounded,
              title: 'Hardwares & Balança',
              subtitle: 'ESC/POS, USB, BT, TCP',
              color: OmniTheme.neonEmerald,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const MatrizServicesHubScreen(initialTabIndex: 2),
                ),
              ),
            ),
            _HubTile(
              icon: Icons.picture_as_pdf_rounded,
              title: 'PDFs & OCR Docs',
              subtitle: 'Laudos, recibos & contratos',
              color: OmniTheme.sky400,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const MatrizServicesHubScreen(initialTabIndex: 3),
                ),
              ),
            ),
            _HubTile(
              icon: Icons.campaign_rounded,
              title: 'Marketing & RPA',
              subtitle: 'OLX, Webmotors, ZAP & WA',
              color: OmniTheme.neonRose,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const MatrizServicesHubScreen(initialTabIndex: 4),
                ),
              ),
            ),
            _HubTile(
              icon: Icons.analytics_rounded,
              title: 'Segmento & Crédito',
              subtitle: 'Bureaus CPF/CNPJ & Score',
              color: OmniTheme.indigo400,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const MatrizServicesHubScreen(initialTabIndex: 5),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),
        const _HubHeader(title: 'Infraestrutura, Diagnóstico & Moderação'),
        const SizedBox(height: 8),
        _HubActionRow(
          icon: Icons.tune_rounded,
          title: 'Painel de Controle da Matriz Plugável',
          subtitle: 'Módulos A–H, WebRTC, GPS, Offline-Sync & Auditoria',
          color: OmniTheme.neonCyan,
          onTap: () => _openFullPage(
            context,
            'Controle da Matriz Plugável',
            const MatrizControlView(),
          ),
        ),
        const SizedBox(height: 8),
        _HubActionRow(
          icon: Icons.dns_rounded,
          title: 'Domínio / Servidor PHP & API',
          subtitle: 'Alterar domínio, IP e testar conexão do backend',
          color: OmniTheme.sky400,
          onTap: () => showBackendDomainDialog(context),
        ),
        const SizedBox(height: 12),
        const MusicAccessibilityUserPanel(),
        if (p.isAuthorizedAppOwner) ...[
          const SizedBox(height: 8),
          _HubActionRow(
            icon: Icons.admin_panel_settings_rounded,
            title: 'Administração do Ecossistema (Owner)',
            subtitle: 'Campanhas Push, Catálogo de APIs & Governança',
            color: OmniTheme.amber400,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const OwnerAdminDashboardScreen(),
              ),
            ),
          ),
        ],

        if (nx.moderationReports.isNotEmpty) ...[
          const SizedBox(height: 14),
          _HubHeader(
            title:
                'Tickets de Moderação Antifraude (${nx.moderationReports.length})',
          ),
          const SizedBox(height: 6),
          ...nx.moderationReports.take(5).map(
                (r) => Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: OmniTheme.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: OmniTheme.alpha(OmniTheme.neonRose, 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.flag_rounded,
                          size: 16, color: OmniTheme.neonRose),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${r.reasonCode} • ${r.listingId}',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white),
                        ),
                      ),
                      OmniPillBadge(
                        text: r.status,
                        color: OmniTheme.amber400,
                      ),
                    ],
                  ),
                ),
              ),
        ],

        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: () => p.logoutAccount(),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: OmniTheme.neonRose),
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
          icon: const Icon(Icons.logout_rounded,
              size: 18, color: OmniTheme.neonRose),
          label: const Text(
            'Sair da Conta Nexus',
            style: TextStyle(
              color: OmniTheme.neonRose,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _HubHeader extends StatelessWidget {
  final String title;
  const _HubHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w900,
        color: Colors.white,
      ),
    );
  }
}

class _HubTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _HubTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: OmniTheme.neonCardDecoration(
          borderColor: OmniTheme.alpha(color, 0.42),
          radius: 16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, color: OmniTheme.slate400),
            ),
          ],
        ),
      ),
    );
  }
}

class _HubActionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _HubActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: OmniTheme.neonCardDecoration(
          borderColor: OmniTheme.alpha(color, 0.35),
          radius: 15,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: OmniTheme.alpha(color, 0.16),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: color, size: 19),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: OmniTheme.slate400,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: OmniTheme.slate400),
          ],
        ),
      ),
    );
  }
}
