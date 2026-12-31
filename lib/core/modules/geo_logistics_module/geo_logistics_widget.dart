import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'geo_logistics_contract.dart';
import 'geo_logistics_service.dart';

/// Painel visual reutilizável (Tema Neon Luxuoso) do Bloco E — Logística, Geofencing & Frete Dinâmico.
class GeoLogisticsControlCard extends StatefulWidget {
  final GeoLogisticsService service;

  const GeoLogisticsControlCard({
    super.key,
    required this.service,
  });

  @override
  State<GeoLogisticsControlCard> createState() =>
      _GeoLogisticsControlCardState();
}

class _GeoLogisticsControlCardState extends State<GeoLogisticsControlCard> {
  String _quotePreview = '';

  void _runSampleQuote() {
    // Registra uma cerca virtual poligonal de teste caso ainda não exista
    if (widget.service.zones.isEmpty) {
      widget.service.registerZone(
        const GeofenceZone(
          zoneId: 'zona_central_matriz',
          name: 'Zona Central Matriz',
          center: GeoPoint2D(lat: -23.5505, lng: -46.6333),
          rateMultiplier: 1.15,
          polygonVertices: [
            GeoPoint2D(lat: -23.545, lng: -46.640),
            GeoPoint2D(lat: -23.545, lng: -46.625),
            GeoPoint2D(lat: -23.556, lng: -46.625),
            GeoPoint2D(lat: -23.556, lng: -46.640),
          ],
        ),
      );
    }

    final quote = widget.service.calculateDynamicFreight(
      const FreightQuoteRequest(
        distanceKm: 8.4,
        weightKg: 3.5,
        destinationPoint: GeoPoint2D(lat: -23.5505, lng: -46.6333),
      ),
    );
    setState(() {
      _quotePreview =
          'Frete: ${quote.totalAmount.toStringAsFixed(2)} (Base ${quote.baseFee} + Dist ${quote.distanceFee} • Mult ${quote.zoneMultiplier}x ${quote.appliedZoneName})';
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? OmniTheme.bgCard : Colors.white;
    final borderCol = isDark
        ? OmniTheme.alpha(OmniTheme.neonCyan, 0.25)
        : const Color(0xFFE2E8F0);
    final accent = isDark ? OmniTheme.neonCyan : OmniTheme.neonTeal;
    final muted = isDark ? OmniTheme.slate400 : OmniTheme.slate500;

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
              Icon(Icons.alt_route_rounded, color: accent, size: 19),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Bloco E • Geofencing & Logística',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
              ),
              OmniPillBadge(
                text: '${widget.service.zones.length} ZONAS',
                color: accent,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'GPS Background: ${widget.service.isBackgroundTrackingActive ? "ATIVO" : "PARADO"} • '
            'Polígonos Ray-Casting • OSRM Multi-Paradas • Frete Dinâmico',
            style: TextStyle(fontSize: 11.5, color: muted),
          ),
          if (_quotePreview.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _quotePreview,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: OmniTheme.neonEmerald,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: widget.service.isEnabled ? _runSampleQuote : null,
                icon: const Icon(Icons.calculate_rounded, size: 15),
                label: const Text('Simular Frete + Polígono'),
              ),
              OutlinedButton.icon(
                onPressed: !widget.service.isEnabled
                    ? null
                    : () async {
                        if (widget.service.isBackgroundTrackingActive) {
                          await widget.service.stopBackgroundTracking();
                        } else {
                          await widget.service.startBackgroundTracking();
                        }
                        if (mounted) setState(() {});
                      },
                icon: Icon(
                  widget.service.isBackgroundTrackingActive
                      ? Icons.gps_off_rounded
                      : Icons.gps_fixed_rounded,
                  size: 15,
                ),
                label: Text(
                  widget.service.isBackgroundTrackingActive
                      ? 'Parar GPS BG'
                      : 'Ativar GPS BG',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
