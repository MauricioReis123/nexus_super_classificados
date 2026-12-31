import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../models/classifieds_models.dart';
import '../providers/nexus_classifieds_provider.dart';

/// Barra Inferior Oficial — 6 Abas do Nexus Super Classificados
class OmniBottomNav extends StatelessWidget {
  const OmniBottomNav({super.key});

  @override
  Widget build(BuildContext context) {
    final nx = context.watch<NexusClassifiedsProvider>();
    final activeTab = nx.activeTab;

    final unreadNeg = nx.unreadNegotiationsCount;
    final favCount = nx.favoriteListings.length;

    final items = [
      (
        tab: ClassifiedsMainTab.explorar,
        label: 'Explorar',
        icon: Icons.travel_explore_rounded,
        badge: null as String?,
      ),
      (
        tab: ClassifiedsMainTab.anunciar,
        label: 'Anunciar',
        icon: Icons.add_circle_outline_rounded,
        badge: null as String?,
      ),
      (
        tab: ClassifiedsMainTab.negociacoes,
        label: 'Negociações',
        icon: Icons.forum_rounded,
        badge: unreadNeg > 0 ? unreadNeg.toString() : null,
      ),
      (
        tab: ClassifiedsMainTab.lojasCaixa,
        label: 'Lojas & Caixa',
        icon: Icons.storefront_rounded,
        badge: null as String?,
      ),
      (
        tab: ClassifiedsMainTab.favoritosAlertas,
        label: 'Favoritos',
        icon: Icons.bookmark_rounded,
        badge: favCount > 0 ? favCount.toString() : null,
      ),
      (
        tab: ClassifiedsMainTab.perfilHub,
        label: 'Perfil & Hub',
        icon: Icons.hub_rounded,
        badge: null as String?,
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: OmniTheme.alpha(OmniTheme.slate950, 0.97),
        border: Border(
          top: BorderSide(color: OmniTheme.alpha(OmniTheme.slate800, 0.95)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: items.map((item) {
              final selected = activeTab == item.tab;
              return Expanded(
                child: InkWell(
                  onTap: () => nx.setActiveTab(item.tab),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: selected
                                  ? OmniTheme.alpha(OmniTheme.neonCyan, 0.14)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              item.icon,
                              size: 20,
                              color: selected
                                  ? OmniTheme.neonCyan
                                  : OmniTheme.slate400,
                            ),
                          ),
                          if (item.badge != null)
                            Positioned(
                              top: -4,
                              right: -6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 4.5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: item.tab ==
                                          ClassifiedsMainTab.negociacoes
                                      ? OmniTheme.amber400
                                      : OmniTheme.neonCyan,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  item.badge!,
                                  style: const TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF05080F),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected
                              ? OmniTheme.neonCyan
                              : OmniTheme.slate400,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
