import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/omni_integration_contracts.dart';
import '../models/classifieds_models.dart';
import '../services/backends_service.dart';
import '../services/classifieds_creative_adapters_service.dart';
import '../services/classifieds_weather_service.dart';
import '../services/driver_notification_service.dart';
import '../services/firebase_service.dart';
import '../services/location_service.dart';
import '../services/payment_gateway_service.dart';
import '../services/seguranca_acesso_service.dart';
import '../services/voice_call_service.dart';
import '../utils/classifieds_taxonomy.dart';

/// Estado Reativo Central — Nexus Super Classificados
/// Gerencia catálogo completo multi-categoria, busca geolocalizada com filtro climático,
/// publicação de anúncios, impulsionamento PIX/split, chat e chamadas WebRTC comprador/anunciante,
/// agenda de visitas/test-drives/vistorias, lojas/vitrines PRO, lotes de estoque,
/// favoritos, alertas de busca e moderação antifraude.
class NexusClassifiedsProvider extends ChangeNotifier {
  static const String _listingsStorageKey = 'nexus_classifieds_listings_v1';
  static const String _threadsStorageKey = 'nexus_classifieds_threads_v1';
  static const String _visitsStorageKey = 'nexus_classifieds_visits_v1';
  static const String _favoritesStorageKey = 'nexus_classifieds_favorites_v1';
  static const String _alertsStorageKey = 'nexus_classifieds_alerts_v1';
  static const String _storefrontStorageKey = 'nexus_classifieds_storefront_v1';
  static const String _batchesStorageKey = 'nexus_classifieds_batches_v1';
  static const String _boostOrdersStorageKey = 'nexus_classifieds_boosts_v1';
  static const String _reportsStorageKey = 'nexus_classifieds_reports_v1';

  final BackendsService backends;
  final OmniLocationService locationService;
  final OmniFirebaseService firebaseService;
  final DriverNotificationService notificationService;
  final SegurancaAcessoService securityService;
  final PaymentGatewayService paymentGateway;
  final ClassifiedsWeatherService weatherService;
  final ClassifiedsCreativeAdaptersService creativeAdapters;
  final OmniVoiceCallService voiceCallService;

  ClassifiedsMainTab _activeTab = ClassifiedsMainTab.explorar;
  ClassifiedUserRole _activeRole = ClassifiedUserRole.individualSeller;
  bool _hydrated = false;
  bool _busy = false;
  String? _statusBannerMessage;

  // Filtros de Busca & Radar
  String _searchQuery = '';
  ClassifiedCategory? _selectedCategory;
  String _selectedSubcategory = '';
  double? _maxPriceFilterBrl;
  double _maxRadiusKm = 60.0;
  bool _onlyDeliveryFilter = false;
  bool _onlyTradeAcceptedFilter = false;
  bool _sortByWeatherSuitability = false;
  bool _showMapExplorer = false;

  // Coleções Reativas
  final List<ClassifiedListing> _listings = [];
  final List<NegotiationThread> _threads = [];
  final List<VisitInspectionSchedule> _visits = [];
  final List<WatchlistFavorite> _favorites = [];
  final List<SearchAlertRule> _searchAlerts = [];
  final List<ListingStockBatch> _stockBatches = [];
  final List<ClassifiedsBoostOrder> _boostOrders = [];
  final List<ModerationReport> _moderationReports = [];
  SellerStorefront? _myStorefront;
  final Map<String, SellerStorefront> _storefrontsBySeller = {};

  NexusClassifiedsProvider({
    required this.backends,
    required this.locationService,
    required this.firebaseService,
    required this.notificationService,
    required this.securityService,
    required this.paymentGateway,
    required this.weatherService,
    required this.creativeAdapters,
    OmniVoiceCallService? voiceCallService,
  }) : voiceCallService = voiceCallService ?? OmniVoiceCallService() {
    _initialize();
  }

  // Getters Principais
  ClassifiedsMainTab get activeTab => _activeTab;
  ClassifiedUserRole get activeRole => _activeRole;
  bool get hydrated => _hydrated;
  bool get busy => _busy;
  String? get statusBannerMessage => _statusBannerMessage;

  String get searchQuery => _searchQuery;
  ClassifiedCategory? get selectedCategory => _selectedCategory;
  String get selectedSubcategory => _selectedSubcategory;
  double? get maxPriceFilterBrl => _maxPriceFilterBrl;
  double get maxRadiusKm => _maxRadiusKm;
  bool get onlyDeliveryFilter => _onlyDeliveryFilter;
  bool get onlyTradeAcceptedFilter => _onlyTradeAcceptedFilter;
  bool get sortByWeatherSuitability => _sortByWeatherSuitability;
  bool get showMapExplorer => _showMapExplorer;

  List<ClassifiedListing> get allListings => List.unmodifiable(_listings);
  List<NegotiationThread> get threads => List.unmodifiable(_threads);
  List<VisitInspectionSchedule> get visits => List.unmodifiable(_visits);
  List<WatchlistFavorite> get favorites => List.unmodifiable(_favorites);
  List<SearchAlertRule> get searchAlerts => List.unmodifiable(_searchAlerts);
  List<ListingStockBatch> get stockBatches => List.unmodifiable(_stockBatches);
  List<ClassifiedsBoostOrder> get boostOrders => List.unmodifiable(_boostOrders);
  List<ModerationReport> get moderationReports =>
      List.unmodifiable(_moderationReports);
  SellerStorefront? get myStorefront => _myStorefront;
  Map<String, SellerStorefront> get storefrontsBySeller =>
      Map.unmodifiable(_storefrontsBySeller);

  int get unreadNegotiationsCount =>
      _threads.fold<int>(0, (sum, t) => sum + t.unreadCount);

  String get currentActorId => securityService.currentUserId.isNotEmpty
      ? securityService.currentUserId
      : 'nexus_user_local';

  String get currentActorName => securityService.currentUserEmail.isNotEmpty
      ? securityService.currentUserEmail.split('@').first
      : 'Anunciante Nexus';

  List<ClassifiedListing> get myListings => _listings
      .where((l) => l.sellerId == currentActorId)
      .toList(growable: false);

  List<ClassifiedListing> get favoriteListings {
    final favIds = _favorites.map((f) => f.listingId).toSet();
    return _listings
        .where((l) => favIds.contains(l.id))
        .toList(growable: false);
  }

  /// Lista filtrada, ordenada por plano de destaque + distância + adequação climática.
  List<ClassifiedListing> get filteredListings {
    final q = _searchQuery.trim().toLowerCase();
    final userCoord = locationService.currentLocation;
    final hasUserGps =
        userCoord.latitude.abs() > 0.001 || userCoord.longitude.abs() > 0.001;

    final matches = _listings.where((item) {
      if (item.status == ClassifiedListingStatus.pausado ||
          item.status == ClassifiedListingStatus.expirado) {
        return false;
      }
      if (_selectedCategory != null && item.category != _selectedCategory) {
        return false;
      }
      if (_selectedSubcategory.isNotEmpty &&
          item.subcategory != _selectedSubcategory) {
        return false;
      }
      if (_maxPriceFilterBrl != null && item.priceBrl > _maxPriceFilterBrl!) {
        return false;
      }
      if (_onlyDeliveryFilter && !item.location.deliveryAvailable) {
        return false;
      }
      if (_onlyTradeAcceptedFilter && !item.acceptsTrade) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${item.title} ${item.description} ${item.subcategory} ${item.location.city} ${item.tags.join(' ')}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      if (hasUserGps && _maxRadiusKm < 500) {
        final dist = distanceKmToListing(item);
        if (dist > _maxRadiusKm) return false;
      }
      return true;
    }).toList();

    matches.sort((a, b) {
      final boostCmp = b.boostTier.index.compareTo(a.boostTier.index);
      if (boostCmp != 0) return boostCmp;
      if (_sortByWeatherSuitability) {
        final wa = weatherService.scoreListingForCurrentWeather(a);
        final wb = weatherService.scoreListingForCurrentWeather(b);
        final wCmp = wb.compareTo(wa);
        if (wCmp != 0) return wCmp;
      }
      return b.updatedAtIso.compareTo(a.updatedAtIso);
    });
    return matches;
  }

  double distanceKmToListing(ClassifiedListing listing) {
    final coord = locationService.currentLocation;
    final uLat = coord.latitude != 0 ? coord.latitude : -23.5505;
    final uLng = coord.longitude != 0 ? coord.longitude : -46.6333;
    const r = 6371.0;
    final dLat = (listing.location.lat - uLat) * math.pi / 180.0;
    final dLng = (listing.location.lng - uLng) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(uLat * math.pi / 180.0) *
            math.cos(listing.location.lat * math.pi / 180.0) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  void setActiveTab(ClassifiedsMainTab tab) {
    if (_activeTab == tab) return;
    _activeTab = tab;
    notifyListeners();
  }

  void setActiveRole(ClassifiedUserRole role) {
    _activeRole = role;
    notifyListeners();
  }

  void setShowMapExplorer(bool show) {
    _showMapExplorer = show;
    notifyListeners();
  }

  void updateSearchFilters({
    String? query,
    ClassifiedCategory? category,
    bool clearCategory = false,
    String? subcategory,
    double? maxPriceBrl,
    bool clearMaxPrice = false,
    double? maxRadiusKm,
    bool? onlyDelivery,
    bool? onlyTradeAccepted,
    bool? sortByWeather,
  }) {
    if (query != null) _searchQuery = query;
    if (clearCategory) {
      _selectedCategory = null;
      _selectedSubcategory = '';
    } else if (category != null) {
      if (_selectedCategory != category) _selectedSubcategory = '';
      _selectedCategory = category;
    }
    if (subcategory != null) _selectedSubcategory = subcategory;
    if (clearMaxPrice) {
      _maxPriceFilterBrl = null;
    } else if (maxPriceBrl != null) {
      _maxPriceFilterBrl = maxPriceBrl;
    }
    if (maxRadiusKm != null) _maxRadiusKm = maxRadiusKm;
    if (onlyDelivery != null) _onlyDeliveryFilter = onlyDelivery;
    if (onlyTradeAccepted != null) _onlyTradeAcceptedFilter = onlyTradeAccepted;
    if (sortByWeather != null) _sortByWeatherSuitability = sortByWeather;
    notifyListeners();
  }

  void clearStatusBanner() {
    _statusBannerMessage = null;
    notifyListeners();
  }

  Future<void> _initialize() async {
    await _loadFromLocal();
    if (_listings.isEmpty) {
      _seedInitialMarketplaceCatalog();
      await _persistAllLocal();
    }
    unawaited(weatherService.refreshAdvisory());
    _hydrated = true;
    notifyListeners();
  }

  Future<void> _loadFromLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      void decodeList<T>(
        String key,
        List<T> target,
        T Function(Map<String, dynamic>) builder,
      ) {
        final raw = prefs.getString(key);
        if (raw == null || raw.trim().isEmpty) return;
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          target
            ..clear()
            ..addAll(
              decoded.whereType<Map>().map(
                    (e) => builder(Map<String, dynamic>.from(e)),
                  ),
            );
        }
      }

      decodeList(_listingsStorageKey, _listings, ClassifiedListing.fromJson);
      decodeList(_threadsStorageKey, _threads, NegotiationThread.fromJson);
      decodeList(
          _visitsStorageKey, _visits, VisitInspectionSchedule.fromJson);
      decodeList(_favoritesStorageKey, _favorites, WatchlistFavorite.fromJson);
      decodeList(_alertsStorageKey, _searchAlerts, SearchAlertRule.fromJson);
      decodeList(_batchesStorageKey, _stockBatches, ListingStockBatch.fromJson);
      decodeList(
          _boostOrdersStorageKey, _boostOrders, ClassifiedsBoostOrder.fromJson);
      decodeList(
          _reportsStorageKey, _moderationReports, ModerationReport.fromJson);

      final storeRaw = prefs.getString(_storefrontStorageKey);
      if (storeRaw != null && storeRaw.trim().isNotEmpty) {
        final decoded = jsonDecode(storeRaw);
        if (decoded is Map) {
          _myStorefront =
              SellerStorefront.fromJson(Map<String, dynamic>.from(decoded));
          _storefrontsBySeller[_myStorefront!.sellerId] = _myStorefront!;
        }
      }
    } catch (_) {}
  }

  Future<void> _persistAllLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _listingsStorageKey,
        jsonEncode(_listings.map((e) => e.toJson()).toList()),
      );
      await prefs.setString(
        _threadsStorageKey,
        jsonEncode(_threads.map((e) => e.toJson()).toList()),
      );
      await prefs.setString(
        _visitsStorageKey,
        jsonEncode(_visits.map((e) => e.toJson()).toList()),
      );
      await prefs.setString(
        _favoritesStorageKey,
        jsonEncode(_favorites.map((e) => e.toJson()).toList()),
      );
      await prefs.setString(
        _alertsStorageKey,
        jsonEncode(_searchAlerts.map((e) => e.toJson()).toList()),
      );
      await prefs.setString(
        _batchesStorageKey,
        jsonEncode(_stockBatches.map((e) => e.toJson()).toList()),
      );
      await prefs.setString(
        _boostOrdersStorageKey,
        jsonEncode(_boostOrders.map((e) => e.toJson()).toList()),
      );
      await prefs.setString(
        _reportsStorageKey,
        jsonEncode(_moderationReports.map((e) => e.toJson()).toList()),
      );
      if (_myStorefront != null) {
        await prefs.setString(
          _storefrontStorageKey,
          jsonEncode(_myStorefront!.toJson()),
        );
      }
    } catch (_) {}
  }

  // =========================================================================
  // PUBLICAÇÃO, EDIÇÃO, IMPULSIONAMENTO & RADAR DE ANÚNCIOS
  // =========================================================================

  Future<({bool ok, List<String> errors, ClassifiedListing? listing})>
      publishOrUpdateListing(ClassifiedListing draft) async {
    final errors = ClassifiedsTaxonomy.validateListingDraft(draft);
    if (errors.isNotEmpty) {
      return (ok: false, errors: errors, listing: null);
    }

    _busy = true;
    notifyListeners();
    try {
      final nowIso = DateTime.now().toIso8601String();
      final weatherScore = weatherService.scoreListingForCurrentWeather(draft);
      final id = draft.id.trim().isNotEmpty
          ? draft.id.trim()
          : 'nx_${DateTime.now().millisecondsSinceEpoch}';

      final finalized = ClassifiedListing(
        id: id,
        sellerId: draft.sellerId.isNotEmpty ? draft.sellerId : currentActorId,
        sellerName:
            draft.sellerName.isNotEmpty ? draft.sellerName : currentActorName,
        sellerVerified: draft.sellerVerified,
        sellerRating: draft.sellerRating,
        title: draft.title.trim(),
        description: draft.description.trim(),
        category: draft.category,
        subcategory: draft.subcategory,
        condition: draft.condition,
        status: draft.status,
        boostTier: draft.boostTier,
        priceBrl: draft.priceBrl,
        acceptsTrade: draft.acceptsTrade,
        negotiable: draft.negotiable,
        photos: draft.photos,
        audioPreviewUrl: draft.audioPreviewUrl,
        musicSheetAbc: draft.musicSheetAbc,
        tags: draft.tags,
        dynamicSpecs: draft.dynamicSpecs,
        location: draft.location,
        weightKg: draft.weightKg,
        dimensionsCm: draft.dimensionsCm,
        stockQuantity: draft.stockQuantity,
        viewsCount: draft.viewsCount,
        favoritesCount: draft.favoritesCount,
        weatherRiskTag:
            weatherService.currentAdvisory?.conditionCode ?? 'clear',
        weatherScore: weatherScore,
        qrDeepLink: 'nexusclassificados://anuncio/$id',
        createdAtIso: draft.createdAtIso.isNotEmpty ? draft.createdAtIso : nowIso,
        updatedAtIso: nowIso,
        boostExpiresAtIso: draft.boostExpiresAtIso,
      );

      final idx = _listings.indexWhere((e) => e.id == finalized.id);
      if (idx >= 0) {
        _listings[idx] = finalized;
      } else {
        _listings.insert(0, finalized);
      }

      await _evaluateMatchingSearchAlerts(finalized);
      await _persistAllLocal();

      // Sincronização assíncrona PHP + Firebase RTDB
      unawaited(backends.upsertClassifiedListing(finalized.toJson()));
      unawaited(
        backends.syncRtdb(
          ClassifiedsRtdbPaths.listingItem(finalized.id),
          finalized.toJson(),
        ),
      );

      _statusBannerMessage = 'Anúncio "${finalized.title}" publicado com sucesso!';
      return (ok: true, errors: const <String>[], listing: finalized);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> updateListingStatus(
    String listingId,
    ClassifiedListingStatus status,
  ) async {
    final idx = _listings.indexWhere((l) => l.id == listingId);
    if (idx < 0) return;
    _listings[idx] = _listings[idx].copyWith(
      status: status,
      updatedAtIso: DateTime.now().toIso8601String(),
    );
    await _persistAllLocal();
    unawaited(
      backends.executeRouter(
        method: ClassifiedsBackendMethods.listingStatusChange,
        arguments: {'listing_id': listingId, 'status': status.code},
      ),
    );
    unawaited(
      backends.syncRtdb(
        ClassifiedsRtdbPaths.listingItem(listingId),
        _listings[idx].toJson(),
      ),
    );
    notifyListeners();
  }

  ClassifiedListing? latestListingById(String listingId) {
    final idx = _listings.indexWhere((l) => l.id == listingId);
    return idx >= 0 ? _listings[idx] : null;
  }

  List<ClassifiedsBoostOrder> boostOrdersForListing(String listingId) {
    return _boostOrders
        .where((o) => o.listingId == listingId)
        .toList(growable: false);
  }

  Future<ClassifiedsBoostOrder?> purchaseListingBoost({
    required ClassifiedListing listing,
    required BoostTier targetTier,
    String? couponCode,
    String paymentMethod = 'PIX',
    bool activateImmediately = true,
  }) async {
    if (targetTier == BoostTier.gratuito) return null;
    _busy = true;
    notifyListeners();
    try {
      final cleanCoupon = (couponCode ?? '').trim().toUpperCase();
      final finalPrice = creativeAdapters.calculateDiscountedBoostPrice(
        tier: targetTier,
        couponCode: cleanCoupon,
      );
      final normalizedMethod =
          paymentMethod.trim().toUpperCase() == 'CHECKOUT_PRO'
              ? 'CHECKOUT_PRO'
              : 'PIX';
      final receipt = await paymentGateway.createPixCharge(
        amount: finalPrice,
        description: 'Impulsionamento ${targetTier.label} • ${listing.title}',
        customerId: currentActorId,
      );
      final now = DateTime.now();
      final expires = now.add(Duration(days: targetTier.durationDays));
      final order = ClassifiedsBoostOrder(
        id: 'bst_${now.millisecondsSinceEpoch}',
        listingId: listing.id,
        sellerId: currentActorId,
        tier: targetTier,
        durationDays: targetTier.durationDays,
        amountBrl: finalPrice,
        paymentMethod: normalizedMethod,
        paymentStatus: activateImmediately
            ? 'active_pix_generated'
            : (normalizedMethod == 'PIX' ? 'pending_pix' : 'pending_payment'),
        pixCopyPaste: receipt.pixCopyPaste,
        checkoutUrl: receipt.checkoutUrl,
        couponCode: cleanCoupon,
        createdAtIso: now.toIso8601String(),
        activatedAtIso: activateImmediately ? now.toIso8601String() : '',
        expiresAtIso: expires.toIso8601String(),
      );
      _boostOrders.insert(0, order);

      if (activateImmediately) {
        final idx = _listings.indexWhere((l) => l.id == listing.id);
        if (idx >= 0) {
          _listings[idx] = _listings[idx].copyWith(
            boostTier: targetTier,
            boostExpiresAtIso: expires.toIso8601String(),
            updatedAtIso: now.toIso8601String(),
          );
          unawaited(
            backends.syncRtdb(
              ClassifiedsRtdbPaths.listingItem(listing.id),
              _listings[idx].toJson(),
            ),
          );
        }
      }

      await _persistAllLocal();
      unawaited(backends.createListingBoost(order.toJson()));
      unawaited(
        backends.syncRtdb(
          ClassifiedsRtdbPaths.boostOrder(order.id),
          order.toJson(),
        ),
      );
      _statusBannerMessage = activateImmediately
          ? '${targetTier.label} ativado para "${listing.title}"!'
          : 'Pedido ${targetTier.label} gerado para "${listing.title}". Conclua o pagamento para ativar os privilégios.';
      return order;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Confirma o pagamento do plano pago e promove imediatamente o classificado gratuito (ou faz upgrade/renovação).
  Future<({bool ok, ClassifiedsBoostOrder? order, ClassifiedListing? listing, String message})>
      confirmListingBoostPayment({
    required ClassifiedsBoostOrder order,
    required ClassifiedListing listing,
  }) async {
    _busy = true;
    notifyListeners();
    try {
      final now = DateTime.now();
      final expires = now.add(Duration(days: order.durationDays));
      final paidOrder = order.copyWith(
        paymentStatus: 'paid',
        activatedAtIso: now.toIso8601String(),
        expiresAtIso: expires.toIso8601String(),
      );

      final oIdx = _boostOrders.indexWhere((o) => o.id == order.id);
      if (oIdx >= 0) {
        _boostOrders[oIdx] = paidOrder;
      } else {
        _boostOrders.insert(0, paidOrder);
      }

      ClassifiedListing? updatedListing;
      final lIdx = _listings.indexWhere((l) => l.id == listing.id);
      if (lIdx >= 0) {
        updatedListing = _listings[lIdx].copyWith(
          boostTier: paidOrder.tier,
          boostExpiresAtIso: expires.toIso8601String(),
          updatedAtIso: now.toIso8601String(),
        );
        _listings[lIdx] = updatedListing;
      } else {
        updatedListing = listing.copyWith(
          boostTier: paidOrder.tier,
          boostExpiresAtIso: expires.toIso8601String(),
          updatedAtIso: now.toIso8601String(),
        );
      }

      await _persistAllLocal();

      String msg =
          'Classificado "${updatedListing.title}" impulsionado para ${paidOrder.tier.label} por ${paidOrder.durationDays} dias!';
      try {
        final resp = await backends.createListingBoost(paidOrder.toJson());
        if (resp['success'] == true) {
          final srvMsg = (resp['message'] ??
                  (resp['data'] is Map ? resp['data']['message'] : '') ??
                  '')
              .toString()
              .trim();
          if (srvMsg.isNotEmpty) msg = srvMsg;
        }
      } catch (_) {}

      unawaited(
        backends.syncRtdb(
          ClassifiedsRtdbPaths.boostOrder(paidOrder.id),
          paidOrder.toJson(),
        ),
      );
      unawaited(
        backends.syncRtdb(
          ClassifiedsRtdbPaths.listingItem(updatedListing.id),
          updatedListing.toJson(),
        ),
      );

      _statusBannerMessage = msg;
      return (
        ok: true,
        order: paidOrder,
        listing: updatedListing,
        message: msg,
      );
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  // =========================================================================
  // NEGOCIAÇÕES, PROPOSTAS, CHAT & CHAMADAS WEBRTC COMPRADOR <-> ANUNCIANTE
  // =========================================================================

  Future<NegotiationThread> openOrCreateNegotiationThread(
    ClassifiedListing listing,
  ) async {
    final existingIdx = _threads.indexWhere(
      (t) =>
          t.listingId == listing.id &&
          (t.buyerId == currentActorId || t.sellerId == currentActorId),
    );
    if (existingIdx >= 0) {
      final current = _threads[existingIdx];
      _threads[existingIdx] = NegotiationThread(
        id: current.id,
        listingId: current.listingId,
        listingTitle: current.listingTitle,
        listingThumbUrl: current.listingThumbUrl,
        listingPriceBrl: current.listingPriceBrl,
        buyerId: current.buyerId,
        buyerName: current.buyerName,
        sellerId: current.sellerId,
        sellerName: current.sellerName,
        lastMessageText: current.lastMessageText,
        lastMessageAtIso: current.lastMessageAtIso,
        unreadCount: 0,
        activeCallId: current.activeCallId,
        activeProposal: current.activeProposal,
        messages: current.messages,
      );
      await _persistAllLocal();
      notifyListeners();
      return _threads[existingIdx];
    }

    final nowIso = DateTime.now().toIso8601String();
    final thread = NegotiationThread(
      id: 'thr_${listing.id}_$currentActorId',
      listingId: listing.id,
      listingTitle: listing.title,
      listingThumbUrl: listing.photos.isNotEmpty ? listing.photos.first : '',
      listingPriceBrl: listing.priceBrl,
      buyerId: currentActorId,
      buyerName: currentActorName,
      sellerId: listing.sellerId,
      sellerName: listing.sellerName,
      lastMessageText: 'Negociação iniciada sobre ${listing.title}.',
      lastMessageAtIso: nowIso,
      messages: [
        NegotiationMessage(
          id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
          threadId: 'thr_${listing.id}_$currentActorId',
          senderId: currentActorId,
          senderName: currentActorName,
          senderRole: 'buyer',
          text:
              'Olá ${listing.sellerName}, tenho interesse no anúncio "${listing.title}". Ainda está disponível?',
          isRead: true,
          createdAtIso: nowIso,
        ),
      ],
    );
    _threads.insert(0, thread);
    await _persistAllLocal();
    unawaited(
      backends.syncRtdb(
        ClassifiedsRtdbPaths.negotiationThread(thread.id),
        thread.toJson(),
      ),
    );
    notifyListeners();
    return thread;
  }

  Future<void> sendNegotiationMessage({
    required String threadId,
    required String text,
    double? offeredPriceBrl,
    String attachmentUrl = '',
    String attachmentType = '',
  }) async {
    final idx = _threads.indexWhere((t) => t.id == threadId);
    if (idx < 0 || (text.trim().isEmpty && offeredPriceBrl == null)) return;

    final thread = _threads[idx];
    final nowIso = DateTime.now().toIso8601String();
    final msg = NegotiationMessage(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      threadId: threadId,
      senderId: currentActorId,
      senderName: currentActorName,
      senderRole: thread.sellerId == currentActorId ? 'seller' : 'buyer',
      text: text.trim().isNotEmpty
          ? text.trim()
          : 'Proposta enviada: R\$ ${offeredPriceBrl!.toStringAsFixed(2)}',
      attachmentUrl: attachmentUrl,
      attachmentType: attachmentType,
      offeredPriceBrl: offeredPriceBrl,
      isRead: true,
      createdAtIso: nowIso,
    );

    ProposalOffer? nextProposal = thread.activeProposal;
    if (offeredPriceBrl != null) {
      nextProposal = ProposalOffer(
        id: 'prop_${DateTime.now().millisecondsSinceEpoch}',
        listingId: thread.listingId,
        listingTitle: thread.listingTitle,
        threadId: threadId,
        buyerId: thread.buyerId,
        buyerName: thread.buyerName,
        sellerId: thread.sellerId,
        offeredPriceBrl: offeredPriceBrl,
        originalPriceBrl: thread.listingPriceBrl,
        message: msg.text,
        status: ProposalStatus.pendente,
        createdAtIso: nowIso,
      );
      unawaited(backends.submitProposalOffer(nextProposal.toJson()));
    }

    final updated = NegotiationThread(
      id: thread.id,
      listingId: thread.listingId,
      listingTitle: thread.listingTitle,
      listingThumbUrl: thread.listingThumbUrl,
      listingPriceBrl: thread.listingPriceBrl,
      buyerId: thread.buyerId,
      buyerName: thread.buyerName,
      sellerId: thread.sellerId,
      sellerName: thread.sellerName,
      lastMessageText: msg.text,
      lastMessageAtIso: nowIso,
      unreadCount: 0,
      activeCallId: thread.activeCallId,
      activeProposal: nextProposal,
      messages: [...thread.messages, msg],
    );
    _threads[idx] = updated;
    await _persistAllLocal();
    unawaited(
      backends.syncRtdb(
        ClassifiedsRtdbPaths.negotiationThread(threadId),
        updated.toJson(),
      ),
    );
    notifyListeners();
  }

  Future<void> respondToProposal({
    required String threadId,
    required ProposalStatus decision,
    double? counterOfferBrl,
  }) async {
    final idx = _threads.indexWhere((t) => t.id == threadId);
    if (idx < 0 || _threads[idx].activeProposal == null) return;

    final thread = _threads[idx];
    final currentProp = thread.activeProposal!;
    final nowIso = DateTime.now().toIso8601String();
    final updatedProp = ProposalOffer(
      id: currentProp.id,
      listingId: currentProp.listingId,
      listingTitle: currentProp.listingTitle,
      threadId: currentProp.threadId,
      buyerId: currentProp.buyerId,
      buyerName: currentProp.buyerName,
      sellerId: currentProp.sellerId,
      offeredPriceBrl: counterOfferBrl ?? currentProp.offeredPriceBrl,
      originalPriceBrl: currentProp.originalPriceBrl,
      tradeDescription: currentProp.tradeDescription,
      message: currentProp.message,
      status: decision,
      createdAtIso: currentProp.createdAtIso,
      respondedAtIso: nowIso,
    );

    final sysMsg = NegotiationMessage(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      threadId: threadId,
      senderId: currentActorId,
      senderName: currentActorName,
      senderRole: 'system',
      text: decision == ProposalStatus.aceita
          ? 'Proposta ACEITA por R\$ ${updatedProp.offeredPriceBrl.toStringAsFixed(2)}! Anúncio reservado para conclusão.'
          : decision == ProposalStatus.contraProposta
              ? 'Contraproposta enviada: R\$ ${updatedProp.offeredPriceBrl.toStringAsFixed(2)}'
              : 'Proposta recusada.',
      offeredPriceBrl: updatedProp.offeredPriceBrl,
      isRead: true,
      createdAtIso: nowIso,
    );

    _threads[idx] = NegotiationThread(
      id: thread.id,
      listingId: thread.listingId,
      listingTitle: thread.listingTitle,
      listingThumbUrl: thread.listingThumbUrl,
      listingPriceBrl: thread.listingPriceBrl,
      buyerId: thread.buyerId,
      buyerName: thread.buyerName,
      sellerId: thread.sellerId,
      sellerName: thread.sellerName,
      lastMessageText: sysMsg.text,
      lastMessageAtIso: nowIso,
      unreadCount: 0,
      activeCallId: thread.activeCallId,
      activeProposal: updatedProp,
      messages: [...thread.messages, sysMsg],
    );

    if (decision == ProposalStatus.aceita) {
      await updateListingStatus(
        thread.listingId,
        ClassifiedListingStatus.reservado,
      );
      creativeAdapters.deductListingStock(thread.listingId);
    }

    await _persistAllLocal();
    unawaited(backends.respondProposalOffer(updatedProp.toJson()));
    notifyListeners();
  }

  /// Inicia chamada WebRTC P2P diretamente dentro de uma negociação entre comprador, anunciante, vistoriador ou suporte.
  Future<void> startNegotiationVoiceCall({
    required NegotiationThread thread,
    String peerTargetLabel = 'Anunciante / Comprador',
  }) async {
    final targetPeerId =
        thread.sellerId == currentActorId ? thread.buyerId : thread.sellerId;
    voiceCallService.bindPeerDependencies(
      backend: backends.backend,
      firebaseService: firebaseService,
      notificationService: notificationService,
      localPeerId: currentActorId,
      localPeerName: currentActorName,
      contextId: thread.id,
      remotePeerId: targetPeerId,
      activeContactBridgeKey: thread.listingId,
    );
    await voiceCallService.startPeerVoiceCall(
      contextId: thread.id,
      remotePeerId: targetPeerId,
      remotePeerName: peerTargetLabel,
    );
  }

  // =========================================================================
  // AGENDA DE VISITAS, TEST-DRIVES & VISTORIAS COM CLIMA INTEGRADO
  // =========================================================================

  Future<({bool ok, String message, VisitInspectionSchedule? visit})>
      scheduleVisitForListing({
    required ClassifiedListing listing,
    required VisitScheduleType type,
    required DateTime scheduledAt,
    String notes = '',
  }) async {
    final res = await creativeAdapters.bookClassifiedsVisit(
      listing: listing,
      buyerId: currentActorId,
      visitType: type,
      startAt: scheduledAt,
      notes: notes,
    );
    if (!res.accepted || res.schedule == null) {
      return (ok: false, message: res.message, visit: null);
    }
    _visits.insert(0, res.schedule!);
    await _persistAllLocal();
    unawaited(backends.scheduleVisitInspection(res.schedule!.toJson()));
    unawaited(
      backends.syncRtdb(
        ClassifiedsRtdbPaths.visitSchedule(res.schedule!.id),
        res.schedule!.toJson(),
      ),
    );
    _statusBannerMessage = '${type.label} confirmada para ${listing.title}!';
    notifyListeners();
    return (ok: true, message: res.message, visit: res.schedule);
  }

  // =========================================================================
  // FAVORITOS & ALERTAS GEOLOCALIZADOS DE BUSCA
  // =========================================================================

  bool isListingFavorited(String listingId) {
    return _favorites.any((f) => f.listingId == listingId);
  }

  Future<void> toggleFavoriteListing(
    ClassifiedListing listing, {
    double? targetPriceAlertBrl,
  }) async {
    final idx = _favorites.indexWhere((f) => f.listingId == listing.id);
    final listingIdx = _listings.indexWhere((l) => l.id == listing.id);

    if (idx >= 0) {
      _favorites.removeAt(idx);
      if (listingIdx >= 0) {
        _listings[listingIdx] = _listings[listingIdx].copyWith(
          favoritesCount: math.max(0, _listings[listingIdx].favoritesCount - 1),
        );
      }
    } else {
      _favorites.insert(
        0,
        WatchlistFavorite(
          id: 'fav_${listing.id}',
          userId: currentActorId,
          listingId: listing.id,
          targetPriceAlertBrl: targetPriceAlertBrl,
          notifyPriceDrop: true,
          createdAtIso: DateTime.now().toIso8601String(),
        ),
      );
      if (listingIdx >= 0) {
        _listings[listingIdx] = _listings[listingIdx].copyWith(
          favoritesCount: _listings[listingIdx].favoritesCount + 1,
        );
      }
    }

    await _persistAllLocal();
    unawaited(
      backends.toggleWatchlistFavorite({
        'user_id': currentActorId,
        'listing_id': listing.id,
        'is_favorited': idx < 0,
      }),
    );
    notifyListeners();
  }

  Future<SearchAlertRule> saveSearchAlertRule({
    required String title,
    String queryText = '',
    ClassifiedCategory? category,
    String subcategory = '',
    String city = '',
    double? maxPriceBrl,
    double radiusKm = 40.0,
    bool onlyWithDelivery = false,
  }) async {
    final rule = SearchAlertRule(
      id: 'alr_${DateTime.now().millisecondsSinceEpoch}',
      userId: currentActorId,
      title: title.trim().isNotEmpty ? title.trim() : 'Alerta Nexus',
      queryText: queryText.trim(),
      category: category,
      subcategory: subcategory,
      city: city.trim(),
      maxPriceBrl: maxPriceBrl,
      radiusKm: radiusKm,
      onlyWithDelivery: onlyWithDelivery,
      pushEnabled: true,
    );
    _searchAlerts.insert(0, rule);
    await _persistAllLocal();
    unawaited(backends.saveSearchAlertRule(rule.toJson()));
    unawaited(
      backends.syncRtdb(
        '${ClassifiedsRtdbPaths.userAlerts(currentActorId)}/${rule.id}',
        rule.toJson(),
      ),
    );
    _statusBannerMessage = 'Alerta "${rule.title}" salvo no radar!';
    notifyListeners();
    return rule;
  }

  Future<void> deleteSearchAlertRule(String alertId) async {
    _searchAlerts.removeWhere((a) => a.id == alertId);
    await _persistAllLocal();
    notifyListeners();
  }

  Future<void> _evaluateMatchingSearchAlerts(ClassifiedListing listing) async {
    for (int i = 0; i < _searchAlerts.length; i++) {
      final rule = _searchAlerts[i];
      if (!rule.pushEnabled) continue;
      if (rule.category != null && rule.category != listing.category) continue;
      if (rule.maxPriceBrl != null && listing.priceBrl > rule.maxPriceBrl!) {
        continue;
      }
      if (rule.onlyWithDelivery && !listing.location.deliveryAvailable) {
        continue;
      }
      if (rule.queryText.isNotEmpty) {
        final hay =
            '${listing.title} ${listing.description} ${listing.subcategory}'
                .toLowerCase();
        if (!hay.contains(rule.queryText.toLowerCase())) continue;
      }

      _searchAlerts[i] = SearchAlertRule(
        id: rule.id,
        userId: rule.userId,
        title: rule.title,
        queryText: rule.queryText,
        category: rule.category,
        subcategory: rule.subcategory,
        city: rule.city,
        stateCode: rule.stateCode,
        maxPriceBrl: rule.maxPriceBrl,
        minPriceBrl: rule.minPriceBrl,
        radiusKm: rule.radiusKm,
        onlyWithDelivery: rule.onlyWithDelivery,
        pushEnabled: rule.pushEnabled,
        emailEnabled: rule.emailEnabled,
        matchesCount: rule.matchesCount + 1,
        lastMatchedAtIso: DateTime.now().toIso8601String(),
      );

      if (notificationService.initialized) {
        unawaited(
          notificationService.showHeadsUpLocalNotification(
            title: 'Alerta Nexus: ${rule.title}',
            body:
                '${listing.title} por R\$ ${listing.priceBrl.toStringAsFixed(2)} em ${listing.location.city}',
            data: {'listing_id': listing.id, 'action': 'open_listing'},
          ),
        );
      }
    }
  }

  // =========================================================================
  // LOJAS / VITRINES PRO, ESTOQUE EM LOTES & MODERAÇÃO
  // =========================================================================

  Future<SellerStorefront> saveMyStorefront(SellerStorefront storefront) async {
    _myStorefront = storefront;
    _storefrontsBySeller[storefront.sellerId] = storefront;
    await _persistAllLocal();
    unawaited(backends.upsertSellerStorefront(storefront.toJson()));
    unawaited(
      backends.syncRtdb(
        ClassifiedsRtdbPaths.storefront(storefront.sellerId),
        storefront.toJson(),
      ),
    );
    _statusBannerMessage = 'Vitrine "${storefront.storeName}" atualizada!';
    notifyListeners();
    return storefront;
  }

  Future<ListingStockBatch> addStockBatch(ListingStockBatch batch) async {
    _stockBatches.insert(0, batch);
    creativeAdapters.registerAndBindStockBatch(batch);
    await _persistAllLocal();
    unawaited(backends.upsertStockBatch(batch.toJson()));
    notifyListeners();
    return batch;
  }

  Future<ModerationReport> submitModerationReport({
    required String listingId,
    required String reasonCode,
    required String description,
  }) async {
    final report = ModerationReport(
      id: 'rep_${DateTime.now().millisecondsSinceEpoch}',
      listingId: listingId,
      reporterId: currentActorId,
      reasonCode: reasonCode,
      description: description.trim(),
      createdAtIso: DateTime.now().toIso8601String(),
    );
    _moderationReports.insert(0, report);
    await _persistAllLocal();
    unawaited(backends.submitModerationReport(report.toJson()));
    unawaited(
      backends.syncRtdb(
        ClassifiedsRtdbPaths.moderationTicket(report.id),
        report.toJson(),
      ),
    );
    _statusBannerMessage = 'Denúncia registrada para auditoria antifraude.';
    notifyListeners();
    return report;
  }

  // =========================================================================
  // CATÁLOGO INICIAL COMPLETO PARA EXPLORAÇÃO IMEDIATA NAS 5 MACROCATEGORIAS
  // =========================================================================

  void _seedInitialMarketplaceCatalog() {
    final nowIso = DateTime.now().toIso8601String();
    final futureBoost = DateTime.now().add(const Duration(days: 15)).toIso8601String();

    _myStorefront = SellerStorefront(
      sellerId: currentActorId,
      storeName: 'Nexus Prime Showcase',
      slug: 'nexus-prime-showcase',
      verifiedKyc: true,
      bio: 'Curadoria oficial de veículos revisados, imóveis selecionados, eletrônicos e instrumentos musicais com vistoria assistida.',
      city: 'São Paulo',
      stateCode: 'SP',
      activeListingsCount: 6,
      completedSalesCount: 42,
      ratingAverage: 4.9,
      responseRatePct: 99.0,
      supportsEscrow: true,
      acceptsTradeIn: true,
      createdAtIso: nowIso,
    );
    _storefrontsBySeller[currentActorId] = _myStorefront!;

    _listings.addAll([
      ClassifiedListing(
        id: 'nx_veh_civic_2022',
        sellerId: 'store_nexus_motors',
        sellerName: 'Prime Motors Verificada',
        sellerVerified: true,
        sellerRating: 4.9,
        title: 'Honda Civic Touring 1.5 Turbo 2022 • Único Dono',
        description:
            'Veículo revisado em concessionária, teto solar, manual e chave reserva. Aceita vistoria ao vivo via WebRTC ou agendamento presencial de test-drive.',
        category: ClassifiedCategory.veiculos,
        subcategory: 'Carros Passeio & SUVs',
        condition: ListingCondition.seminovo,
        boostTier: BoostTier.superVitrineDiamante,
        priceBrl: 148900.0,
        acceptsTrade: true,
        negotiable: true,
        tags: ['honda', 'civic', 'turbo', 'unico_dono', 'laudo_aprovado'],
        dynamicSpecs: const {
          'marca_modelo': 'Honda Civic Touring',
          'ano_modelo': 2022,
          'quilometragem': 31400,
          'combustivel': 'Gasolina',
          'cambio': 'CVT',
          'placa_final': '4',
          'ipva_pago': true,
        },
        location: const ClassifiedLocationInfo(
          city: 'São Paulo',
          stateCode: 'SP',
          neighborhood: 'Moema',
          lat: -23.6012,
          lng: -46.6653,
          deliveryAvailable: false,
          pickupAvailable: true,
        ),
        viewsCount: 418,
        favoritesCount: 39,
        weatherScore: 95.0,
        qrDeepLink: 'nexusclassificados://anuncio/nx_veh_civic_2022',
        createdAtIso: nowIso,
        updatedAtIso: nowIso,
        boostExpiresAtIso: futureBoost,
      ),
      ClassifiedListing(
        id: 'nx_imo_moema_2q',
        sellerId: 'store_nexus_imoveis',
        sellerName: 'Vanguard Imóveis PRO',
        sellerVerified: true,
        sellerRating: 4.8,
        title: 'Apartamento Studio Alto Padrão 78m² • Varanda Gourmet',
        description:
            'Face norte com excelente iluminação solar, 2 suítes, 2 vagas cobertas, lazer completo no condomínio e documentação pronta para financiamento.',
        category: ClassifiedCategory.imoveis,
        subcategory: 'Apartamentos (Venda)',
        condition: ListingCondition.seminovo,
        boostTier: BoostTier.topoOuro,
        priceBrl: 895000.0,
        acceptsTrade: false,
        negotiable: true,
        tags: ['apartamento', 'varanda', 'sol_da_manha', 'financiamento'],
        dynamicSpecs: const {
          'operacao': 'Venda',
          'area_m2': 78,
          'quartos': 2,
          'vagas_garagem': 2,
          'condominio_brl': 780,
          'aceita_financiamento': true,
        },
        location: const ClassifiedLocationInfo(
          city: 'São Paulo',
          stateCode: 'SP',
          neighborhood: 'Itaim Bibi',
          lat: -23.5844,
          lng: -46.6788,
          deliveryAvailable: false,
          pickupAvailable: true,
        ),
        viewsCount: 284,
        favoritesCount: 27,
        weatherScore: 94.0,
        qrDeepLink: 'nexusclassificados://anuncio/nx_imo_moema_2q',
        createdAtIso: nowIso,
        updatedAtIso: nowIso,
        boostExpiresAtIso: futureBoost,
      ),
      ClassifiedListing(
        id: 'nx_prod_fender_strat',
        sellerId: currentActorId,
        sellerName: currentActorName,
        sellerVerified: true,
        sellerRating: 5.0,
        title: 'Guitarra Fender Stratocaster Player Series + Áudio Demo',
        description:
            'Timbre clássico americano com captadores Alnico V, regulada por luthier. Ouça o teste sonoro e visualize a partitura/fraseado direto no anúncio.',
        category: ClassifiedCategory.produtos,
        subcategory: 'Instrumentos Musicais & Áudio PRO',
        condition: ListingCondition.seminovo,
        boostTier: BoostTier.destaquePrata,
        priceBrl: 5400.0,
        acceptsTrade: true,
        negotiable: true,
        musicSheetAbc:
            'X:1\nT:Demo Stratocaster Clean\nM:4/4\nL:1/8\nK:C\nE2 G2 A2 c2 | d2 c2 A2 G2 | E4 z4 |',
        tags: ['guitarra', 'fender', 'audio_demo', 'envio_seguro'],
        dynamicSpecs: const {
          'marca': 'Fender',
          'modelo': 'Player Stratocaster',
          'garantia_meses': 3,
          'voltagem': 'Não se aplica',
          'nota_fiscal': true,
        },
        location: const ClassifiedLocationInfo(
          city: 'São Paulo',
          stateCode: 'SP',
          neighborhood: 'Pinheiros',
          lat: -23.5672,
          lng: -46.6939,
          deliveryAvailable: true,
          pickupAvailable: true,
          deliveryRadiusKm: 45,
        ),
        weightKg: 4.8,
        dimensionsCm: '105x38x12',
        stockQuantity: 1,
        viewsCount: 192,
        favoritesCount: 18,
        weatherScore: 91.0,
        qrDeepLink: 'nexusclassificados://anuncio/nx_prod_fender_strat',
        createdAtIso: nowIso,
        updatedAtIso: nowIso,
        boostExpiresAtIso: futureBoost,
      ),
      ClassifiedListing(
        id: 'nx_serv_climatizacao',
        sellerId: 'store_clima_tec',
        sellerName: 'ClimaTec Engenharia',
        sellerVerified: true,
        sellerRating: 4.9,
        title: 'Instalação & Higienização de Ar-Condicionado Inverter',
        description:
            'Atendimento técnico rápido com bomba de vácuo, teste de estanqueidade e emissão de NFS-e automática pelo Nexus.',
        category: ClassifiedCategory.servicos,
        subcategory: 'Manutenção & Refrigeração',
        condition: ListingCondition.sobConsulta,
        boostTier: BoostTier.destaquePrata,
        priceBrl: 380.0,
        acceptsTrade: false,
        negotiable: true,
        tags: ['ar_condicionado', 'instalacao', 'inverter', 'nfse'],
        dynamicSpecs: const {
          'atendimento_modo': 'Presencial no Local',
          'unidade_cobranca': 'Por Serviço Fechado',
          'horario_atendimento': 'Seg a Sáb • 08h às 20h',
          'emite_nfse': true,
        },
        location: const ClassifiedLocationInfo(
          city: 'São Paulo',
          stateCode: 'SP',
          neighborhood: 'Vila Mariana',
          lat: -23.5892,
          lng: -46.6347,
          deliveryAvailable: true,
          pickupAvailable: false,
          deliveryRadiusKm: 35,
        ),
        viewsCount: 136,
        favoritesCount: 14,
        weatherScore: 98.0,
        qrDeepLink: 'nexusclassificados://anuncio/nx_serv_climatizacao',
        createdAtIso: nowIso,
        updatedAtIso: nowIso,
      ),
      ClassifiedListing(
        id: 'nx_vaga_flutter_senior',
        sellerId: 'store_nexus_tech',
        sellerName: 'Nexus Labs Hiring',
        sellerVerified: true,
        sellerRating: 5.0,
        title: 'Desenvolvedor(a) Flutter / WebRTC Sênior • Remoto',
        description:
            'Atuação em super apps em tempo real com Flutter, Firebase RTDB, arquitetura modular e integrações de pagamento.',
        category: ClassifiedCategory.vagasOportunidades,
        subcategory: 'Tecnologia, Dados & Design',
        condition: ListingCondition.sobConsulta,
        boostTier: BoostTier.gratuito,
        priceBrl: 14500.0,
        acceptsTrade: false,
        negotiable: false,
        tags: ['flutter', 'dart', 'webrtc', 'remoto', 'pj_ou_clt'],
        dynamicSpecs: const {
          'regime_contrato': 'PJ / MEI',
          'modelo_trabalho': '100% Remoto',
          'experiencia_nivel': 'Sênior',
          'salario_combinar': true,
        },
        location: const ClassifiedLocationInfo(
          city: 'São Paulo',
          stateCode: 'SP',
          neighborhood: 'Bela Vista',
          lat: -23.5614,
          lng: -46.6559,
          deliveryAvailable: false,
          pickupAvailable: false,
        ),
        viewsCount: 310,
        favoritesCount: 44,
        weatherScore: 90.0,
        qrDeepLink: 'nexusclassificados://anuncio/nx_vaga_flutter_senior',
        createdAtIso: nowIso,
        updatedAtIso: nowIso,
      ),
    ]);

    _threads.add(
      NegotiationThread(
        id: 'thr_demo_civic_01',
        listingId: 'nx_veh_civic_2022',
        listingTitle: 'Honda Civic Touring 1.5 Turbo 2022 • Único Dono',
        listingPriceBrl: 148900.0,
        buyerId: currentActorId,
        buyerName: currentActorName,
        sellerId: 'store_nexus_motors',
        sellerName: 'Prime Motors Verificada',
        lastMessageText: 'Olá! Podemos agendar o test-drive ou vistoria ao vivo ainda hoje.',
        lastMessageAtIso: nowIso,
        unreadCount: 1,
        messages: [
          NegotiationMessage(
            id: 'msg_seed_1',
            threadId: 'thr_demo_civic_01',
            senderId: 'store_nexus_motors',
            senderName: 'Prime Motors Verificada',
            senderRole: 'seller',
            text:
                'Olá! O Civic Touring está com laudo cautelar 100% aprovado. Podemos agendar test-drive ou chamada WebRTC ao vivo.',
            isRead: false,
            createdAtIso: nowIso,
          ),
        ],
      ),
    );

    _stockBatches.add(
      ListingStockBatch(
        id: 'lot_strat_01',
        sellerId: currentActorId,
        listingId: 'nx_prod_fender_strat',
        skuCode: 'FNDR-STRAT-PLY-01',
        batchLabel: 'Lote Estúdio Pinheiros',
        quantityAvailable: 1,
        unitCostBrl: 4100.0,
        weightGrams: 4800,
        ncmCode: '92079010',
        updatedAtIso: nowIso,
      ),
    );
  }
}
