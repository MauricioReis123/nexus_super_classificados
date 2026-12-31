import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'fiscal_printer_contract.dart';
import 'fiscal_printer_service.dart';

/// Painel visual Neon Luxuoso para PDF, Ponte Fiscal & Impressora ESC/POS (Bloco D).
class FiscalPrinterControlCard extends StatefulWidget {
  final FiscalPrinterService service;

  const FiscalPrinterControlCard({super.key, required this.service});

  @override
  State<FiscalPrinterControlCard> createState() =>
      _FiscalPrinterControlCardState();
}

class _FiscalPrinterControlCardState extends State<FiscalPrinterControlCard> {
  String _feedback = '';

  FiscalReceiptRequest get _sampleReceipt => const FiscalReceiptRequest(
        documentNumber: '000421',
        docType: FiscalDocumentType.nfce,
        customerName: 'Cliente Padrão',
        items: [
          FiscalLineItem(code: 'IT01', description: 'Serviço Padrão A', quantity: 1, unitPrice: 120.0),
          FiscalLineItem(code: 'IT02', description: 'Taxa Operacional', quantity: 1, unitPrice: 30.0),
        ],
        paymentMethodLabel: 'PIX',
        qrPayloadUrl: 'https://projetomatriz.local/nfce/000421',
      );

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
                Icon(Icons.receipt_long_rounded, color: muted, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Fiscal, PDF & Impressora Térmica ESC/POS (Bloco D) desplugado.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }

        final tax = widget.service.calculateTaxes(150.0);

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
                  Icon(Icons.print_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bloco D • PDF, Fiscal & Driver ESC/POS',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  OmniPillBadge(
                    text: tax.regime.name.toUpperCase(),
                    color: accent,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Tributo estimado (150,00): ${tax.totalTaxEstimated.toStringAsFixed(2)} • ${widget.service.lastPrinterStatus}',
                style: TextStyle(fontSize: 11, color: muted),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () async {
                      final path = await widget.service.saveReceiptPdfFile(_sampleReceipt);
                      final bytesLen = widget.service.generateReceiptPdfBytes(_sampleReceipt).length;
                      if (!mounted) return;
                      setState(() {
                        _feedback = path != null
                            ? 'PDF ($bytesLen B) salvo em $path'
                            : 'PDF gerado em memória ($bytesLen B).';
                      });
                    },
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 15),
                    label: const Text('Gerar PDF'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final res = await widget.service.emitFiscalDocument(_sampleReceipt);
                      if (!mounted) return;
                      setState(() {
                        _feedback = 'NFC-e ${res.protocol}: chave ${res.accessKey.substring(0, 12)}...';
                      });
                    },
                    icon: const Icon(Icons.account_balance_rounded, size: 15),
                    label: const Text('XML Fiscal'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await widget.service.printEscPos(_sampleReceipt);
                      if (!mounted) return;
                      setState(() => _feedback = widget.service.lastPrinterStatus);
                    },
                    icon: const Icon(Icons.receipt_rounded, size: 15),
                    label: const Text('ESC/POS 80mm'),
                  ),
                ],
              ),
              if (_feedback.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  _feedback,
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
