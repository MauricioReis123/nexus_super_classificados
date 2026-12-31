import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/modules/ai_orchestrator_module/ai_orchestrator_contract.dart';
import '../core/modules/ai_orchestrator_module/ai_orchestrator_service.dart';
import 'backends_service.dart';
import 'entitlements_and_billing_service.dart';
import 'segment_context_service.dart';
import 'seguranca_acesso_service.dart';
import 'vision_service.dart';

class CreditBureauProviderSpec {
  final String id;
  final String label;
  final String description;
  final bool requiresPaidUpgrade;

  const CreditBureauProviderSpec({
    required this.id,
    required this.label,
    required this.description,
    this.requiresPaidUpgrade = true,
  });
}

class CreditRiskAssessment {
  final String documentNumber;
  final String providerId;
  final int score; // 0..1000
  final String riskBand; // 'baixo' | 'moderado' | 'alto' | 'critico'
  final String recommendation;
  final bool hasRestrictions;
  final double suggestedCreditLimit;
  final String source; // 'server_bureau' | 'ai_predictive_heuristic'
  final Map<String, dynamic> rawDetails;

  const CreditRiskAssessment({
    required this.documentNumber,
    required this.providerId,
    required this.score,
    required this.riskBand,
    required this.recommendation,
    required this.hasRestrictions,
    required this.suggestedCreditLimit,
    required this.source,
    this.rawDetails = const {},
  });
}

/// Serviço 04 — Motor de Inteligência Artificial Multi-Segmento + Predição de Crédito & Bureaus.
/// As chaves de API dos provedores e bureaus ficam exclusivamente no servidor PHP seguro.
class AiEngineService extends ChangeNotifier {
  static const String _creditTogglePrefsKey = 'omni_user_credit_module_enabled_v1';
  static const String _preferredBureauPrefsKey = 'omni_user_preferred_bureau_v1';

  static const List<CreditBureauProviderSpec> supportedCreditBureaus = [
    CreditBureauProviderSpec(
      id: 'serasa_experian',
      label: 'Serasa Experian',
      description: 'Score PF/PJ, negativações, protestos e renda presumida.',
    ),
    CreditBureauProviderSpec(
      id: 'boa_vista_scpc',
      label: 'Boa Vista SCPC',
      description: 'Consulta SCPC Net CPF/CNPJ e histórico de inadimplência.',
    ),
    CreditBureauProviderSpec(
      id: 'spc_brasil',
      label: 'SPC Brasil',
      description: 'Restrições comerciais nacionais, cheques e alerta de documentos.',
    ),
    CreditBureauProviderSpec(
      id: 'quod',
      label: 'Quod',
      description: 'Cadastro positivo, pontuação comportamental e risco de crédito.',
    ),
    CreditBureauProviderSpec(
      id: 'transunion',
      label: 'TransUnion',
      description: 'Visão de crédito internacional e antifraude cadastral.',
    ),
    CreditBureauProviderSpec(
      id: 'assertiva',
      label: 'Assertiva Localize / Crédito',
      description: 'Validação cadastral CPF/CNPJ, vínculo societário e risco.',
    ),
  ];

  final AiOrchestratorService _orchestrator;
  final OmniVisionService _visionService;
  final SegmentContextService _segmentContext;
  final EntitlementsAndBillingService _entitlements;
  final SegurancaAcessoService _security;
  final BackendsService _backends;

  bool _creditAnalysisUserEnabled = false;
  String _preferredCreditBureau = 'serasa_experian';
  bool _busy = false;
  CreditRiskAssessment? _lastCreditAssessment;

  AiEngineService({
    required AiOrchestratorService orchestrator,
    required OmniVisionService visionService,
    required SegmentContextService segmentContext,
    required EntitlementsAndBillingService entitlements,
    required SegurancaAcessoService security,
    required BackendsService backends,
  })  : _orchestrator = orchestrator,
        _visionService = visionService,
        _segmentContext = segmentContext,
        _entitlements = entitlements,
        _security = security,
        _backends = backends;

  bool get creditAnalysisUserEnabled => _creditAnalysisUserEnabled;
  String get preferredCreditBureau => _preferredCreditBureau;
  bool get busy => _busy;
  CreditRiskAssessment? get lastCreditAssessment => _lastCreditAssessment;
  AiOrchestratorService get orchestrator => _orchestrator;
  OmniVisionService get visionService => _visionService;

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _creditAnalysisUserEnabled = prefs.getBool(_creditTogglePrefsKey) ?? false;
      _preferredCreditBureau =
          prefs.getString(_preferredBureauPrefsKey) ?? 'serasa_experian';
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setCreditAnalysisUserToggle(bool enabled) async {
    _creditAnalysisUserEnabled = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_creditTogglePrefsKey, enabled);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setPreferredCreditBureau(String bureauId) async {
    _preferredCreditBureau = bureauId;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_preferredBureauPrefsKey, bureauId);
    } catch (_) {}
    notifyListeners();
  }

  /// Executa inferência multi-segmento adaptada automaticamente ao contexto ativo.
  Future<AiOrchestratorResponse?> executeSegmentPrompt({
    required String prompt,
    String systemInstruction = '',
    AiTaskMode mode = AiTaskMode.textGeneration,
  }) async {
    final decision = _entitlements.checkCapability(
      capabilityKey: 'cap_ai_general',
      quotaMetricKey: 'ai_requests_daily',
    );
    if (!decision.allowed) return null;

    final seg = _segmentContext.profile;
    final contextualSystem = systemInstruction.trim().isNotEmpty
        ? systemInstruction
        : 'Você atua no aplicativo ${seg.displayName} (segmento ${seg.segmentId}, país ${seg.countryCode}). Responda de forma objetiva, precisa e em conformidade local.';

    _busy = true;
    notifyListeners();
    try {
      final res = await _orchestrator.execute(
        AiPromptRequest(
          mode: mode,
          prompt: prompt,
          systemInstruction: contextualSystem,
        ),
      );
      await _entitlements.consumeQuota('ai_requests_daily');
      return res;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Realiza predição/análise de crédito opcional (CPF/CNPJ) quando ativada pelo usuário no Perfil/Configurações.
  /// Credenciais dos bureaus ficam exclusivamente no servidor PHP (`api_catalog_pricing_service.php`).
  Future<CreditRiskAssessment?> evaluateCreditAndRisk({
    required String documentNumber,
    double requestedAmount = 0.0,
    int installmentCount = 1,
    double declaredMonthlyIncome = 0.0,
    String? bureauOverride,
  }) async {
    if (!_creditAnalysisUserEnabled && !_security.isOwnerVerified) {
      return null;
    }

    final decision = _entitlements.checkCapability(
      capabilityKey: 'cap_credit_bureaus',
      quotaMetricKey: 'credit_lookups_monthly',
    );
    if (!decision.allowed) return null;

    final authorized = await _security.authorizeCriticalOperation(
      operationKey: 'credit_bureau_lookup',
      reason: 'Autorizar análise de crédito e consulta cadastral CPF/CNPJ',
      metadata: {'bureau': bureauOverride ?? _preferredCreditBureau},
    );
    if (!authorized) return null;

    final cleanDoc = documentNumber.replaceAll(RegExp(r'\D'), '');
    final bureauId = (bureauOverride ?? _preferredCreditBureau).trim();

    _busy = true;
    notifyListeners();
    try {
      final resp = await _backends.queryCreditBureau(
        documentNumber: cleanDoc,
        providerId: bureauId,
        userId: _security.currentUserId,
      );

      if (resp['success'] == true && resp['data'] is Map) {
        final data = Map<String, dynamic>.from(resp['data'] as Map);
        final assessment = CreditRiskAssessment(
          documentNumber: cleanDoc,
          providerId: (data['provider_id'] ?? bureauId).toString(),
          score: (data['score'] as num?)?.toInt() ?? 620,
          riskBand: (data['risk_band'] ?? 'moderado').toString(),
          recommendation: (data['recommendation'] ?? '').toString(),
          hasRestrictions: data['has_restrictions'] == true,
          suggestedCreditLimit:
              (data['suggested_credit_limit'] as num?)?.toDouble() ?? 0.0,
          source: (data['source'] ?? 'server_bureau').toString(),
          rawDetails: data,
        );
        _lastCreditAssessment = assessment;
        await _entitlements.consumeQuota('credit_lookups_monthly');
        return assessment;
      }

      // Predição algorítmica interna de risco quando backend/bureau externo estiver offline ou sem chave ainda
      final isCnpj = cleanDoc.length == 14;
      final incomeRatio = declaredMonthlyIncome > 0 && installmentCount > 0
          ? (requestedAmount / installmentCount) / declaredMonthlyIncome
          : 0.35;
      final baseScore = isCnpj ? 680 : 640;
      final ratioPenalty = (incomeRatio * 220).round().clamp(0, 250);
      final computedScore = (baseScore - ratioPenalty + 120).clamp(250, 960);
      final band = computedScore >= 750
          ? 'baixo'
          : (computedScore >= 580 ? 'moderado' : 'alto');

      final fallback = CreditRiskAssessment(
        documentNumber: cleanDoc,
        providerId: bureauId,
        score: computedScore,
        riskBand: band,
        recommendation: band == 'baixo'
            ? 'Aprovação recomendada com base no comprometimento de renda (${(incomeRatio * 100).toStringAsFixed(1)}%).'
            : (band == 'moderado'
                ? 'Aprovação com entrada recomendada ou validação documental adicional.'
                : 'Risco elevado detectado; recomenda-se pagamento à vista ou garantidor.'),
        hasRestrictions: false,
        suggestedCreditLimit: declaredMonthlyIncome > 0
            ? double.parse((declaredMonthlyIncome * 2.5).toStringAsFixed(2))
            : 1500.0,
        source: 'ai_predictive_heuristic',
        rawDetails: {
          'income_commitment_ratio': incomeRatio,
          'document_kind': isCnpj ? 'CNPJ' : 'CPF',
        },
      );
      _lastCreditAssessment = fallback;
      await _entitlements.consumeQuota('credit_lookups_monthly');
      return fallback;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
