import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'aerospace_space_contract.dart';
import 'aerospace_space_service.dart';

/// CustomPainter polar (Sky Dome) renderizando horizonte, pontos cardeais,
/// direção da bússola, satélites (ISS/HST/CSS) e astros acima do horizonte.
class CelestialSkyRadarPainter extends CustomPainter {
  final List<OrbitalPosition> satellites;
  final List<CelestialBodyPosition> celestialBodies;
  final double compassHeadingDeg;
  final Color accentColor;
  final Color mutedColor;

  const CelestialSkyRadarPainter({
    required this.satellites,
    required this.celestialBodies,
    required this.compassHeadingDeg,
    required this.accentColor,
    required this.mutedColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.43;

    final ringPaint = Paint()
      ..color = mutedColor.withAlpha(75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Anéis de elevação: Horizonte (0°), 30°, 60° e Zênite
    canvas.drawCircle(center, radius, ringPaint);
    canvas.drawCircle(center, radius * 0.66, ringPaint);
    canvas.drawCircle(center, radius * 0.33, ringPaint);
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      ringPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      ringPaint,
    );

    // Seta de bússola / norte do aparelho
    final headingRad = (compassHeadingDeg - 90) * math.pi / 180.0;
    canvas.drawLine(
      center,
      Offset(
        center.dx + radius * 0.88 * math.cos(headingRad),
        center.dy + radius * 0.88 * math.sin(headingRad),
      ),
      Paint()
        ..color = accentColor.withAlpha(110)
        ..strokeWidth = 1.6,
    );

    // Astros visíveis acima do horizonte
    for (final body in celestialBodies) {
      if (!body.isAboveHorizon) continue;
      final r = radius * ((90.0 - body.elevationDeg.clamp(0.0, 90.0)) / 90.0);
      final rad = (body.azimuthDeg - 90.0) * math.pi / 180.0;
      final pt = Offset(center.dx + r * math.cos(rad), center.dy + r * math.sin(rad));

      final color = switch (body.kind) {
        CelestialObjectKind.sun => OmniTheme.neonAmber,
        CelestialObjectKind.moon => Colors.white,
        CelestialObjectKind.planet => OmniTheme.sky400,
        _ => accentColor,
      };
      final dotR = body.kind == CelestialObjectKind.sun || body.kind == CelestialObjectKind.moon
          ? 4.2
          : 2.6;
      canvas.drawCircle(pt, dotR, Paint()..color = color);
    }

    // Satélites rastreados (acima ou próximos do horizonte destacados)
    for (final sat in satellites) {
      final clampedEl = sat.elevationDeg.clamp(0.0, 90.0);
      final r = radius * ((90.0 - clampedEl) / 90.0);
      final rad = (sat.azimuthDeg - 90.0) * math.pi / 180.0;
      final pt = Offset(center.dx + r * math.cos(rad), center.dy + r * math.sin(rad));
      canvas.drawCircle(
        pt,
        sat.isVisible ? 4.5 : 3.0,
        Paint()..color = sat.isVisible ? OmniTheme.neonEmerald : OmniTheme.neonRose,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CelestialSkyRadarPainter oldDelegate) => true;
}

/// Painel visual Neon Luxuoso para Espaço Sideral, Satélites & Astronomia (Bloco H).
class AerospaceSpaceControlCard extends StatefulWidget {
  final AerospaceSpaceService service;

  const AerospaceSpaceControlCard({super.key, required this.service});

  @override
  State<AerospaceSpaceControlCard> createState() =>
      _AerospaceSpaceControlCardState();
}

class _AerospaceSpaceControlCardState extends State<AerospaceSpaceControlCard> {
  bool _loading = false;
  String _statusNote = '';

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.service,
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final cardBg = isDark ? OmniTheme.bgCard : Colors.white;
        final borderCol = isDark
            ? OmniTheme.alpha(OmniTheme.neonCyan, 0.25)
            : const Color(0xFFE2E8F0);
        final accent = isDark ? OmniTheme.neonCyan : OmniTheme.neonTeal;
        final muted = isDark ? OmniTheme.slate400 : OmniTheme.slate500;

        if (!widget.service.isEnabled) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderCol),
            ),
            child: Row(
              children: [
                Icon(Icons.satellite_alt_rounded, color: muted, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Espaço Sideral, Satélites & Astronomia (Bloco H) desplugado.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }

        final iss = widget.service.trackedSatellites.isNotEmpty
            ? widget.service.trackedSatellites.first
            : null;
        final moon = widget.service.currentMoonPhase;
        final solar = widget.service.currentSolarWeather;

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
                  Icon(Icons.public_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bloco H • Espaço, Satélites & Mapa Celeste',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  OmniPillBadge(
                    text: 'Kp ${solar.kpIndex.toStringAsFixed(1)} • ${solar.geomagneticScale.split(' ').first}',
                    color: solar.kpIndex >= 5 ? OmniTheme.neonRose : OmniTheme.neonEmerald,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      color: isDark ? OmniTheme.slate950 : const Color(0xFFF1F5F9),
                      shape: BoxShape.circle,
                      border: Border.all(color: borderCol),
                    ),
                    child: CustomPaint(
                      painter: CelestialSkyRadarPainter(
                        satellites: widget.service.trackedSatellites,
                        celestialBodies: widget.service.celestialSkyObjects,
                        compassHeadingDeg: widget.service.deviceCompassHeadingDeg,
                        accentColor: accent,
                        mutedColor: muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (iss != null)
                          Text(
                            '${iss.name}: ${iss.latitude.toStringAsFixed(2)}°, ${iss.longitude.toStringAsFixed(2)}° • Alt ${iss.altitudeKm.toStringAsFixed(0)} km',
                            style: OmniTheme.monoStyle(fontSize: 10.5, color: accent),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          'Lua: ${moon.phaseName} (${moon.illuminationPercent.toStringAsFixed(0)}%)',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                        Text(
                          'Astros visíveis agora: ${widget.service.celestialSkyObjects.where((c) => c.isAboveHorizon).length}/${widget.service.celestialSkyObjects.length}',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                        Text(
                          'Vento solar: ${solar.solarWindKmS.toStringAsFixed(0)} km/s',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _loading
                        ? null
                        : () async {
                            setState(() => _loading = true);
                            final live = await widget.service.fetchLiveIssPosition();
                            await widget.service.fetchNoaaSolarWeather();
                            if (!mounted) return;
                            setState(() {
                              _loading = false;
                              _statusNote = live != null
                                  ? 'ISS ao vivo + Kp ${widget.service.currentSolarWeather.kpIndex} atualizados.'
                                  : 'Propagador TLE local recalculado.';
                            });
                          },
                    icon: const Icon(Icons.radar_rounded, size: 15),
                    label: const Text('ISS + Clima Solar'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _loading
                        ? null
                        : () async {
                            setState(() => _loading = true);
                            final apod = await widget.service.fetchNasaApod();
                            if (!mounted) return;
                            setState(() {
                              _loading = false;
                              _statusNote = apod != null
                                  ? 'NASA APOD: ${apod.title}'
                                  : 'NASA APOD indisponível offline.';
                            });
                          },
                    icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                    label: const Text('NASA APOD'),
                  ),
                  OutlinedButton(
                    onPressed: () {
                      final passes = widget.service.loadedTles.isNotEmpty
                          ? widget.service.predictVisiblePasses(widget.service.loadedTles.first)
                          : const [];
                      setState(() {
                        _statusNote = passes.isNotEmpty
                            ? 'Próxima passagem ${passes.first.satelliteName}: máx ${passes.first.maxElevationDeg.toStringAsFixed(0)}° em ${passes.first.aosUtc.toIso8601String().substring(11, 16)} UTC'
                            : 'Nenhuma passagem >10° nas próximas 24h.';
                      });
                    },
                    child: const Text('Prever Passagem'),
                  ),
                ],
              ),
              if (_statusNote.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  _statusNote,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: OmniTheme.monoStyle(fontSize: 10.5, color: OmniTheme.neonEmerald),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
