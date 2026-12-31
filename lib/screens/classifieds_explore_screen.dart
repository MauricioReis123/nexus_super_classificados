import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../modals/classifieds_boost_listing_modal.dart';
import '../modals/classifieds_listing_detail_modal.dart';
import '../models/classifieds_models.dart';
import '../providers/nexus_classifieds_provider.dart';
import '../services/classifieds_weather_service.dart';
import '../utils/classifieds_taxonomy.dart';

/// Aba 1 — Explorar & Mapa Radar Geolocalizado (Nexus Super Classificados)
class ClassifiedsExploreScreen extends StatefulWidget {
  const ClassifiedsExploreScreen({super.key});

  @override
  State<ClassifiedsExploreScreen> createState() =>
      _ClassifiedsExploreScreenState();
}

class _ClassifiedsExploreScreenState extends State<ClassifiedsExploreScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _maxPriceCtrl = TextEditingController();
  final MapController _mapController = MapController();
  bool _showFiltersPanel = false;
  ClassifiedListing? _selectedMapPinListing;

  static const List<double> _darkTileMatrix = <double>[
    -0.85, 0, 0, 0, 225,
    0, -0.78, 0, 0, 232,
    0, 0, -0.65, 0, 245,
    0, 0, 0, 1, 0,
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    _maxPriceCtrl.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nx = context.watch<NexusClassifiedsProvider>();
    final weather = context.watch<ClassifiedsWeatherService>();
    final adv = weather.currentAdvisory;
    final listings = nx.filteredListings;
    final boostedListings =
        listings.where((l) => l.isBoosted).take(8).toList(growable: false);

    return Column(
      children: [
        // Barra Superior de Busca + Mapa Radar + Filtros
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          color: OmniTheme.slate950,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => nx.updateSearchFilters(query: v),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Buscar carros, imóveis, serviços, vagas...',
                        prefixIcon: const Icon(Icons.search_rounded,
                            color: OmniTheme.neonCyan, size: 19),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 17),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  nx.updateSearchFilters(query: '');
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () =>
                        setState(() => _showFiltersPanel = !_showFiltersPanel),
                    child: Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: _showFiltersPanel
                            ? OmniTheme.alpha(OmniTheme.neonCyan, 0.2)
                            : OmniTheme.slate900,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _showFiltersPanel
                              ? OmniTheme.neonCyan
                              : OmniTheme.slate700,
                        ),
                      ),
                      child: Icon(
                        Icons.tune_rounded,
                        size: 19,
                        color: _showFiltersPanel
                            ? OmniTheme.neonCyan
                            : OmniTheme.slate200,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => nx.setShowMapExplorer(!nx.showMapExplorer),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 10),
                      decoration: BoxDecoration(
                        color: nx.showMapExplorer
                            ? OmniTheme.neonCyan
                            : OmniTheme.slate900,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: nx.showMapExplorer
                              ? OmniTheme.neonCyan
                              : OmniTheme.slate700,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            nx.showMapExplorer
                                ? Icons.view_agenda_rounded
                                : Icons.map_rounded,
                            size: 18,
                            color: nx.showMapExplorer
                                ? const Color(0xFF05080F)
                                : OmniTheme.neonCyan,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            nx.showMapExplorer ? 'Lista' : 'Mapa',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: nx.showMapExplorer
                                  ? const Color(0xFF05080F)
                                  : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Carrossel de 5 Macrocategorias
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _CategoryChip(
                      label: 'Tudo (${nx.allListings.length})',
                      selected: nx.selectedCategory == null,
                      color: OmniTheme.neonCyan,
                      onTap: () => nx.updateSearchFilters(clearCategory: true),
                    ),
                    ...ClassifiedCategory.values.map((cat) {
                      final color = categoryAccentColor(cat);
                      return _CategoryChip(
                        label: cat.label,
                        selected: nx.selectedCategory == cat,
                        color: color,
                        onTap: () => nx.updateSearchFilters(category: cat),
                      );
                    }),
                  ],
                ),
              ),

              // Subcategorias quando há categoria selecionada
              if (nx.selectedCategory != null) ...[
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ...ClassifiedsTaxonomy.subcategoriesFor(
                              nx.selectedCategory!)
                          .map((sub) {
                        final sel = nx.selectedSubcategory == sub;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            selected: sel,
                            selectedColor:
                                OmniTheme.alpha(OmniTheme.neonCyan, 0.22),
                            backgroundColor: OmniTheme.slate900,
                            label: Text(
                              sub,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: sel
                                    ? OmniTheme.neonCyan
                                    : OmniTheme.slate300,
                              ),
                            ),
                            onSelected: (_) => nx.updateSearchFilters(
                                subcategory: sel ? '' : sub),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],

              // Painel Expansível de Filtros + Salvar Alerta
              if (_showFiltersPanel) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: OmniTheme.bgCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: OmniTheme.slate800),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Raio de Busca: ${nx.maxRadiusKm >= 500 ? 'Brasil Todo' : '${nx.maxRadiusKm.round()} km'}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () async {
                              await nx.saveSearchAlertRule(
                                title: nx.searchQuery.isNotEmpty
                                    ? nx.searchQuery
                                    : (nx.selectedCategory?.label ??
                                        'Radar Local'),
                                queryText: nx.searchQuery,
                                category: nx.selectedCategory,
                                subcategory: nx.selectedSubcategory,
                                maxPriceBrl: nx.maxPriceFilterBrl,
                                radiusKm: nx.maxRadiusKm,
                                onlyWithDelivery: nx.onlyDeliveryFilter,
                              );
                            },
                            icon: const Icon(Icons.notifications_active_rounded,
                                size: 15, color: OmniTheme.amber400),
                            label: const Text('Criar Alerta',
                                style: TextStyle(
                                    fontSize: 11, color: OmniTheme.amber400)),
                          ),
                        ],
                      ),
                      Slider(
                        value: nx.maxRadiusKm.clamp(5.0, 500.0),
                        min: 5.0,
                        max: 500.0,
                        divisions: 20,
                        activeColor: OmniTheme.neonCyan,
                        onChanged: (v) =>
                            nx.updateSearchFilters(maxRadiusKm: v),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _maxPriceCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 12),
                              decoration: const InputDecoration(
                                labelText: 'Preço máximo (R\$)',
                                hintText: 'Ex: 5000',
                              ),
                              onChanged: (txt) {
                                final parsed = double.tryParse(
                                    txt.replaceAll(',', '.').trim());
                                if (parsed == null) {
                                  nx.updateSearchFilters(clearMaxPrice: true);
                                } else {
                                  nx.updateSearchFilters(maxPriceBrl: parsed);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilterChip(
                            selected: nx.onlyDeliveryFilter,
                            label: const Text('Entrega',
                                style: TextStyle(fontSize: 11)),
                            selectedColor:
                                OmniTheme.alpha(OmniTheme.neonEmerald, 0.25),
                            onSelected: (v) =>
                                nx.updateSearchFilters(onlyDelivery: v),
                          ),
                          const SizedBox(width: 6),
                          FilterChip(
                            selected: nx.onlyTradeAcceptedFilter,
                            label: const Text('Troca',
                                style: TextStyle(fontSize: 11)),
                            selectedColor:
                                OmniTheme.alpha(OmniTheme.amber400, 0.25),
                            onSelected: (v) =>
                                nx.updateSearchFilters(onlyTradeAccepted: v),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        // Conteúdo Principal: Mapa Radar ou Feed Neon Luxuoso
        Expanded(
          child: nx.showMapExplorer
              ? _buildMapRadarView(context, nx, listings)
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    // Faixa Inteligente de Clima & Sazonalidade
                    if (adv != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: OmniTheme.neonCardDecoration(
                          borderColor: OmniTheme.alpha(
                              adv.isOutdoorSafe
                                  ? OmniTheme.neonCyan
                                  : OmniTheme.amber400,
                              0.45),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              adv.conditionCode == 'rain' ||
                                      adv.conditionCode == 'storm'
                                  ? Icons.thunderstorm_rounded
                                  : Icons.wb_sunny_rounded,
                              color: adv.isOutdoorSafe
                                  ? OmniTheme.amber400
                                  : OmniTheme.neonRose,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${adv.city} • ${adv.temperatureC.toStringAsFixed(0)}°C • ${adv.conditionLabel}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Text(
                                    adv.advisoryHeadline,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 10.5,
                                        color: OmniTheme.slate300),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            FilterChip(
                              selected: nx.sortByWeatherSuitability,
                              selectedColor:
                                  OmniTheme.alpha(OmniTheme.neonCyan, 0.25),
                              label: Text(
                                'Sazonal',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: nx.sortByWeatherSuitability
                                      ? OmniTheme.neonCyan
                                      : OmniTheme.slate300,
                                ),
                              ),
                              onSelected: (v) =>
                                  nx.updateSearchFilters(sortByWeather: v),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Vitrines em Destaque (Diamante / Ouro / Prata)
                    if (boostedListings.isNotEmpty) ...[
                      Row(
                        children: [
                          const Icon(Icons.auto_awesome_rounded,
                              size: 16, color: OmniTheme.amber400),
                          const SizedBox(width: 6),
                          const Text(
                            'Vitrines Impulsionadas & Super Destaques',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '${boostedListings.length} ativos',
                            style: const TextStyle(
                                fontSize: 11, color: OmniTheme.amber400),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 172,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: boostedListings.length,
                          itemBuilder: (ctx, i) => _BoostedSpotCard(
                            listing: boostedListings[i],
                            distKm: nx.distanceKmToListing(boostedListings[i]),
                            onTap: () => showListingDetailSheet(
                                context, boostedListings[i]),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // Cabeçalho de Resultados
                    Row(
                      children: [
                        const Text(
                          'Oportunidades Perto de Você',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${listings.length} anúncio(s)',
                          style: const TextStyle(
                              fontSize: 11, color: OmniTheme.neonCyan),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    if (listings.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: OmniTheme.neonCardDecoration(),
                        child: Column(
                          children: [
                            const Icon(Icons.search_off_rounded,
                                size: 36, color: OmniTheme.slate400),
                            const SizedBox(height: 8),
                            const Text(
                              'Nenhum anúncio corresponde aos filtros atuais.',
                              style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                _maxPriceCtrl.clear();
                                nx.updateSearchFilters(
                                  query: '',
                                  clearCategory: true,
                                  clearMaxPrice: true,
                                  maxRadiusKm: 500,
                                  onlyDelivery: false,
                                  onlyTradeAccepted: false,
                                );
                              },
                              child: const Text('Limpar Filtros'),
                            ),
                          ],
                        ),
                      )
                    else
                      ...listings.map(
                        (item) => _ListingFeedCard(
                          listing: item,
                          distKm: nx.distanceKmToListing(item),
                          isFavorite: nx.isListingFavorited(item.id),
                          isOwner: item.sellerId == nx.currentActorId,
                          weatherScore:
                              weather.scoreListingForCurrentWeather(item),
                          onToggleFav: () => nx.toggleFavoriteListing(item),
                          onOpenDetail: () =>
                              showListingDetailSheet(context, item),
                          onBoost: () => showBoostListingSheet(context, item),
                          onNegotiate: () async {
                            await nx.openOrCreateNegotiationThread(item);
                            nx.setActiveTab(ClassifiedsMainTab.negociacoes);
                          },
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildMapRadarView(
    BuildContext context,
    NexusClassifiedsProvider nx,
    List<ClassifiedListing> listings,
  ) {
    final userLoc = nx.locationService.currentLocation;
    final hasGps =
        userLoc.latitude.abs() > 0.001 || userLoc.longitude.abs() > 0.001;
    final center = hasGps
        ? LatLng(userLoc.latitude, userLoc.longitude)
        : (listings.isNotEmpty
            ? LatLng(listings.first.location.lat, listings.first.location.lng)
            : const LatLng(-23.5505, -46.6333));

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: center,
            initialZoom: 12.2,
            onTap: (_, __) => setState(() => _selectedMapPinListing = null),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'br.com.nexus.classificados',
              tileBuilder: (context, tileWidget, tile) {
                return ColorFiltered(
                  colorFilter: const ColorFilter.matrix(_darkTileMatrix),
                  child: tileWidget,
                );
              },
            ),
            MarkerLayer(
              markers: [
                if (hasGps)
                  Marker(
                    point: center,
                    width: 26,
                    height: 26,
                    child: Container(
                      decoration: BoxDecoration(
                        color: OmniTheme.neonCyan,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                    ),
                  ),
                ...listings.map((item) {
                  final color = categoryAccentColor(item.category);
                  final isSelected = _selectedMapPinListing?.id == item.id;
                  return Marker(
                    point: LatLng(item.location.lat, item.location.lng),
                    width: 108,
                    height: 36,
                    child: GestureDetector(
                      onTap: () =>
                          setState(() => _selectedMapPinListing = item),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isSelected ? color : OmniTheme.slate950,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: color, width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: OmniTheme.alpha(color, 0.35),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            item.priceBrl > 0
                                ? 'R\$ ${item.priceBrl >= 1000 ? '${(item.priceBrl / 1000).toStringAsFixed(1)}k' : item.priceBrl.toStringAsFixed(0)}'
                                : item.category.label,
                            overflow: TextOverflow.ellipsis,
                            style: OmniTheme.monoStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              color: isSelected
                                  ? const Color(0xFF05080F)
                                  : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ],
        ),
        if (_selectedMapPinListing != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Builder(
              builder: (context) {
                final pinnedListing =
                    nx.latestListingById(_selectedMapPinListing!.id) ??
                        _selectedMapPinListing!;
                return _ListingFeedCard(
                  listing: pinnedListing,
                  distKm: nx.distanceKmToListing(pinnedListing),
                  isFavorite: nx.isListingFavorited(pinnedListing.id),
                  isOwner: pinnedListing.sellerId == nx.currentActorId,
                  weatherScore: context
                      .read<ClassifiedsWeatherService>()
                      .scoreListingForCurrentWeather(pinnedListing),
                  onToggleFav: () => nx.toggleFavoriteListing(pinnedListing),
                  onOpenDetail: () =>
                      showListingDetailSheet(context, pinnedListing),
                  onBoost: () => showBoostListingSheet(context, pinnedListing),
                  onNegotiate: () async {
                    await nx.openOrCreateNegotiationThread(pinnedListing);
                    nx.setActiveTab(ClassifiedsMainTab.negociacoes);
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? OmniTheme.alpha(color, 0.22) : OmniTheme.slate900,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: selected ? color : OmniTheme.slate700,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: selected ? color : OmniTheme.slate300,
            ),
          ),
        ),
      ),
    );
  }
}

class _BoostedSpotCard extends StatelessWidget {
  final ClassifiedListing listing;
  final double distKm;
  final VoidCallback onTap;

  const _BoostedSpotCard({
    required this.listing,
    required this.distKm,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final boostColor = boostAccentColor(listing.boostTier);
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        width: 245,
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.all(12),
        decoration: OmniTheme.neonCardDecoration(
          active: true,
          borderColor: OmniTheme.alpha(boostColor, 0.72),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                OmniPillBadge(
                  text: listing.boostTier.label,
                  color: boostColor,
                  icon: Icons.bolt_rounded,
                  fontSize: 9,
                ),
                const Spacer(),
                Text(
                  '${distKm.toStringAsFixed(1)} km',
                  style: const TextStyle(
                      fontSize: 10,
                      color: OmniTheme.slate400,
                      fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              listing.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const Spacer(),
            Text(
              listing.priceBrl > 0
                  ? 'R\$ ${listing.priceBrl.toStringAsFixed(2)}'
                  : 'A combinar',
              style: OmniTheme.monoStyle(
                fontSize: 16,
                color: OmniTheme.neonEmerald,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${listing.sellerName} • ${listing.location.city}',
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

class _ListingFeedCard extends StatelessWidget {
  final ClassifiedListing listing;
  final double distKm;
  final bool isFavorite;
  final bool isOwner;
  final double weatherScore;
  final VoidCallback onToggleFav;
  final VoidCallback onOpenDetail;
  final VoidCallback onBoost;
  final VoidCallback onNegotiate;

  const _ListingFeedCard({
    required this.listing,
    required this.distKm,
    required this.isFavorite,
    required this.isOwner,
    required this.weatherScore,
    required this.onToggleFav,
    required this.onOpenDetail,
    required this.onBoost,
    required this.onNegotiate,
  });

  @override
  Widget build(BuildContext context) {
    final catColor = categoryAccentColor(listing.category);
    final boostColor = boostAccentColor(listing.boostTier);

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onOpenDetail,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(13),
        decoration: OmniTheme.neonCardDecoration(
          active: listing.isBoosted,
          borderColor: listing.isBoosted
              ? OmniTheme.alpha(boostColor, 0.65)
              : OmniTheme.slate800,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Miniatura do Anúncio
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: OmniTheme.alpha(catColor, 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: OmniTheme.alpha(catColor, 0.4)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: listing.photos.isNotEmpty &&
                          File(listing.photos.first).existsSync()
                      ? Image.file(File(listing.photos.first),
                          fit: BoxFit.cover)
                      : Icon(
                          listing.category == ClassifiedCategory.veiculos
                              ? Icons.directions_car_rounded
                              : listing.category == ClassifiedCategory.imoveis
                                  ? Icons.apartment_rounded
                                  : listing.category ==
                                          ClassifiedCategory.servicos
                                      ? Icons.handyman_rounded
                                      : listing.category ==
                                              ClassifiedCategory
                                                  .vagasOportunidades
                                          ? Icons.work_rounded
                                          : Icons.inventory_2_rounded,
                          color: catColor,
                          size: 32,
                        ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          OmniPillBadge(
                            text: listing.category.label,
                            color: catColor,
                            fontSize: 9,
                          ),
                          if (listing.isBoosted)
                            OmniPillBadge(
                              text: listing.boostTier.label,
                              color: boostColor,
                              fontSize: 9,
                            ),
                          if (listing.musicSheetAbc.isNotEmpty)
                            const OmniPillBadge(
                              text: 'Áudio Demo',
                              color: OmniTheme.sky400,
                              fontSize: 9,
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        listing.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        listing.priceBrl > 0
                            ? 'R\$ ${listing.priceBrl.toStringAsFixed(2)}'
                            : 'Valor a combinar',
                        style: OmniTheme.monoStyle(
                          fontSize: 16,
                          color: OmniTheme.neonEmerald,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: onToggleFav,
                  icon: Icon(
                    isFavorite
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: isFavorite ? OmniTheme.amber400 : OmniTheme.slate400,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.location_on_outlined,
                    size: 13, color: OmniTheme.slate400),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    '${listing.location.neighborhood.isNotEmpty ? '${listing.location.neighborhood}, ' : ''}${listing.location.city}-${listing.location.stateCode} • ${distKm.toStringAsFixed(1)} km',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11, color: OmniTheme.slate400),
                  ),
                ),
                Text(
                  'Clima ${weatherScore.toStringAsFixed(0)}%',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: OmniTheme.amber400,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onOpenDetail,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: const Text('Ver Ficha & Clima',
                        style: TextStyle(fontSize: 11.5)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: isOwner
                      ? ElevatedButton.icon(
                          onPressed: onBoost,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: listing.isBoosted
                                ? boostColor
                                : OmniTheme.amber400,
                            foregroundColor: const Color(0xFF05080F),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                          ),
                          icon: const Icon(Icons.rocket_launch_rounded, size: 15),
                          label: Text(
                            listing.isBoosted ? 'Upgrade' : 'Impulsionar',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        )
                      : ElevatedButton.icon(
                          onPressed: onNegotiate,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                          ),
                          icon: const Icon(Icons.forum_rounded, size: 15),
                          label: const Text('Negociar',
                              style: TextStyle(fontSize: 11.5)),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
