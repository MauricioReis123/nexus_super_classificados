import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../config/omni_theme.dart';
import 'payment_split_contract.dart';
import 'payment_split_service.dart';

/// Painel visual Neon Luxuoso para Split Multi-Recebedor & PIX EMV (Bloco D).
class PaymentSplitControlCard extends StatefulWidget {
  final PaymentSplitService service;

  const PaymentSplitControlCard({super.key, required this.service});

  @override
  State<PaymentSplitControlCard> createState() => _PaymentSplitControlCardState();
}

class _PaymentSplitControlCardState extends State<PaymentSplitControlCard> {
  final TextEditingController _amountCtrl = TextEditingController(text: '250.00');
  PixEmvChargePayload? _lastPix;

  @override
  void dispose() {
    _amountCtrl.dispose();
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
                Icon(Icons.call_split_rounded, color: muted, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Split Multi-Recebedor & PIX EMV (Bloco D) desplugado.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }

        final gross = double.tryParse(_amountCtrl.text.replaceAll(',', '.')) ?? 250.0;
        final split = widget.service.calculateSplit(grossAmount: gross);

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
                  Icon(Icons.call_split_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bloco D • Split Multi-Recebedor & PIX EMV',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  OmniPillBadge(
                    text: 'TAXA ${split.gatewayFee.toStringAsFixed(2)}',
                    color: OmniTheme.neonEmerald,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _amountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Valor Bruto (R\$)'),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () {
                      final pix = widget.service.generatePixCopiaECola(amount: gross);
                      setState(() => _lastPix = pix);
                      Clipboard.setData(ClipboardData(text: pix.brcodeCopiaECola));
                    },
                    icon: const Icon(Icons.qr_code_rounded, size: 15),
                    label: const Text('Gerar PIX'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...split.allocations.map(
                (a) => Text(
                  '• ${a.recipientName} (${a.role.name}): ${a.amount.toStringAsFixed(2)}',
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
              ),
              if (_lastPix != null) ...[
                const SizedBox(height: 6),
                Text(
                  'PIX Copia e Cola (CRC ${_lastPix!.crc16}): ${_lastPix!.brcodeCopiaECola}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: OmniTheme.monoStyle(fontSize: 10, color: accent),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
