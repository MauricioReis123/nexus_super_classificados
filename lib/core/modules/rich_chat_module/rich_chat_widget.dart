import 'package:flutter/material.dart';
import '../../../config/omni_theme.dart';
import 'rich_chat_contract.dart';
import 'rich_chat_service.dart';

/// Widget reutilizável Neon Luxuoso para Chat Rico (Bloco A).
class RichChatControlCard extends StatefulWidget {
  final RichChatService service;
  final String roomId;

  const RichChatControlCard({
    super.key,
    required this.service,
    this.roomId = 'canal_geral',
  });

  @override
  State<RichChatControlCard> createState() => _RichChatControlCardState();
}

class _RichChatControlCardState extends State<RichChatControlCard> {
  final TextEditingController _msgCtrl = TextEditingController();

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  IconData _receiptIcon(DeliveryReceiptStatus r) {
    switch (r) {
      case DeliveryReceiptStatus.queuedOffline:
        return Icons.schedule_rounded;
      case DeliveryReceiptStatus.sent:
        return Icons.check_rounded;
      case DeliveryReceiptStatus.delivered:
      case DeliveryReceiptStatus.read:
        return Icons.done_all_rounded;
    }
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
                Icon(Icons.speaker_notes_off_rounded, color: muted, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Chat Rico com Áudio & Anexos (Bloco A) desplugado.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
        }

        final msgs = widget.service.messagesForRoom(widget.roomId);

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
                  Icon(Icons.forum_rounded, color: accent, size: 19),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Bloco A • Chat Rico & Anexos Offline',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                    ),
                  ),
                  OmniPillBadge(
                    text: '${msgs.length} MSGS',
                    color: OmniTheme.neonEmerald,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Fila offline: ${widget.service.offlinePendingCount} • Recibos sent/delivered/read ativos',
                style: TextStyle(fontSize: 11, color: muted),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Mensagem rica',
                        hintText: 'Digite ou anexe áudio/foto/doc...',
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: 'Anexar foto/arquivo',
                    onPressed: () async {
                      final att = await widget.service.pickDocumentOrMediaAttachment();
                      if (att == null) return;
                      await widget.service.sendRichMessage(
                        roomId: widget.roomId,
                        senderId: 'op_local',
                        senderName: 'Operador Matriz',
                        senderRole: 'operator',
                        type: att.kind,
                        text: 'Anexo: ${att.fileName}',
                        attachments: [att],
                      );
                    },
                    icon: Icon(Icons.attach_file_rounded, color: accent),
                  ),
                  IconButton(
                    tooltip: widget.service.isRecordingAudio
                        ? 'Parar e enviar áudio'
                        : 'Gravar nota de voz',
                    onPressed: () async {
                      if (widget.service.isRecordingAudio) {
                        final att =
                            await widget.service.stopAudioRecordingAndBuildAttachment();
                        if (att != null) {
                          await widget.service.sendRichMessage(
                            roomId: widget.roomId,
                            senderId: 'op_local',
                            senderName: 'Operador Matriz',
                            senderRole: 'operator',
                            type: RichMessageType.audio,
                            text: 'Nota de voz (${(att.durationMs / 1000).toStringAsFixed(1)}s)',
                            attachments: [att],
                          );
                        }
                      } else {
                        await widget.service.startAudioRecording();
                      }
                    },
                    icon: Icon(
                      widget.service.isRecordingAudio
                          ? Icons.stop_circle_rounded
                          : Icons.mic_rounded,
                      color: widget.service.isRecordingAudio
                          ? OmniTheme.neonRose
                          : OmniTheme.neonEmerald,
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () async {
                      if (_msgCtrl.text.trim().isEmpty) return;
                      await widget.service.sendRichMessage(
                        roomId: widget.roomId,
                        senderId: 'op_local',
                        senderName: 'Operador Matriz',
                        senderRole: 'operator',
                        type: RichMessageType.text,
                        text: _msgCtrl.text,
                      );
                      _msgCtrl.clear();
                    },
                    child: const Text('Enviar'),
                  ),
                ],
              ),
              if (msgs.isNotEmpty) ...[
                const SizedBox(height: 8),
                ...msgs.reversed.take(3).map(
                      (m) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '[${m.type.name}] ${m.text}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            ),
                            if (m.attachments.isNotEmpty &&
                                m.attachments.first.kind == RichMessageType.audio)
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: Icon(
                                  widget.service.playingAttachmentId ==
                                          m.attachments.first.attachmentId
                                      ? Icons.pause_circle_filled_rounded
                                      : Icons.play_circle_filled_rounded,
                                  size: 18,
                                  color: accent,
                                ),
                                onPressed: () => widget.service
                                    .playOrPauseAudioAttachment(m.attachments.first),
                              ),
                            const SizedBox(width: 6),
                            Icon(
                              _receiptIcon(m.receipt),
                              size: 14,
                              color: m.receipt == DeliveryReceiptStatus.read
                                  ? OmniTheme.neonCyan
                                  : muted,
                            ),
                          ],
                        ),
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
