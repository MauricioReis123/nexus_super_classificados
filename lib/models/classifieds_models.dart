/// Modelos Canônicos do Nexus Super Classificados
/// Cobre 100% do domínio de classificados: anúncios multi-categoria, lojas/vitrines,
/// negociações/propostas/chat, chamadas WebRTC, agenda de visitas/vistorias,
/// favoritos, alertas geolocalizados, estoque/lotes, impulsionamentos e boletins climáticos.

enum ClassifiedCategory {
  produtos('produtos', 'Produtos'),
  servicos('servicos', 'Serviços'),
  veiculos('veiculos', 'Veículos'),
  imoveis('imoveis', 'Imóveis'),
  vagasOportunidades('vagas_oportunidades', 'Vagas & Oportunidades');

  final String code;
  final String label;
  const ClassifiedCategory(this.code, this.label);

  static ClassifiedCategory fromCode(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final value in ClassifiedCategory.values) {
      if (value.code == normalized) return value;
    }
    return ClassifiedCategory.produtos;
  }
}

enum ListingCondition {
  novo('novo', 'Novo'),
  seminovo('seminovo', 'Seminovo'),
  usado('usado', 'Usado'),
  pecas('pecas', 'Para Peças / Reparo'),
  sobConsulta('sob_consulta', 'Sob Consulta / Serviço');

  final String code;
  final String label;
  const ListingCondition(this.code, this.label);

  static ListingCondition fromCode(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final value in ListingCondition.values) {
      if (value.code == normalized) return value;
    }
    return ListingCondition.usado;
  }
}

enum BoostTier {
  gratuito('gratuito', 'Gratuito', 0.0, 30),
  destaquePrata('destaque_prata', 'Destaque Prata', 19.90, 7),
  topoOuro('topo_ouro', 'Topo Ouro', 49.90, 15),
  superVitrineDiamante('super_vitrine_diamante', 'Super Vitrine Diamante', 99.90, 30);

  final String code;
  final String label;
  final double priceBrl;
  final int durationDays;
  const BoostTier(this.code, this.label, this.priceBrl, this.durationDays);

  static BoostTier fromCode(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final value in BoostTier.values) {
      if (value.code == normalized) return value;
    }
    return BoostTier.gratuito;
  }
}

enum ClassifiedListingStatus {
  rascunho('rascunho', 'Rascunho'),
  ativo('ativo', 'Ativo'),
  emNegociacao('em_negociacao', 'Em Negociação'),
  reservado('reservado', 'Reservado'),
  vendido('vendido', 'Vendido / Concluído'),
  expirado('expirado', 'Expirado'),
  pausado('pausado', 'Pausado');

  final String code;
  final String label;
  const ClassifiedListingStatus(this.code, this.label);

  static ClassifiedListingStatus fromCode(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final value in ClassifiedListingStatus.values) {
      if (value.code == normalized) return value;
    }
    return ClassifiedListingStatus.ativo;
  }
}

enum ProposalStatus {
  pendente('pendente', 'Aguardando Resposta'),
  contraProposta('contra_proposta', 'Contraproposta'),
  aceita('aceita', 'Aceita'),
  recusada('recusada', 'Recusada'),
  expirada('expirada', 'Expirada'),
  cancelada('cancelada', 'Cancelada');

  final String code;
  final String label;
  const ProposalStatus(this.code, this.label);

  static ProposalStatus fromCode(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final value in ProposalStatus.values) {
      if (value.code == normalized) return value;
    }
    return ProposalStatus.pendente;
  }
}

enum VisitScheduleType {
  visitaPresencial('visita_presencial', 'Visita Presencial'),
  testDrive('test_drive', 'Test-Drive'),
  vistoriaTecnica('vistoria_tecnica', 'Vistoria Técnica'),
  entregaCombinada('entrega_combinada', 'Entrega / Retirada Combinada'),
  chamadaVideoAoVivo('chamada_video_ao_vivo', 'Demonstração Ao Vivo (WebRTC)');

  final String code;
  final String label;
  const VisitScheduleType(this.code, this.label);

  static VisitScheduleType fromCode(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final value in VisitScheduleType.values) {
      if (value.code == normalized) return value;
    }
    return VisitScheduleType.visitaPresencial;
  }
}

enum VisitScheduleStatus {
  agendada('agendada', 'Agendada'),
  confirmada('confirmada', 'Confirmada'),
  emDeslocamento('em_deslocamento', 'Em Deslocamento'),
  concluida('concluida', 'Concluída'),
  cancelada('cancelada', 'Cancelada');

  final String code;
  final String label;
  const VisitScheduleStatus(this.code, this.label);

  static VisitScheduleStatus fromCode(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final value in VisitScheduleStatus.values) {
      if (value.code == normalized) return value;
    }
    return VisitScheduleStatus.agendada;
  }
}

enum ClassifiedUserRole {
  visitorBuyer('visitor_buyer', 'Visitante / Comprador'),
  individualSeller('individual_seller', 'Anunciante Particular'),
  corporateStore('corporate_store', 'Lojista / Empresa PRO'),
  inspectorModerator('inspector_moderator', 'Vistoriador / Moderador'),
  appOwner('app_owner', 'Proprietário do Ecossistema');

  final String code;
  final String label;
  const ClassifiedUserRole(this.code, this.label);

  static ClassifiedUserRole fromCode(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final value in ClassifiedUserRole.values) {
      if (value.code == normalized) return value;
    }
    return ClassifiedUserRole.individualSeller;
  }
}

enum ClassifiedsMainTab {
  explorar('explorar', 'Explorar'),
  anunciar('anunciar', 'Anunciar'),
  negociacoes('negociacoes', 'Negociações'),
  lojasCaixa('lojas_caixa', 'Lojas & Caixa'),
  favoritosAlertas('favoritos_alertas', 'Favoritos'),
  perfilHub('perfil_hub', 'Perfil & Hub');

  final String id;
  final String label;
  const ClassifiedsMainTab(this.id, this.label);
}

double _toDouble(dynamic value, [double fallback = 0.0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().replaceAll(',', '.')) ?? fallback;
}

int _toInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ?? fallback;
}

bool _toBool(dynamic value, [bool fallback = false]) {
  if (value == null) return fallback;
  if (value is bool) return value;
  final s = value.toString().trim().toLowerCase();
  if (s == 'true' || s == '1' || s == 'sim' || s == 'yes') return true;
  if (s == 'false' || s == '0' || s == 'nao' || s == 'não' || s == 'no') {
    return false;
  }
  return fallback;
}

List<String> _toStringList(dynamic raw) {
  if (raw is List) {
    return raw.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
  }
  return const [];
}

class ClassifiedLocationInfo {
  final String city;
  final String stateCode;
  final String neighborhood;
  final String postalCode;
  final double lat;
  final double lng;
  final bool deliveryAvailable;
  final bool pickupAvailable;
  final double deliveryRadiusKm;

  const ClassifiedLocationInfo({
    required this.city,
    required this.stateCode,
    this.neighborhood = '',
    this.postalCode = '',
    required this.lat,
    required this.lng,
    this.deliveryAvailable = true,
    this.pickupAvailable = true,
    this.deliveryRadiusKm = 25.0,
  });

  factory ClassifiedLocationInfo.fromJson(Map<String, dynamic> json) {
    return ClassifiedLocationInfo(
      city: (json['city'] ?? 'São Paulo').toString(),
      stateCode: (json['state_code'] ?? 'SP').toString(),
      neighborhood: (json['neighborhood'] ?? '').toString(),
      postalCode: (json['postal_code'] ?? '').toString(),
      lat: _toDouble(json['lat'], -23.5505),
      lng: _toDouble(json['lng'], -46.6333),
      deliveryAvailable: _toBool(json['delivery_available'], true),
      pickupAvailable: _toBool(json['pickup_available'], true),
      deliveryRadiusKm: _toDouble(json['delivery_radius_km'], 25.0),
    );
  }

  Map<String, dynamic> toJson() => {
        'city': city,
        'state_code': stateCode,
        'neighborhood': neighborhood,
        'postal_code': postalCode,
        'lat': lat,
        'lng': lng,
        'delivery_available': deliveryAvailable,
        'pickup_available': pickupAvailable,
        'delivery_radius_km': deliveryRadiusKm,
      };
}

class ClassifiedListing {
  final String id;
  final String sellerId;
  final String sellerName;
  final bool sellerVerified;
  final double sellerRating;
  final String title;
  final String description;
  final ClassifiedCategory category;
  final String subcategory;
  final ListingCondition condition;
  final ClassifiedListingStatus status;
  final BoostTier boostTier;
  final double priceBrl;
  final bool acceptsTrade;
  final bool negotiable;
  final List<String> photos;
  final String audioPreviewUrl;
  final String musicSheetAbc;
  final List<String> tags;
  final Map<String, dynamic> dynamicSpecs;
  final ClassifiedLocationInfo location;
  final double weightKg;
  final String dimensionsCm;
  final int stockQuantity;
  final int viewsCount;
  final int favoritesCount;
  final String weatherRiskTag;
  final double weatherScore;
  final String qrDeepLink;
  final String createdAtIso;
  final String updatedAtIso;
  final String boostExpiresAtIso;

  const ClassifiedListing({
    required this.id,
    required this.sellerId,
    required this.sellerName,
    this.sellerVerified = false,
    this.sellerRating = 5.0,
    required this.title,
    required this.description,
    required this.category,
    required this.subcategory,
    this.condition = ListingCondition.usado,
    this.status = ClassifiedListingStatus.ativo,
    this.boostTier = BoostTier.gratuito,
    required this.priceBrl,
    this.acceptsTrade = false,
    this.negotiable = true,
    this.photos = const [],
    this.audioPreviewUrl = '',
    this.musicSheetAbc = '',
    this.tags = const [],
    this.dynamicSpecs = const {},
    required this.location,
    this.weightKg = 1.0,
    this.dimensionsCm = '30x20x15',
    this.stockQuantity = 1,
    this.viewsCount = 0,
    this.favoritesCount = 0,
    this.weatherRiskTag = 'clima_favoravel',
    this.weatherScore = 95.0,
    this.qrDeepLink = '',
    required this.createdAtIso,
    required this.updatedAtIso,
    this.boostExpiresAtIso = '',
  });

  bool get isBoosted => boostTier != BoostTier.gratuito;

  factory ClassifiedListing.fromJson(Map<String, dynamic> json) {
    final locRaw = json['location'];
    final specsRaw = json['dynamic_specs'];
    return ClassifiedListing(
      id: (json['id'] ?? '').toString(),
      sellerId: (json['seller_id'] ?? '').toString(),
      sellerName: (json['seller_name'] ?? 'Anunciante Nexus').toString(),
      sellerVerified: _toBool(json['seller_verified'], false),
      sellerRating: _toDouble(json['seller_rating'], 5.0),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      category: ClassifiedCategory.fromCode(json['category']?.toString()),
      subcategory: (json['subcategory'] ?? 'Geral').toString(),
      condition: ListingCondition.fromCode(json['condition']?.toString()),
      status: ClassifiedListingStatus.fromCode(json['status']?.toString()),
      boostTier: BoostTier.fromCode(json['boost_tier']?.toString()),
      priceBrl: _toDouble(json['price_brl'], 0.0),
      acceptsTrade: _toBool(json['accepts_trade'], false),
      negotiable: _toBool(json['negotiable'], true),
      photos: _toStringList(json['photos']),
      audioPreviewUrl: (json['audio_preview_url'] ?? '').toString(),
      musicSheetAbc: (json['music_sheet_abc'] ?? '').toString(),
      tags: _toStringList(json['tags']),
      dynamicSpecs: specsRaw is Map
          ? Map<String, dynamic>.from(specsRaw)
          : const <String, dynamic>{},
      location: locRaw is Map
          ? ClassifiedLocationInfo.fromJson(Map<String, dynamic>.from(locRaw))
          : const ClassifiedLocationInfo(
              city: 'São Paulo',
              stateCode: 'SP',
              lat: -23.5505,
              lng: -46.6333,
            ),
      weightKg: _toDouble(json['weight_kg'], 1.0),
      dimensionsCm: (json['dimensions_cm'] ?? '30x20x15').toString(),
      stockQuantity: _toInt(json['stock_quantity'], 1),
      viewsCount: _toInt(json['views_count'], 0),
      favoritesCount: _toInt(json['favorites_count'], 0),
      weatherRiskTag: (json['weather_risk_tag'] ?? 'clima_favoravel').toString(),
      weatherScore: _toDouble(json['weather_score'], 95.0),
      qrDeepLink: (json['qr_deep_link'] ?? '').toString(),
      createdAtIso: (json['created_at_iso'] ?? '').toString(),
      updatedAtIso: (json['updated_at_iso'] ?? '').toString(),
      boostExpiresAtIso: (json['boost_expires_at_iso'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'seller_id': sellerId,
        'seller_name': sellerName,
        'seller_verified': sellerVerified,
        'seller_rating': sellerRating,
        'title': title,
        'description': description,
        'category': category.code,
        'subcategory': subcategory,
        'condition': condition.code,
        'status': status.code,
        'boost_tier': boostTier.code,
        'price_brl': priceBrl,
        'accepts_trade': acceptsTrade,
        'negotiable': negotiable,
        'photos': photos,
        'audio_preview_url': audioPreviewUrl,
        'music_sheet_abc': musicSheetAbc,
        'tags': tags,
        'dynamic_specs': dynamicSpecs,
        'location': location.toJson(),
        'weight_kg': weightKg,
        'dimensions_cm': dimensionsCm,
        'stock_quantity': stockQuantity,
        'views_count': viewsCount,
        'favorites_count': favoritesCount,
        'weather_risk_tag': weatherRiskTag,
        'weather_score': weatherScore,
        'qr_deep_link': qrDeepLink,
        'created_at_iso': createdAtIso,
        'updated_at_iso': updatedAtIso,
        'boost_expires_at_iso': boostExpiresAtIso,
      };

  ClassifiedListing copyWith({
    String? title,
    String? description,
    ClassifiedCategory? category,
    String? subcategory,
    ListingCondition? condition,
    ClassifiedListingStatus? status,
    BoostTier? boostTier,
    double? priceBrl,
    bool? acceptsTrade,
    bool? negotiable,
    List<String>? photos,
    String? audioPreviewUrl,
    String? musicSheetAbc,
    List<String>? tags,
    Map<String, dynamic>? dynamicSpecs,
    ClassifiedLocationInfo? location,
    double? weightKg,
    String? dimensionsCm,
    int? stockQuantity,
    int? viewsCount,
    int? favoritesCount,
    String? weatherRiskTag,
    double? weatherScore,
    String? updatedAtIso,
    String? boostExpiresAtIso,
  }) {
    return ClassifiedListing(
      id: id,
      sellerId: sellerId,
      sellerName: sellerName,
      sellerVerified: sellerVerified,
      sellerRating: sellerRating,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      subcategory: subcategory ?? this.subcategory,
      condition: condition ?? this.condition,
      status: status ?? this.status,
      boostTier: boostTier ?? this.boostTier,
      priceBrl: priceBrl ?? this.priceBrl,
      acceptsTrade: acceptsTrade ?? this.acceptsTrade,
      negotiable: negotiable ?? this.negotiable,
      photos: photos ?? this.photos,
      audioPreviewUrl: audioPreviewUrl ?? this.audioPreviewUrl,
      musicSheetAbc: musicSheetAbc ?? this.musicSheetAbc,
      tags: tags ?? this.tags,
      dynamicSpecs: dynamicSpecs ?? this.dynamicSpecs,
      location: location ?? this.location,
      weightKg: weightKg ?? this.weightKg,
      dimensionsCm: dimensionsCm ?? this.dimensionsCm,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      viewsCount: viewsCount ?? this.viewsCount,
      favoritesCount: favoritesCount ?? this.favoritesCount,
      weatherRiskTag: weatherRiskTag ?? this.weatherRiskTag,
      weatherScore: weatherScore ?? this.weatherScore,
      qrDeepLink: qrDeepLink,
      createdAtIso: createdAtIso,
      updatedAtIso: updatedAtIso ?? this.updatedAtIso,
      boostExpiresAtIso: boostExpiresAtIso ?? this.boostExpiresAtIso,
    );
  }
}

class SellerStorefront {
  final String sellerId;
  final String storeName;
  final String slug;
  final String documentNumber;
  final bool verifiedKyc;
  final String bio;
  final String bannerUrl;
  final String logoUrl;
  final String address;
  final String city;
  final String stateCode;
  final int activeListingsCount;
  final int completedSalesCount;
  final double ratingAverage;
  final double responseRatePct;
  final bool supportsEscrow;
  final bool acceptsTradeIn;
  final String pixKey;
  final String createdAtIso;

  const SellerStorefront({
    required this.sellerId,
    required this.storeName,
    required this.slug,
    this.documentNumber = '',
    this.verifiedKyc = false,
    this.bio = '',
    this.bannerUrl = '',
    this.logoUrl = '',
    this.address = '',
    required this.city,
    required this.stateCode,
    this.activeListingsCount = 0,
    this.completedSalesCount = 0,
    this.ratingAverage = 5.0,
    this.responseRatePct = 98.0,
    this.supportsEscrow = true,
    this.acceptsTradeIn = false,
    this.pixKey = '',
    required this.createdAtIso,
  });

  factory SellerStorefront.fromJson(Map<String, dynamic> json) {
    return SellerStorefront(
      sellerId: (json['seller_id'] ?? '').toString(),
      storeName: (json['store_name'] ?? 'Vitrine Nexus').toString(),
      slug: (json['slug'] ?? '').toString(),
      documentNumber: (json['document_number'] ?? '').toString(),
      verifiedKyc: _toBool(json['verified_kyc'], false),
      bio: (json['bio'] ?? '').toString(),
      bannerUrl: (json['banner_url'] ?? '').toString(),
      logoUrl: (json['logo_url'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      city: (json['city'] ?? 'São Paulo').toString(),
      stateCode: (json['state_code'] ?? 'SP').toString(),
      activeListingsCount: _toInt(json['active_listings_count'], 0),
      completedSalesCount: _toInt(json['completed_sales_count'], 0),
      ratingAverage: _toDouble(json['rating_average'], 5.0),
      responseRatePct: _toDouble(json['response_rate_pct'], 98.0),
      supportsEscrow: _toBool(json['supports_escrow'], true),
      acceptsTradeIn: _toBool(json['accepts_trade_in'], false),
      pixKey: (json['pix_key'] ?? '').toString(),
      createdAtIso: (json['created_at_iso'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'seller_id': sellerId,
        'store_name': storeName,
        'slug': slug,
        'document_number': documentNumber,
        'verified_kyc': verifiedKyc,
        'bio': bio,
        'banner_url': bannerUrl,
        'logo_url': logoUrl,
        'address': address,
        'city': city,
        'state_code': stateCode,
        'active_listings_count': activeListingsCount,
        'completed_sales_count': completedSalesCount,
        'rating_average': ratingAverage,
        'response_rate_pct': responseRatePct,
        'supports_escrow': supportsEscrow,
        'accepts_trade_in': acceptsTradeIn,
        'pix_key': pixKey,
        'created_at_iso': createdAtIso,
      };
}

class ProposalOffer {
  final String id;
  final String listingId;
  final String listingTitle;
  final String threadId;
  final String buyerId;
  final String buyerName;
  final String sellerId;
  final double offeredPriceBrl;
  final double originalPriceBrl;
  final String tradeDescription;
  final String message;
  final ProposalStatus status;
  final String createdAtIso;
  final String respondedAtIso;

  const ProposalOffer({
    required this.id,
    required this.listingId,
    required this.listingTitle,
    required this.threadId,
    required this.buyerId,
    required this.buyerName,
    required this.sellerId,
    required this.offeredPriceBrl,
    required this.originalPriceBrl,
    this.tradeDescription = '',
    this.message = '',
    this.status = ProposalStatus.pendente,
    required this.createdAtIso,
    this.respondedAtIso = '',
  });

  factory ProposalOffer.fromJson(Map<String, dynamic> json) {
    return ProposalOffer(
      id: (json['id'] ?? '').toString(),
      listingId: (json['listing_id'] ?? '').toString(),
      listingTitle: (json['listing_title'] ?? '').toString(),
      threadId: (json['thread_id'] ?? '').toString(),
      buyerId: (json['buyer_id'] ?? '').toString(),
      buyerName: (json['buyer_name'] ?? 'Comprador').toString(),
      sellerId: (json['seller_id'] ?? '').toString(),
      offeredPriceBrl: _toDouble(json['offered_price_brl'], 0.0),
      originalPriceBrl: _toDouble(json['original_price_brl'], 0.0),
      tradeDescription: (json['trade_description'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      status: ProposalStatus.fromCode(json['status']?.toString()),
      createdAtIso: (json['created_at_iso'] ?? '').toString(),
      respondedAtIso: (json['responded_at_iso'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'listing_id': listingId,
        'listing_title': listingTitle,
        'thread_id': threadId,
        'buyer_id': buyerId,
        'buyer_name': buyerName,
        'seller_id': sellerId,
        'offered_price_brl': offeredPriceBrl,
        'original_price_brl': originalPriceBrl,
        'trade_description': tradeDescription,
        'message': message,
        'status': status.code,
        'created_at_iso': createdAtIso,
        'responded_at_iso': respondedAtIso,
      };
}

class NegotiationMessage {
  final String id;
  final String threadId;
  final String senderId;
  final String senderName;
  final String senderRole;
  final String text;
  final String attachmentUrl;
  final String attachmentType;
  final int audioDurationSec;
  final double? offeredPriceBrl;
  final bool isRead;
  final String createdAtIso;

  const NegotiationMessage({
    required this.id,
    required this.threadId,
    required this.senderId,
    required this.senderName,
    required this.senderRole,
    required this.text,
    this.attachmentUrl = '',
    this.attachmentType = '',
    this.audioDurationSec = 0,
    this.offeredPriceBrl,
    this.isRead = false,
    required this.createdAtIso,
  });

  factory NegotiationMessage.fromJson(Map<String, dynamic> json) {
    return NegotiationMessage(
      id: (json['id'] ?? '').toString(),
      threadId: (json['thread_id'] ?? '').toString(),
      senderId: (json['sender_id'] ?? '').toString(),
      senderName: (json['sender_name'] ?? '').toString(),
      senderRole: (json['sender_role'] ?? 'buyer').toString(),
      text: (json['text'] ?? '').toString(),
      attachmentUrl: (json['attachment_url'] ?? '').toString(),
      attachmentType: (json['attachment_type'] ?? '').toString(),
      audioDurationSec: _toInt(json['audio_duration_sec'], 0),
      offeredPriceBrl: json['offered_price_brl'] == null
          ? null
          : _toDouble(json['offered_price_brl']),
      isRead: _toBool(json['is_read'], false),
      createdAtIso: (json['created_at_iso'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'thread_id': threadId,
        'sender_id': senderId,
        'sender_name': senderName,
        'sender_role': senderRole,
        'text': text,
        'attachment_url': attachmentUrl,
        'attachment_type': attachmentType,
        'audio_duration_sec': audioDurationSec,
        'offered_price_brl': offeredPriceBrl,
        'is_read': isRead,
        'created_at_iso': createdAtIso,
      };
}

class NegotiationThread {
  final String id;
  final String listingId;
  final String listingTitle;
  final String listingThumbUrl;
  final double listingPriceBrl;
  final String buyerId;
  final String buyerName;
  final String sellerId;
  final String sellerName;
  final String lastMessageText;
  final String lastMessageAtIso;
  final int unreadCount;
  final String activeCallId;
  final ProposalOffer? activeProposal;
  final List<NegotiationMessage> messages;

  const NegotiationThread({
    required this.id,
    required this.listingId,
    required this.listingTitle,
    this.listingThumbUrl = '',
    required this.listingPriceBrl,
    required this.buyerId,
    required this.buyerName,
    required this.sellerId,
    required this.sellerName,
    this.lastMessageText = '',
    required this.lastMessageAtIso,
    this.unreadCount = 0,
    this.activeCallId = '',
    this.activeProposal,
    this.messages = const [],
  });

  factory NegotiationThread.fromJson(Map<String, dynamic> json) {
    final rawMsgs = json['messages'];
    final msgs = <NegotiationMessage>[];
    if (rawMsgs is List) {
      for (final item in rawMsgs) {
        if (item is Map) {
          msgs.add(
            NegotiationMessage.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    return NegotiationThread(
      id: (json['id'] ?? '').toString(),
      listingId: (json['listing_id'] ?? '').toString(),
      listingTitle: (json['listing_title'] ?? '').toString(),
      listingThumbUrl: (json['listing_thumb_url'] ?? '').toString(),
      listingPriceBrl: _toDouble(json['listing_price_brl'], 0.0),
      buyerId: (json['buyer_id'] ?? '').toString(),
      buyerName: (json['buyer_name'] ?? 'Comprador').toString(),
      sellerId: (json['seller_id'] ?? '').toString(),
      sellerName: (json['seller_name'] ?? 'Anunciante').toString(),
      lastMessageText: (json['last_message_text'] ?? '').toString(),
      lastMessageAtIso: (json['last_message_at_iso'] ?? '').toString(),
      unreadCount: _toInt(json['unread_count'], 0),
      activeCallId: (json['active_call_id'] ?? '').toString(),
      activeProposal: json['active_proposal'] is Map
          ? ProposalOffer.fromJson(
              Map<String, dynamic>.from(json['active_proposal'] as Map),
            )
          : null,
      messages: msgs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'listing_id': listingId,
        'listing_title': listingTitle,
        'listing_thumb_url': listingThumbUrl,
        'listing_price_brl': listingPriceBrl,
        'buyer_id': buyerId,
        'buyer_name': buyerName,
        'seller_id': sellerId,
        'seller_name': sellerName,
        'last_message_text': lastMessageText,
        'last_message_at_iso': lastMessageAtIso,
        'unread_count': unreadCount,
        'active_call_id': activeCallId,
        'active_proposal': activeProposal?.toJson(),
        'messages': messages.map((m) => m.toJson()).toList(),
      };
}

class VisitInspectionSchedule {
  final String id;
  final String listingId;
  final String listingTitle;
  final String sellerId;
  final String buyerId;
  final VisitScheduleType scheduleType;
  final VisitScheduleStatus status;
  final String scheduledAtIso;
  final String address;
  final double lat;
  final double lng;
  final String notes;
  final String weatherConditionSummary;
  final bool checklistVerified;
  final String inspectionSealHash;

  const VisitInspectionSchedule({
    required this.id,
    required this.listingId,
    required this.listingTitle,
    required this.sellerId,
    required this.buyerId,
    this.scheduleType = VisitScheduleType.visitaPresencial,
    this.status = VisitScheduleStatus.agendada,
    required this.scheduledAtIso,
    required this.address,
    required this.lat,
    required this.lng,
    this.notes = '',
    this.weatherConditionSummary = '',
    this.checklistVerified = false,
    this.inspectionSealHash = '',
  });

  factory VisitInspectionSchedule.fromJson(Map<String, dynamic> json) {
    return VisitInspectionSchedule(
      id: (json['id'] ?? '').toString(),
      listingId: (json['listing_id'] ?? '').toString(),
      listingTitle: (json['listing_title'] ?? '').toString(),
      sellerId: (json['seller_id'] ?? '').toString(),
      buyerId: (json['buyer_id'] ?? '').toString(),
      scheduleType: VisitScheduleType.fromCode(json['schedule_type']?.toString()),
      status: VisitScheduleStatus.fromCode(json['status']?.toString()),
      scheduledAtIso: (json['scheduled_at_iso'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      lat: _toDouble(json['lat'], -23.5505),
      lng: _toDouble(json['lng'], -46.6333),
      notes: (json['notes'] ?? '').toString(),
      weatherConditionSummary:
          (json['weather_condition_summary'] ?? '').toString(),
      checklistVerified: _toBool(json['checklist_verified'], false),
      inspectionSealHash: (json['inspection_seal_hash'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'listing_id': listingId,
        'listing_title': listingTitle,
        'seller_id': sellerId,
        'buyer_id': buyerId,
        'schedule_type': scheduleType.code,
        'status': status.code,
        'scheduled_at_iso': scheduledAtIso,
        'address': address,
        'lat': lat,
        'lng': lng,
        'notes': notes,
        'weather_condition_summary': weatherConditionSummary,
        'checklist_verified': checklistVerified,
        'inspection_seal_hash': inspectionSealHash,
      };
}

class WatchlistFavorite {
  final String id;
  final String userId;
  final String listingId;
  final double? targetPriceAlertBrl;
  final bool notifyPriceDrop;
  final String createdAtIso;

  const WatchlistFavorite({
    required this.id,
    required this.userId,
    required this.listingId,
    this.targetPriceAlertBrl,
    this.notifyPriceDrop = true,
    required this.createdAtIso,
  });

  factory WatchlistFavorite.fromJson(Map<String, dynamic> json) {
    return WatchlistFavorite(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      listingId: (json['listing_id'] ?? '').toString(),
      targetPriceAlertBrl: json['target_price_alert_brl'] == null
          ? null
          : _toDouble(json['target_price_alert_brl']),
      notifyPriceDrop: _toBool(json['notify_price_drop'], true),
      createdAtIso: (json['created_at_iso'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'listing_id': listingId,
        'target_price_alert_brl': targetPriceAlertBrl,
        'notify_price_drop': notifyPriceDrop,
        'created_at_iso': createdAtIso,
      };
}

class SearchAlertRule {
  final String id;
  final String userId;
  final String title;
  final String queryText;
  final ClassifiedCategory? category;
  final String subcategory;
  final String city;
  final String stateCode;
  final double? maxPriceBrl;
  final double? minPriceBrl;
  final double radiusKm;
  final bool onlyWithDelivery;
  final bool pushEnabled;
  final bool emailEnabled;
  final int matchesCount;
  final String lastMatchedAtIso;

  const SearchAlertRule({
    required this.id,
    required this.userId,
    required this.title,
    this.queryText = '',
    this.category,
    this.subcategory = '',
    this.city = '',
    this.stateCode = '',
    this.maxPriceBrl,
    this.minPriceBrl,
    this.radiusKm = 30.0,
    this.onlyWithDelivery = false,
    this.pushEnabled = true,
    this.emailEnabled = false,
    this.matchesCount = 0,
    this.lastMatchedAtIso = '',
  });

  factory SearchAlertRule.fromJson(Map<String, dynamic> json) {
    return SearchAlertRule(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      queryText: (json['query_text'] ?? '').toString(),
      category: json['category'] == null || json['category'].toString().isEmpty
          ? null
          : ClassifiedCategory.fromCode(json['category']?.toString()),
      subcategory: (json['subcategory'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      stateCode: (json['state_code'] ?? '').toString(),
      maxPriceBrl: json['max_price_brl'] == null
          ? null
          : _toDouble(json['max_price_brl']),
      minPriceBrl: json['min_price_brl'] == null
          ? null
          : _toDouble(json['min_price_brl']),
      radiusKm: _toDouble(json['radius_km'], 30.0),
      onlyWithDelivery: _toBool(json['only_with_delivery'], false),
      pushEnabled: _toBool(json['push_enabled'], true),
      emailEnabled: _toBool(json['email_enabled'], false),
      matchesCount: _toInt(json['matches_count'], 0),
      lastMatchedAtIso: (json['last_matched_at_iso'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'query_text': queryText,
        'category': category?.code ?? '',
        'subcategory': subcategory,
        'city': city,
        'state_code': stateCode,
        'max_price_brl': maxPriceBrl,
        'min_price_brl': minPriceBrl,
        'radius_km': radiusKm,
        'only_with_delivery': onlyWithDelivery,
        'push_enabled': pushEnabled,
        'email_enabled': emailEnabled,
        'matches_count': matchesCount,
        'last_matched_at_iso': lastMatchedAtIso,
      };
}

class WeatherSeasonalAdvisory {
  final String city;
  final String stateCode;
  final double temperatureC;
  final int humidityPct;
  final String conditionCode;
  final String conditionLabel;
  final double kpSolarIndex;
  final bool isOutdoorSafe;
  final String advisoryHeadline;
  final String vehicleAlert;
  final String realEstateAlert;
  final String outdoorProductAlert;
  final double logisticsImpactMultiplier;
  final String generatedAtIso;

  const WeatherSeasonalAdvisory({
    required this.city,
    required this.stateCode,
    required this.temperatureC,
    required this.humidityPct,
    required this.conditionCode,
    required this.conditionLabel,
    this.kpSolarIndex = 2.0,
    this.isOutdoorSafe = true,
    required this.advisoryHeadline,
    required this.vehicleAlert,
    required this.realEstateAlert,
    required this.outdoorProductAlert,
    this.logisticsImpactMultiplier = 1.0,
    required this.generatedAtIso,
  });

  factory WeatherSeasonalAdvisory.fromJson(Map<String, dynamic> json) {
    return WeatherSeasonalAdvisory(
      city: (json['city'] ?? 'São Paulo').toString(),
      stateCode: (json['state_code'] ?? 'SP').toString(),
      temperatureC: _toDouble(json['temperature_c'], 24.0),
      humidityPct: _toInt(json['humidity_pct'], 60),
      conditionCode: (json['condition_code'] ?? 'clear').toString(),
      conditionLabel: (json['condition_label'] ?? 'Tempo firme').toString(),
      kpSolarIndex: _toDouble(json['kp_solar_index'], 2.0),
      isOutdoorSafe: _toBool(json['is_outdoor_safe'], true),
      advisoryHeadline: (json['advisory_headline'] ?? '').toString(),
      vehicleAlert: (json['vehicle_alert'] ?? '').toString(),
      realEstateAlert: (json['real_estate_alert'] ?? '').toString(),
      outdoorProductAlert: (json['outdoor_product_alert'] ?? '').toString(),
      logisticsImpactMultiplier:
          _toDouble(json['logistics_impact_multiplier'], 1.0),
      generatedAtIso: (json['generated_at_iso'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'city': city,
        'state_code': stateCode,
        'temperature_c': temperatureC,
        'humidity_pct': humidityPct,
        'condition_code': conditionCode,
        'condition_label': conditionLabel,
        'kp_solar_index': kpSolarIndex,
        'is_outdoor_safe': isOutdoorSafe,
        'advisory_headline': advisoryHeadline,
        'vehicle_alert': vehicleAlert,
        'real_estate_alert': realEstateAlert,
        'outdoor_product_alert': outdoorProductAlert,
        'logistics_impact_multiplier': logisticsImpactMultiplier,
        'generated_at_iso': generatedAtIso,
      };
}

class ModerationReport {
  final String id;
  final String listingId;
  final String reporterId;
  final String reasonCode;
  final String description;
  final String evidenceUrl;
  final String status;
  final String resolvedBy;
  final String createdAtIso;

  const ModerationReport({
    required this.id,
    required this.listingId,
    required this.reporterId,
    required this.reasonCode,
    required this.description,
    this.evidenceUrl = '',
    this.status = 'em_analise',
    this.resolvedBy = '',
    required this.createdAtIso,
  });

  factory ModerationReport.fromJson(Map<String, dynamic> json) {
    return ModerationReport(
      id: (json['id'] ?? '').toString(),
      listingId: (json['listing_id'] ?? '').toString(),
      reporterId: (json['reporter_id'] ?? '').toString(),
      reasonCode: (json['reason_code'] ?? 'suspeita_fraude').toString(),
      description: (json['description'] ?? '').toString(),
      evidenceUrl: (json['evidence_url'] ?? '').toString(),
      status: (json['status'] ?? 'em_analise').toString(),
      resolvedBy: (json['resolved_by'] ?? '').toString(),
      createdAtIso: (json['created_at_iso'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'listing_id': listingId,
        'reporter_id': reporterId,
        'reason_code': reasonCode,
        'description': description,
        'evidence_url': evidenceUrl,
        'status': status,
        'resolved_by': resolvedBy,
        'created_at_iso': createdAtIso,
      };
}

class ListingStockBatch {
  final String id;
  final String sellerId;
  final String listingId;
  final String skuCode;
  final String batchLabel;
  final int quantityAvailable;
  final double unitCostBrl;
  final int weightGrams;
  final String ncmCode;
  final String updatedAtIso;

  const ListingStockBatch({
    required this.id,
    required this.sellerId,
    required this.listingId,
    required this.skuCode,
    required this.batchLabel,
    required this.quantityAvailable,
    this.unitCostBrl = 0.0,
    this.weightGrams = 1000,
    this.ncmCode = '',
    required this.updatedAtIso,
  });

  factory ListingStockBatch.fromJson(Map<String, dynamic> json) {
    return ListingStockBatch(
      id: (json['id'] ?? '').toString(),
      sellerId: (json['seller_id'] ?? '').toString(),
      listingId: (json['listing_id'] ?? '').toString(),
      skuCode: (json['sku_code'] ?? '').toString(),
      batchLabel: (json['batch_label'] ?? '').toString(),
      quantityAvailable: _toInt(json['quantity_available'], 1),
      unitCostBrl: _toDouble(json['unit_cost_brl'], 0.0),
      weightGrams: _toInt(json['weight_grams'], 1000),
      ncmCode: (json['ncm_code'] ?? '').toString(),
      updatedAtIso: (json['updated_at_iso'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'seller_id': sellerId,
        'listing_id': listingId,
        'sku_code': skuCode,
        'batch_label': batchLabel,
        'quantity_available': quantityAvailable,
        'unit_cost_brl': unitCostBrl,
        'weight_grams': weightGrams,
        'ncm_code': ncmCode,
        'updated_at_iso': updatedAtIso,
      };
}

class ClassifiedsBoostOrder {
  final String id;
  final String listingId;
  final String sellerId;
  final BoostTier tier;
  final int durationDays;
  final double amountBrl;
  final String paymentMethod;
  final String paymentStatus;
  final String pixCopyPaste;
  final String checkoutUrl;
  final String couponCode;
  final String createdAtIso;
  final String activatedAtIso;
  final String expiresAtIso;

  const ClassifiedsBoostOrder({
    required this.id,
    required this.listingId,
    required this.sellerId,
    required this.tier,
    required this.durationDays,
    required this.amountBrl,
    this.paymentMethod = 'PIX',
    this.paymentStatus = 'pending',
    this.pixCopyPaste = '',
    this.checkoutUrl = '',
    this.couponCode = '',
    required this.createdAtIso,
    this.activatedAtIso = '',
    this.expiresAtIso = '',
  });

  bool get isPaid =>
      paymentStatus == 'paid' ||
      paymentStatus == 'active' ||
      paymentStatus == 'confirmed';

  ClassifiedsBoostOrder copyWith({
    String? paymentMethod,
    String? paymentStatus,
    String? pixCopyPaste,
    String? checkoutUrl,
    String? couponCode,
    String? activatedAtIso,
    String? expiresAtIso,
  }) {
    return ClassifiedsBoostOrder(
      id: id,
      listingId: listingId,
      sellerId: sellerId,
      tier: tier,
      durationDays: durationDays,
      amountBrl: amountBrl,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      pixCopyPaste: pixCopyPaste ?? this.pixCopyPaste,
      checkoutUrl: checkoutUrl ?? this.checkoutUrl,
      couponCode: couponCode ?? this.couponCode,
      createdAtIso: createdAtIso,
      activatedAtIso: activatedAtIso ?? this.activatedAtIso,
      expiresAtIso: expiresAtIso ?? this.expiresAtIso,
    );
  }

  factory ClassifiedsBoostOrder.fromJson(Map<String, dynamic> json) {
    return ClassifiedsBoostOrder(
      id: (json['id'] ?? '').toString(),
      listingId: (json['listing_id'] ?? '').toString(),
      sellerId: (json['seller_id'] ?? '').toString(),
      tier: BoostTier.fromCode(json['tier']?.toString()),
      durationDays: _toInt(json['duration_days'], 7),
      amountBrl: _toDouble(json['amount_brl'], 0.0),
      paymentMethod: (json['payment_method'] ?? 'PIX').toString(),
      paymentStatus: (json['payment_status'] ?? 'pending').toString(),
      pixCopyPaste: (json['pix_copy_paste'] ?? '').toString(),
      checkoutUrl: (json['checkout_url'] ?? '').toString(),
      couponCode: (json['coupon_code'] ?? '').toString(),
      createdAtIso: (json['created_at_iso'] ?? '').toString(),
      activatedAtIso: (json['activated_at_iso'] ?? '').toString(),
      expiresAtIso: (json['expires_at_iso'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'listing_id': listingId,
        'seller_id': sellerId,
        'tier': tier.code,
        'duration_days': durationDays,
        'amount_brl': amountBrl,
        'payment_method': paymentMethod,
        'payment_status': paymentStatus,
        'pix_copy_paste': pixCopyPaste,
        'checkout_url': checkoutUrl,
        'coupon_code': couponCode,
        'created_at_iso': createdAtIso,
        'activated_at_iso': activatedAtIso,
        'expires_at_iso': expiresAtIso,
      };
}
