import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'multimedia_music_studio_contract.dart';
import 'multimedia_music_studio_service.dart';

/// CustomPainter dedicado para renderizar pauta musical (5 linhas), notas, pausas,
/// hastes, barras de compasso e cursor de reprodução em Neon Luxuoso.
class ScoreStaffPainter extends CustomPainter {
  final MusicScoreProject score;
  final int activeNoteIndex;
  final Color accentColor;
  final Color lineColor;

  const ScoreStaffPainter({
    required this.score,
    required this.activeNoteIndex,
    required this.accentColor,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final staffPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0;

    final top = size.height * 0.28;
    const spacing = 8.5;
    final bottomLineY = top + spacing * 4;

    // 5 linhas da pauta
    for (int i = 0; i < 5; i++) {
      final y = top + i * spacing;
      canvas.drawLine(Offset(10, y), Offset(size.width - 10, y), staffPaint);
    }

    // Indicador de Clave + Fórm. Compasso
    final tp = TextPainter(
      text: TextSpan(
        text: '${score.clef == ClefType.bass ? '𝄢' : '𝄞'} ${score.beatsPerMeasure}/${score.beatUnit}',
        style: TextStyle(
          color: accentColor,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(12, top + 6));

    if (score.notes.isEmpty) return;

    double x = 58.0;
    final stepX = ((size.width - 74) / score.notes.length.clamp(1, 24)).clamp(16.0, 34.0);
    double beatCounter = 0.0;

    for (int i = 0; i < score.notes.length; i++) {
      if (x > size.width - 16) break;
      final note = score.notes[i];
      final isActive = i == activeNoteIndex;
      final col = isActive ? OmniTheme.neonAmber : accentColor;
      final notePaint = Paint()
        ..color = col
        ..style = note.duration == NoteDuration.whole || note.duration == NoteDuration.half
            ? PaintingStyle.stroke
            : PaintingStyle.fill
        ..strokeWidth = 1.8;

      if (note.isRest || note.midiNote <= 0) {
        canvas.drawRect(
          Rect.fromCenter(center: Offset(x, top + spacing * 2), width: 8, height: 4),
          Paint()..color = col,
        );
      } else {
        // Mapeamento diatônico relativo ao E4 (MIDI 64 = linha inferior da clave de Sol)
        final semitoneOffset = note.midiNote - 64;
        final y = (bottomLineY - semitoneOffset * (spacing * 0.32)).clamp(8.0, size.height - 8.0);
        canvas.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: 10.5, height: 7.5),
          notePaint,
        );
        if (note.duration != NoteDuration.whole) {
          canvas.drawLine(
            Offset(x + 5, y),
            Offset(x + 5, y - 22),
            Paint()
              ..color = col
              ..strokeWidth = 1.6,
          );
        }
      }

      beatCounter += note.duration.beats;
      if (beatCounter >= score.beatsPerMeasure && i < score.notes.length - 1) {
        final barX = x + stepX * 0.5;
        canvas.drawLine(Offset(barX, top), Offset(barX, bottomLineY), staffPaint);
        beatCounter = 0.0;
      }
      x += stepX;
    }
  }

  @override
  bool shouldRepaint(covariant ScoreStaffPainter oldDelegate) =>
      oldDelegate.score != score || oldDelegate.activeNoteIndex != activeNoteIndex;
}

/// Painel visual Neon Luxuoso para o Estúdio Multimídia & Partituras (Bloco B).
class MultimediaMusicStudioControlCard extends StatefulWidget {
  final MultimediaMusicStudioService service;

  const MultimediaMusicStudioControlCard({super.key, required this.service});

  @override
  State<MultimediaMusicStudioControlCard> createState() =>
      _MultimediaMusicStudioControlCardState();
}

class _MultimediaMusicStudioControlCardState
    extends State<MultimediaMusicStudioControlCard> {
  String _exportStatus = '';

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
                Icon(Icons.music_off_rounded, color: muted, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Estúdio Multimídia & Partituras (Bloco B) desplugado.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }

        final score = widget.service.activeScore;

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
                  Icon(Icons.music_note_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bloco B • Estúdio Multimídia & Partituras',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  OmniPillBadge(
                    text: '${score.bpm} BPM • ${score.notes.length} NOTAS',
                    color: OmniTheme.neonEmerald,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                height: 88,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: isDark ? OmniTheme.slate950 : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderCol),
                ),
                child: CustomPaint(
                  painter: ScoreStaffPainter(
                    score: score,
                    activeNoteIndex: widget.service.activeNoteIndex,
                    accentColor: accent,
                    lineColor: muted.withAlpha(110),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final pair in const [
                    ('C4', 60),
                    ('D4', 62),
                    ('E4', 64),
                    ('G4', 67),
                    ('A4', 69),
                    ('C5', 72),
                  ])
                    ActionChip(
                      label: Text('+${pair.$1}', style: const TextStyle(fontSize: 11)),
                      onPressed: () => widget.service.addNote(
                        MusicalNoteEvent(
                          noteId: 'n_${DateTime.now().microsecondsSinceEpoch}',
                          midiNote: pair.$2,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      if (widget.service.isPlayingScore) {
                        widget.service.stopPlayback();
                      } else {
                        widget.service.playScorePreview();
                      }
                    },
                    icon: Icon(
                      widget.service.isPlayingScore
                          ? Icons.stop_rounded
                          : Icons.play_arrow_rounded,
                      size: 16,
                    ),
                    label: Text(widget.service.isPlayingScore ? 'Parar' : 'Tocar Mix WAV'),
                  ),
                  OutlinedButton(
                    onPressed: () => widget.service.transposeScore(2),
                    child: const Text('+2 st'),
                  ),
                  OutlinedButton(
                    onPressed: widget.service.removeLastNote,
                    child: const Text('Desfazer'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final dir = await widget.service.saveAllFormatsToDisk();
                      final midiSize = widget.service.exportScoreToMidiBytes().length;
                      final xmlLen = widget.service.exportScoreToMusicXml().length;
                      if (!mounted) return;
                      setState(() {
                        _exportStatus = dir != null
                            ? 'Exportado WAV/MIDI ($midiSize B)/MusicXML ($xmlLen chars)/ABC em $dir'
                            : 'MIDI ($midiSize B) & MusicXML ($xmlLen chars) gerados em memória.';
                      });
                    },
                    icon: const Icon(Icons.download_rounded, size: 15),
                    label: const Text('Exportar MIDI/XML/ABC/WAV'),
                  ),
                ],
              ),
              if (_exportStatus.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  _exportStatus,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: OmniTheme.monoStyle(fontSize: 10.5, color: accent),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
