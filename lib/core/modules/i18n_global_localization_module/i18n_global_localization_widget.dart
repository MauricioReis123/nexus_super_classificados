import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'i18n_global_localization_contract.dart';
import 'i18n_global_localization_service.dart';

/// Painel visual Neon Luxuoso para Internacionalização Global & CountryPolicyProfile (Bloco G).
class I18nGlobalLocalizationControlCard extends StatelessWidget {
  final I18nGlobalLocalizationService service;

  const I18nGlobalLocalizationControlCard({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: service,
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final cardBg = isDark ? OmniTheme.bgCard : Colors.white;
        final borderCol = isDark
            ? OmniTheme.alpha(OmniTheme.neonCyan, 0.25)
            : const Color(0xFFE2E8F0);
        final accent = isDark ? OmniTheme.neonCyan : OmniTheme.neonTeal;
        final muted = isDark ? OmniTheme.slate400 : OmniTheme.slate500;

        if (!service.isEnabled) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Row(
              children: [
                Icon(Icons.public_off_rounded, color: muted, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Internacionalização Global & Moedas (Bloco G) desplugado.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }

        final p = service.activeCountryPolicy;
        final converted100Usd =
            service.convertCurrency(100.0, from: 'USD', to: service.activeCurrency);
        final dist10 = service.convertDistance(10.0);

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.translate_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bloco G • i18n Global, Câmbio & Compliance',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  OmniPillBadge(
                    text: '${p.countryCode} • ${p.privacyRegulation}',
                    color: accent,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${service.translateKey('welcome')} • US\$100 ≈ ${service.formatCurrency(converted100Usd)} • 10km = ${dist10.toStringAsFixed(1)} ${service.activeUnitSystem == MeasurementUnitSystem.imperial ? 'mi' : 'km'}',
                style: TextStyle(fontSize: 11.5, color: muted),
              ),
              const SizedBox(height: 4),
              Text(
                'DDI ${p.dialingCodeDdi} • Docs: ${p.personalTaxIdLabel}/${p.businessTaxIdLabel} • Fluxo ${service.textDirection.name.toUpperCase()}',
                style: OmniTheme.monoStyle(fontSize: 10.5, color: OmniTheme.neonEmerald),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final country in service.supportedCountries)
                    ChoiceChip(
                      label: Text('${country.countryCode} (${country.currencyCode})',
                          style: const TextStyle(fontSize: 11)),
                      selected: p.countryCode == country.countryCode,
                      onSelected: (_) => service.setCountryProfile(country.countryCode),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => service.setUnitSystem(
                      service.activeUnitSystem == MeasurementUnitSystem.metric
                          ? MeasurementUnitSystem.imperial
                          : MeasurementUnitSystem.metric,
                    ),
                    child: Text(
                      service.activeUnitSystem == MeasurementUnitSystem.metric
                          ? 'Mudar p/ Imperial'
                          : 'Mudar p/ Métrico',
                    ),
                  ),
                  OutlinedButton(
                    onPressed: service.refreshFxRates,
                    child: const Text('Atualizar Câmbio'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
