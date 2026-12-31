import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'backends_service.dart';
import 'ponte_sincronizacao_service.dart';
import 'segment_context_service.dart';
import 'seguranca_acesso_service.dart';

enum SubscriptionPlanTier {
  freeTrial,
  monthly,
  lifetime,
  ownerUnlimited,
}

extension SubscriptionPlanTierX on SubscriptionPlanTier {
  String get wireValue {
    switch (this) {
      case SubscriptionPlanTier.freeTrial:
        return 'free_trial';
      case SubscriptionPlanTier.monthly:
        return 'monthly';
      case SubscriptionPlanTier.lifetime:
        return 'lifetime';
      case SubscriptionPlanTier.ownerUnlimited:
        return 'owner_unlimited';
    }
  }

  static SubscriptionPlanTier fromWire(String? raw) {
    final clean = (raw ?? '').trim().toLowerCase();
    for (final v in SubscriptionPlanTier.values) {
      if (v.wireValue == clean) return v;
    }
    return SubscriptionPlanTier.freeTrial;
  }
}

class UserEntitlementState {
  final String userId;
  final SubscriptionPlanTier planTier;
  final DateTime? expiresAt;
  final Set<String> unlockedCapabilities;
  final Map<String, int> usageCounters;
  final Map<String, int> quotaOverrides;

  const UserEntitlementState({
    this.userId = '',
    this.planTier = SubscriptionPlanTier.freeTrial,
    this.expiresAt,
    this.unlockedCapabilities = const <String>{},
    this.usageCounters = const <String, int>{},
    this.quotaOverrides = const <String, int>{},
  });

  bool get isPaidActive {
    if (planTier == SubscriptionPlanTier.ownerUnlimited ||
        planTier == SubscriptionPlanTier.lifetime) {
      return true;
    }
    if (planTier == SubscriptionPlanTier.monthly) {
      if (expiresAt == null) return true;
      return expiresAt!.isAfter(DateTime.now());
    }
    return false;
  }

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'plan_tier': planTier.wireValue,
        'expires_at_ms': expiresAt?.millisecondsSinceEpoch ?? 0,
        'unlocked_capabilities': unlockedCapabilities.toList(),
        'usage_counters': usageCounters,
        'quota_overrides': quotaOverrides,
      };

  factory UserEntitlementState.fromJson(Map<String, dynamic> json) {
    final expMs = (json['expires_at_ms'] as num?)?.toInt() ?? 0;
    final rawCaps = json['unlocked_capabilities'];
    final rawCounters = json['usage_counters'];
    final rawQuotas = json['quota_overrides'];
    return UserEntitlementState(
      userId: (json['user_id'] ?? '').toString(),
      planTier: SubscriptionPlanTierX.fromWire(json['plan_tier']?.toString()),
      expiresAt: expMs > 0 ? DateTime.fromMillisecondsSinceEpoch(expMs) : null,
      unlockedCapabilities: rawCaps is List
          ? rawCaps.map((e) => e.toString()).toSet()
          : const <String>{},
      usageCounters: rawCounters is Map
          ? rawCounters.map(
              (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
            )
          : const <String, int>{},
      quotaOverrides: rawQuotas is Map
          ? rawQuotas.map(
              (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
            )
          : const <String, int>{},
    );
  }
}

class EntitlementDecision {
  final bool allowed;
  final String reason;
  final int remainingQuota;
  final bool requiresUpgrade;

  const EntitlementDecision({
    required this.allowed,
    required this.reason,
    this.remainingQuota = -1,
    this.requiresUpgrade = false,
  });
}

/// Serviço 12 — Controle inteligente de Planos, Franquias/Cotas e Gatilhos de Upgrade.
/// Suporta `marketplace_liberal` (operação livre + proteção apenas anti-abuso em APIs ao vivo)
/// e `saas_nicho_planos` (limites por plano/add-ons + bypass total gratuito para Dono WP Admin).
class EntitlementsAndBillingService extends ChangeNotifier {
  static const String _storageKey = 'omni_entitlements_state_v1';

  static const Map<String, int> defaultTrialQuotas = {
    'live_help_sessions_daily': 3,
    'live_help_minutes_daily': 5,
    'ai_requests_daily': 25,
    'pdf_exports_monthly': 15,
    'marketing_posts_monthly': 10,
    'credit_lookups_monthly': 2,
    'paid_tts_chars_monthly': 5000,
    'custom_hardware_profiles': 3,
  };

  static const Map<String, int> defaultPaidQuotas = {
    'live_help_sessions_daily': 40,
    'live_help_minutes_daily': 90,
    'ai_requests_daily': 1000,
    'pdf_exports_monthly': 5000,
    'marketing_posts_monthly': 1500,
    'credit_lookups_monthly': 250,
    'paid_tts_chars_monthly': 250000,
    'custom_hardware_profiles': 100,
  };

  // Anti-abuso brando para Marketplace Liberal em recursos caros não desbloqueados
  static const Map<String, int> marketplaceLiberalAntiAbuseCaps = {
    'live_help_sessions_daily': 10,
    'live_help_minutes_daily': 15,
  };

  final SegmentContextService _segmentContext;
  final SegurancaAcessoService _security;
  final BackendsService _backends;

  UserEntitlementState _state = const UserEntitlementState();
  bool _initialized = false;

  EntitlementsAndBillingService({
    required SegmentContextService segmentContext,
    required SegurancaAcessoService security,
    required BackendsService backends,
  })  : _segmentContext = segmentContext,
        _security = security,
        _backends = backends;

  UserEntitlementState get state => _state;
  bool get initialized => _initialized;

  Future<void> initialize({required String userId}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('${_storageKey}_$userId');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _state = UserEntitlementState.fromJson(decoded);
        }
      } else {
        _state = UserEntitlementState(userId: userId);
      }
    } catch (_) {
      _state = UserEntitlementState(userId: userId);
    }

    await refreshFromRtdb(userId);
    _initialized = true;
    notifyListeners();
  }

  Future<void> refreshFromRtdb(String userId) async {
    if (userId.trim().isEmpty) return;
    try {
      final raw = await _backends.readRtdb(
        PonteSincronizacaoService.pathUserEntitlement(userId),
      );
      if (raw is Map) {
        _state = UserEntitlementState.fromJson({
          'user_id': userId,
          ...Map<String, dynamic>.from(raw),
        });
        await _saveLocal();
        notifyListeners();
      }
    } catch (_) {}
  }

  /// Avalia se o usuário atual pode usar um recurso ou capacidade premium/quota.
  EntitlementDecision checkCapability({
    required String capabilityKey,
    String? quotaMetricKey,
    int requestedUnits = 1,
  }) {
    // Regra 1: Dono autenticado do app (wp-admin) opera em modo ilimitado para testes e gestão.
    if (_security.isOwnerVerified) {
      return const EntitlementDecision(
        allowed: true,
        reason: 'Modo Dono (wp-admin): uso liberado e ilimitado.',
      );
    }

    final hasUnlockedCap = _state.unlockedCapabilities.contains(capabilityKey);

    // Regra 2: Marketplace / App Liberal não trava fluxos normais nem cadastros/recursos padrão.
    if (_segmentContext.isMarketplaceLiberal) {
      if (quotaMetricKey != null &&
          marketplaceLiberalAntiAbuseCaps.containsKey(quotaMetricKey) &&
          !hasUnlockedCap &&
          !_state.isPaidActive) {
        final limit = marketplaceLiberalAntiAbuseCaps[quotaMetricKey]!;
        final used = _state.usageCounters[quotaMetricKey] ?? 0;
        if (used + requestedUnits > limit) {
          return EntitlementDecision(
            allowed: false,
            remainingQuota: (limit - used).clamp(0, limit),
            requiresUpgrade: true,
            reason:
                'Limite diário de proteção atingido para $capabilityKey. Faça upgrade para liberar capacidade ampliada.',
          );
        }
        return EntitlementDecision(
          allowed: true,
          remainingQuota: limit - used - requestedUnits,
          reason: 'Liberado dentro da cota diária de Marketplace Liberal.',
        );
      }
      return const EntitlementDecision(
        allowed: true,
        reason: 'Liberado pelo perfil Marketplace Liberal.',
      );
    }

    // Regra 3: SaaS / Nicho por Planos
    if (_state.isPaidActive || hasUnlockedCap) {
      if (quotaMetricKey == null) {
        return const EntitlementDecision(
          allowed: true,
          reason: 'Recurso incluído no seu plano/upgrade ativo.',
        );
      }
      final limit = _state.quotaOverrides[quotaMetricKey] ??
          defaultPaidQuotas[quotaMetricKey] ??
          1000;
      final used = _state.usageCounters[quotaMetricKey] ?? 0;
      if (used + requestedUnits > limit) {
        return EntitlementDecision(
          allowed: false,
          remainingQuota: (limit - used).clamp(0, limit),
          requiresUpgrade: true,
          reason: 'Franquia mensal/diária esgotada ($used/$limit).',
        );
      }
      return EntitlementDecision(
        allowed: true,
        remainingQuota: limit - used - requestedUnits,
        reason: 'Permitido pelo plano ativo.',
      );
    }

    // Plano Gratuito / Trial SaaS
    if (quotaMetricKey != null && defaultTrialQuotas.containsKey(quotaMetricKey)) {
      final limit = defaultTrialQuotas[quotaMetricKey]!;
      final used = _state.usageCounters[quotaMetricKey] ?? 0;
      if (used + requestedUnits > limit) {
        return EntitlementDecision(
          allowed: false,
          remainingQuota: (limit - used).clamp(0, limit),
          requiresUpgrade: true,
          reason:
              'Limite do plano gratuito atingido ($used/$limit). Desbloqueie via Upgrade.',
        );
      }
      return EntitlementDecision(
        allowed: true,
        remainingQuota: limit - used - requestedUnits,
        reason: 'Disponível na franquia inicial gratuita.',
      );
    }

    return const EntitlementDecision(
      allowed: false,
      remainingQuota: 0,
      requiresUpgrade: true,
      reason: 'Recurso exclusivo para contas com Upgrade ativo.',
    );
  }

  Future<void> consumeQuota(String quotaMetricKey, {int units = 1}) async {
    if (_security.isOwnerVerified) return;
    final nextCounters = Map<String, int>.from(_state.usageCounters);
    nextCounters[quotaMetricKey] = (nextCounters[quotaMetricKey] ?? 0) + units;
    _state = UserEntitlementState(
      userId: _state.userId,
      planTier: _state.planTier,
      expiresAt: _state.expiresAt,
      unlockedCapabilities: _state.unlockedCapabilities,
      usageCounters: nextCounters,
      quotaOverrides: _state.quotaOverrides,
    );
    await _saveLocal();
    if (_state.userId.isNotEmpty) {
      await _backends.syncRtdb(
        PonteSincronizacaoService.pathUserEntitlement(_state.userId),
        _state.toJson(),
      );
    }
    notifyListeners();
  }

  Future<void> applyServerUnlockedUpgrade({
    required SubscriptionPlanTier tier,
    required Set<String> capabilities,
    DateTime? expiresAt,
  }) async {
    final mergedCaps = <String>{..._state.unlockedCapabilities, ...capabilities};
    _state = UserEntitlementState(
      userId: _state.userId,
      planTier: tier,
      expiresAt: expiresAt ?? _state.expiresAt,
      unlockedCapabilities: mergedCaps,
      usageCounters: _state.usageCounters,
      quotaOverrides: _state.quotaOverrides,
    );
    await _saveLocal();
    if (_state.userId.isNotEmpty) {
      await _backends.syncRtdb(
        PonteSincronizacaoService.pathUserEntitlement(_state.userId),
        _state.toJson(),
      );
    }
    notifyListeners();
  }

  Future<void> _saveLocal() async {
    if (_state.userId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '${_storageKey}_${_state.userId}',
        jsonEncode(_state.toJson()),
      );
    } catch (_) {}
  }
}
