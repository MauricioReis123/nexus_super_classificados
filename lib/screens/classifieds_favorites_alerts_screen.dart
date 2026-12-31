import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../modals/classifieds_listing_detail_modal.dart';
import '../models/classifieds_models.dart';
import '../providers/nexus_classifieds_provider.dart';

/// Aba 5 — Favoritos Salvos & Alertas Geolocalizados de Busca
class ClassifiedsFavoritesAlertsScreen extends StatefulWidget {
  const ClassifiedsFavoritesAlertsScreen({super.key});

  @override
  State<ClassifiedsFavoritesAlertsScreen> createState() =>
      _ClassifiedsFavoritesAlertsScreenState();
}

class _ClassifiedsFavoritesAlertsScreenState
    extends State<ClassifiedsFavoritesAlertsScreen> {
  int _subTabIndex = 0; // 0 = Favoritos, 1 = Alertas no Radar

  Future<void> _openCreateAlertDialog(
    BuildContext context,
    NexusClassifiedsProvider nx,
  ) async {
    final titleCtrl = TextEditingController();
    final queryCtrl = TextEditingController();
    final maxPriceCtrl = TextEditingController();
    final cityCtrl = TextEditingController();
    ClassifiedCategory? category;
    double radiusKm = 40.0;
    bool deliveryOnly = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          backgroundColor: OmniTheme.slate950,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: OmniTheme.alpha(OmniTheme.neonCyan, 0.5)),
          ),
          title: const Text(
            'Novo Alerta Inteligente no Radar',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                  decoration: const InputDecoration(
                    labelText: 'Nome do Alerta',
                    hintText: 'Ex: Civic até 145k ou Guitarra Fender',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: queryCtrl,
                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                  decoration: const InputDecoration(
                    labelText: 'Palavras-chave',
                    hintText: 'Ex: civic touring, stratocaster, moema',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<ClassifiedCategory?>(
                  value: category,
                  dropdownColor: OmniTheme.slate900,
                  decoration: const InputDecoration(labelText: 'Categoria'),
                  items: [
                    const DropdownMenuItem<ClassifiedCategory?>(
                      value: null,
                      child: Text('Todas as Categorias',
                          style: TextStyle(fontSize: 12.5)),
                    ),
                    ...ClassifiedCategory.values.map(
                      (c) => DropdownMenuItem<ClassifiedCategory?>(
                        value: c,
                        child:
                            Text(c.label, style: const TextStyle(fontSize: 12.5)),
                      ),
                    ),
                  ],
                  onChanged: (v) => setModal(() => category = v),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: maxPriceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        style: OmniTheme.monoStyle(
                            fontSize: 12.5, color: OmniTheme.neonCyan),
                        decoration:
                            const InputDecoration(labelText: 'Teto (R\$)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: cityCtrl,
                        style:
                            const TextStyle(color: Colors.white, fontSize: 12),
                        decoration: const InputDecoration(labelText: 'Cidade'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text('Raio:',
                        style:
                            TextStyle(fontSize: 11.5, color: OmniTheme.slate400)),
                    const SizedBox(width: 6),
                    Text(
                      '${radiusKm.round()} km',
                      style: OmniTheme.monoStyle(
                          fontSize: 12, color: OmniTheme.neonCyan),
                    ),
                    Expanded(
                      child: Slider(
                        value: radiusKm,
                        min: 5,
                        max: 300,
                        divisions: 59,
                        activeColor: OmniTheme.neonCyan,
                        onChanged: (v) => setModal(() => radiusKm = v),
                      ),
                    ),
                  ],
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Somente com entrega disponível',
                      style: TextStyle(fontSize: 12, color: Colors.white)),
                  activeColor: OmniTheme.neonCyan,
                  value: deliveryOnly,
                  onChanged: (v) =>
                      setModal(() => deliveryOnly = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                final maxP = double.tryParse(
                    maxPriceCtrl.text.replaceAll(',', '.'));
                await nx.saveSearchAlertRule(
                  title: titleCtrl.text.trim().isNotEmpty
                      ? titleCtrl.text.trim()
                      : (queryCtrl.text.trim().isNotEmpty
                          ? queryCtrl.text.trim()
                          : 'Alerta Nexus'),
                  queryText: queryCtrl.text.trim(),
                  category: category,
                  city: cityCtrl.text.trim(),
                  maxPriceBrl: maxP,
                  radiusKm: radiusKm,
                  onlyWithDelivery: deliveryOnly,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              icon: const Icon(Icons.notifications_active_rounded, size: 15),
              label: const Text('Salvar Alerta'),
            ),
          ],
        ),
      ),
    );

    titleCtrl.dispose();
    queryCtrl.dispose();
    maxPriceCtrl.dispose();
    cityCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nx = context.watch<NexusClassifiedsProvider>();
    final favs = nx.favoriteListings;
    final alerts = nx.searchAlerts;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          color: OmniTheme.slate950,
          child: Row(
            children: [
              Expanded(
                child: _TabChip(
                  icon: Icons.favorite_rounded,
                  label: 'Favoritos (${favs.length})',
                  active: _subTabIndex == 0,
                  accent: OmniTheme.neonRose,
                  onTap: () => setState(() => _subTabIndex = 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TabChip(
                  icon: Icons.notifications_active_rounded,
                  label: 'Alertas Radar (${alerts.length})',
                  active: _subTabIndex == 1,
                  accent: OmniTheme.neonCyan,
                  onTap: () => setState(() => _subTabIndex = 1),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _subTabIndex == 0
              ? _buildFavoritesTab(context, nx, favs)
              : _buildAlertsTab(context, nx, alerts),
        ),
      ],
    );
  }

  Widget _buildFavoritesTab(
    BuildContext context,
    NexusClassifiedsProvider nx,
    List<ClassifiedListing> favs,
  ) {
    if (favs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.favorite_border_rounded,
                  size: 46, color: OmniTheme.slate500),
              const SizedBox(height: 10),
              const Text(
                'Nenhum anúncio favoritado ainda.',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Colors.white),
              ),
              const SizedBox(height: 4),
              const Text(
                'Toque no coração em qualquer anúncio para acompanhar variações de preço e abrir negociação rápida.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: OmniTheme.slate400),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () => nx.setActiveTab(ClassifiedsMainTab.explorar),
                icon: const Icon(Icons.explore_rounded, size: 16),
                label: const Text('Explorar Anúncios'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      itemCount: favs.length,
      itemBuilder: (_, idx) {
        final item = favs[idx];
        final catColor = categoryAccentColor(item.category);
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: OmniTheme.neonCardDecoration(
            borderColor: OmniTheme.alpha(catColor, 0.45),
            radius: 18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  OmniPillBadge(text: item.category.label, color: catColor),
                  const SizedBox(width: 6),
                  Text(
                    '${item.location.city}-${item.location.stateCode}',
                    style: const TextStyle(
                        fontSize: 11, color: OmniTheme.slate400),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Remover dos favoritos',
                    onPressed: () => nx.toggleFavoriteListing(item),
                    icon: const Icon(Icons.favorite_rounded,
                        color: OmniTheme.neonRose, size: 20),
                  ),
                ],
              ),
              Text(
                item.title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'R\$ ${item.priceBrl.toStringAsFixed(2)}',
                style: OmniTheme.monoStyle(
                  fontSize: 16,
                  color: OmniTheme.neonCyan,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => showListingDetailSheet(context, item),
                      child: const Text('Ver Detalhes',
                          style: TextStyle(fontSize: 12, color: Colors.white)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await nx.openOrCreateNegotiationThread(item);
                        nx.setActiveTab(ClassifiedsMainTab.negociacoes);
                      },
                      icon: const Icon(Icons.chat_rounded, size: 15),
                      label: const Text('Negociar',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAlertsTab(
    BuildContext context,
    NexusClassifiedsProvider nx,
    List<SearchAlertRule> alerts,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(),
          child: Row(
            children: [
              const Icon(Icons.radar_rounded,
                  color: OmniTheme.neonCyan, size: 24),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Alertas Push Geolocalizados',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Receba notificação imediata quando novos anúncios entrarem nos seus critérios.',
                      style:
                          TextStyle(fontSize: 11, color: OmniTheme.slate400),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _openCreateAlertDialog(context, nx),
                icon: const Icon(Icons.add_alert_rounded, size: 15),
                label: const Text('Criar'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (alerts.isEmpty)
          Container(
            padding: const EdgeInsets.all(22),
            decoration: OmniTheme.neonCardDecoration(),
            child: const Text(
              'Nenhum alerta cadastrado ainda. Crie um alerta acima ou diretamente pelos filtros da aba Explorar.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: OmniTheme.slate400),
            ),
          )
        else
          ...alerts.map(
            (rule) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(13),
              decoration: OmniTheme.neonCardDecoration(radius: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rule.title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (rule.category != null)
                              OmniPillBadge(
                                text: rule.category!.label,
                                color: categoryAccentColor(rule.category!),
                              ),
                            if (rule.queryText.isNotEmpty)
                              OmniPillBadge(
                                text: '"${rule.queryText}"',
                                color: OmniTheme.neonCyan,
                              ),
                            if (rule.maxPriceBrl != null)
                              OmniPillBadge(
                                text:
                                    'Até R\$ ${rule.maxPriceBrl!.toStringAsFixed(0)}',
                                color: OmniTheme.amber400,
                              ),
                            OmniPillBadge(
                              text: 'Raio ${rule.radiusKm.round()} km',
                              color: OmniTheme.sky400,
                            ),
                            OmniPillBadge(
                              text: '${rule.matchesCount} combinações',
                              color: OmniTheme.neonEmerald,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Excluir alerta',
                    onPressed: () => nx.deleteSearchAlertRule(rule.id),
                    icon: const Icon(Icons.delete_outline_rounded,
                        color: OmniTheme.neonRose),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _TabChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  const _TabChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: active ? OmniTheme.alpha(accent, 0.16) : OmniTheme.slate900,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? accent : OmniTheme.slate800),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: active ? accent : OmniTheme.slate400),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: active ? accent : OmniTheme.slate300,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
