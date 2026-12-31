import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'scanner_signature_contract.dart';
import 'scanner_signature_service.dart';

class SignaturePadPainter extends CustomPainter {
  final List<SignatureStrokePoint> points;
  final Color strokeColor;

  const SignaturePadPainter({required this.points, required this.strokeColor});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final paint = Paint()
      ..color = strokeColor
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (int i = 1; i < points.length; i++) {
      if (points[i].isStrokeStart) continue;
      canvas.drawLine(
        Offset(points[i - 1].x, points[i - 1].y),
        Offset(points[i].x, points[i].y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant SignaturePadPainter oldDelegate) => true;
}

/// Painel visual Neon Luxuoso com pad de assinatura digital & leitura QR/EAN-13 (Bloco F).
class ScannerSignatureControlCard extends StatefulWidget {
  final ScannerSignatureService service;

  const ScannerSignatureControlCard({super.key, required this.service});

  @override
  State<ScannerSignatureControlCard> createState() =>
      _ScannerSignatureControlCardState();
}

class _ScannerSignatureControlCardState
    extends State<ScannerSignatureControlCard> {
  final TextEditingController _codeCtrl =
      TextEditingController(text: '7891000315507');

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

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
                Icon(Icons.qr_code_scanner_rounded, color: muted, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Scanner QR/Barras & Assinatura Digital (Bloco F) desplugado.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }

        final lastProof = widget.service.lastSignatureProof;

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
                  Icon(Icons.draw_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bloco F • Scanner QR/EAN & Assinatura SHA-256',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  OmniPillBadge(
                    text: '${widget.service.scanHistory.length} LEITURAS',
                    color: accent,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _codeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Código EAN-13 / QR / PIX / Boleto',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () =>
                        widget.service.parseAndClassifyCode(_codeCtrl.text),
                    child: const Text('Validar'),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'OCR de Foto (ML Kit)',
                    onPressed: () =>
                        widget.service.runOcrFromCameraOrGallery(fromCamera: false),
                    icon: Icon(Icons.document_scanner_rounded, color: accent),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                height: 84,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: isDark ? OmniTheme.slate950 : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderCol),
                ),
                child: GestureDetector(
                  onPanStart: (d) => widget.service.addSignaturePoint(
                    SignatureStrokePoint(
                      x: d.localPosition.dx.clamp(0, 400),
                      y: d.localPosition.dy.clamp(0, 84),
                      isStrokeStart: true,
                    ),
                  ),
                  onPanUpdate: (d) => widget.service.addSignaturePoint(
                    SignatureStrokePoint(
                      x: d.localPosition.dx.clamp(0, 400),
                      y: d.localPosition.dy.clamp(0, 84),
                    ),
                  ),
                  child: ClipRect(
                    child: CustomPaint(
                      painter: SignaturePadPainter(
                        points: widget.service.activeSignaturePoints,
                        strokeColor: accent,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: widget.service.clearSignaturePad,
                    child: const Text('Limpar Traço'),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => widget.service.finalizeDigitalSignature(
                      documentTitle: 'Termo de Aceite Padrão',
                      signerName: 'Operador Validado',
                    ),
                    icon: const Icon(Icons.verified_rounded, size: 15),
                    label: const Text('Assinar SHA-256'),
                  ),
                ],
              ),
              if (lastProof != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Prova SHA-256: ${lastProof.sha256Hash.substring(0, 24)}...',
                  style: OmniTheme.monoStyle(
                    fontSize: 10.5,
                    color: OmniTheme.neonEmerald,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
