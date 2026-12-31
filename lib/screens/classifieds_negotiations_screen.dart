import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/omni_theme.dart';
import '../modals/classifieds_listing_detail_modal.dart';
import '../models/classifieds_models.dart';
import '../providers/nexus_classifieds_provider.dart';

/// Aba 3 — Negociações, Propostas, Chamadas WebRTC & Agenda de Visitas/Vistorias
class ClassifiedsNegotiationsScreen extends StatefulWidget {
  const ClassifiedsNegotiationsScreen({super.key});

  @override
  State<ClassifiedsNegotiationsScreen> createState() =>
      _ClassifiedsNegotiationsScreenState();
}

class _ClassifiedsNegotiationsScreenState
    extends State<ClassifiedsNegotiationsScreen> {
  int _subTabIndex = 0; // 0 = Conversas & Propostas, 1 = Agenda de Visitas
  String? _selectedThreadId;
  final _messageCtrl = TextEditingController();
  final _offerCtrl = TextEditingController();
  bool _includeOfferAmount = false;

  @override
  void dispose() {
    _messageCtrl.dispose();
    _offerCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendMessage(
    NexusClassifiedsProvider nx,
    NegotiationThread thread,
  ) async {
    final text = _messageCtrl.text.trim();
    final offerVal = _includeOfferAmount
        ? double.tryParse(_offerCtrl.text.replaceAll(',', '.'))
        : null;
    if (text.isEmpty && offerVal == null) return;

    await nx.sendNegotiationMessage(
      threadId: thread.id,
      text: text,
      offeredPriceBrl: offerVal,
    );
    _messageCtrl.clear();
    if (_includeOfferAmount) {
      setState(() => _includeOfferAmount = false);
      _offerCtrl.clear();
    }
  }

  Future<void> _openCounterOfferDialog(
    BuildContext context,
    NexusClassifiedsProvider nx,
    NegotiationThread thread,
  ) async {
    final ctrl = TextEditingController(
      text: (thread.activeProposal?.offeredPriceBrl ?? thread.listingPriceBrl)
          .toStringAsFixed(2),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: OmniTheme.slate950,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: OmniTheme.alpha(OmniTheme.amber400, 0.5)),
        ),
        title: const Text(
          'Enviar Contraproposta',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
        ),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: OmniTheme.monoStyle(fontSize: 18, color: OmniTheme.amber400),
          decoration: const InputDecoration(labelText: 'Novo Valor (R\$)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              final val = double.tryParse(ctrl.text.replaceAll(',', '.'));
              if (val != null && val > 0) {
                await nx.respondToProposal(
                  threadId: thread.id,
                  decision: ProposalStatus.contraProposta,
                  counterOfferBrl: val,
                );
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Enviar Contraproposta'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  Future<void> _openQuickScheduleDialog(
    BuildContext context,
    NexusClassifiedsProvider nx,
  ) async {
    if (nx.allListings.isEmpty) return;
    ClassifiedListing selectedListing = nx.allListings.first;
    VisitScheduleType selectedType = VisitScheduleType.visitaPresencial;
    DateTime date = DateTime.now().add(const Duration(days: 1));
    TimeOfDay time = const TimeOfDay(hour: 15, minute: 0);
    final notesCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          backgroundColor: OmniTheme.slate950,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: OmniTheme.alpha(OmniTheme.neonCyan, 0.45)),
          ),
          title: const Text(
            'Novo Agendamento (Sem Conflito)',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedListing.id,
                  isExpanded: true,
                  dropdownColor: OmniTheme.slate900,
                  decoration: const InputDecoration(labelText: 'Anúncio'),
                  items: nx.allListings
                      .map(
                        (l) => DropdownMenuItem(
                          value: l.id,
                          child: Text(l.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12)),
                        ),
                      )
                      .toList(),
                  onChanged: (id) {
                    if (id == null) return;
                    setModal(() {
                      selectedListing =
                          nx.allListings.firstWhere((e) => e.id == id);
                    });
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<VisitScheduleType>(
                  value: selectedType,
                  dropdownColor: OmniTheme.slate900,
                  decoration: const InputDecoration(labelText: 'Modalidade'),
                  items: VisitScheduleType.values
                      .map(
                        (t) => DropdownMenuItem(
                          value: t,
                          child: Text(t.label,
                              style: const TextStyle(fontSize: 12)),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModal(() => selectedType = v);
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: date,
                            firstDate: DateTime.now(),
                            lastDate:
                                DateTime.now().add(const Duration(days: 90)),
                          );
                          if (picked != null) setModal(() => date = picked);
                        },
                        icon: const Icon(Icons.calendar_today_rounded, size: 14),
                        label: Text(
                          '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showTimePicker(
                            context: ctx,
                            initialTime: time,
                          );
                          if (picked != null) setModal(() => time = picked);
                        },
                        icon: const Icon(Icons.schedule_rounded, size: 14),
                        label: Text(
                          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                  decoration: const InputDecoration(
                    labelText: 'Ponto de encontro / observações',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () async {
                final scheduledAt = DateTime(
                  date.year,
                  date.month,
                  date.day,
                  time.hour,
                  time.minute,
                );
                await nx.scheduleVisitForListing(
                  listing: selectedListing,
                  type: selectedType,
                  scheduledAt: scheduledAt,
                  notes: notesCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Confirmar Agenda'),
            ),
          ],
        ),
      ),
    );
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nx = context.watch<NexusClassifiedsProvider>();
    final threads = nx.threads;
    final visits = nx.visits;

    NegotiationThread? activeThread;
    if (threads.isNotEmpty) {
      activeThread = threads.firstWhere(
        (t) => t.id == _selectedThreadId,
        orElse: () => threads.first,
      );
    }

    return Column(
      children: [
        // Seletor de Sub-Aba
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          color: OmniTheme.slate950,
          child: Row(
            children: [
              Expanded(
                child: _SubTabPill(
                  icon: Icons.chat_bubble_rounded,
                  label: 'Conversas & Propostas (${threads.length})',
                  active: _subTabIndex == 0,
                  accent: OmniTheme.neonCyan,
                  onTap: () => setState(() => _subTabIndex = 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SubTabPill(
                  icon: Icons.event_available_rounded,
                  label: 'Agenda & Vistorias (${visits.length})',
                  active: _subTabIndex == 1,
                  accent: OmniTheme.neonEmerald,
                  onTap: () => setState(() => _subTabIndex = 1),
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: _subTabIndex == 0
              ? _buildConversationsTab(context, nx, threads, activeThread)
              : _buildVisitsTab(context, nx, visits),
        ),
      ],
    );
  }

  Widget _buildConversationsTab(
    BuildContext context,
    NexusClassifiedsProvider nx,
    List<NegotiationThread> threads,
    NegotiationThread? activeThread,
  ) {
    if (threads.isEmpty || activeThread == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.forum_outlined,
                  size: 46, color: OmniTheme.slate500),
              const SizedBox(height: 10),
              const Text(
                'Nenhuma negociação ativa no momento.',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Abra qualquer anúncio na aba Explorar para enviar propostas ou iniciar chamada WebRTC.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: OmniTheme.slate400),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () => nx.setActiveTab(ClassifiedsMainTab.explorar),
                icon: const Icon(Icons.explore_rounded, size: 16),
                label: const Text('Explorar Anúncios'),
              ),
            ],
          ),
        ),
      );
    }

    final peerLabel = activeThread.sellerId == nx.currentActorId
        ? activeThread.buyerName
        : activeThread.sellerName;
    final matchingListing = nx.allListings.cast<ClassifiedListing?>().firstWhere(
          (l) => l?.id == activeThread.listingId,
          orElse: () => null,
        );

    return Column(
      children: [
        // Seletor horizontal rápido de threads
        SizedBox(
          height: 54,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            itemCount: threads.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              final t = threads[idx];
              final selected = t.id == activeThread.id;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _selectedThreadId = t.id),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected
                        ? OmniTheme.alpha(OmniTheme.neonCyan, 0.16)
                        : OmniTheme.slate900,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color:
                          selected ? OmniTheme.neonCyan : OmniTheme.slate800,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.sell_rounded,
                        size: 14,
                        color:
                            selected ? OmniTheme.neonCyan : OmniTheme.slate400,
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 160),
                        child: Text(
                          t.listingTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: selected ? OmniTheme.neonCyan : Colors.white,
                          ),
                        ),
                      ),
                      if (t.unreadCount > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: OmniTheme.neonRose,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${t.unreadCount}',
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // Header da Thread + Botão WebRTC P2P
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          padding: const EdgeInsets.all(11),
          decoration: OmniTheme.neonCardDecoration(radius: 16),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: matchingListing != null
                      ? () => showListingDetailSheet(context, matchingListing)
                      : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeThread.listingTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Com: $peerLabel • R\$ ${activeThread.listingPriceBrl.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: OmniTheme.slate400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => nx.startNegotiationVoiceCall(
                  thread: activeThread,
                  peerTargetLabel: peerLabel,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: OmniTheme.neonEmerald,
                  foregroundColor: const Color(0xFF05080F),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
                icon: const Icon(Icons.call_rounded, size: 15),
                label: const Text('WebRTC', style: TextStyle(fontSize: 11.5)),
              ),
            ],
          ),
        ),

        // Card de Proposta Ativa (se houver)
        if (activeThread.activeProposal != null) ...[
          const SizedBox(height: 8),
          _ProposalBanner(
            proposal: activeThread.activeProposal!,
            onAccept: () => nx.respondToProposal(
              threadId: activeThread.id,
              decision: ProposalStatus.aceita,
            ),
            onCounter: () =>
                _openCounterOfferDialog(context, nx, activeThread),
            onDecline: () => nx.respondToProposal(
              threadId: activeThread.id,
              decision: ProposalStatus.recusada,
            ),
          ),
        ],

        // Timeline de Mensagens
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            itemCount: activeThread.messages.length,
            itemBuilder: (_, idx) {
              final msg = activeThread.messages[idx];
              final isMe = msg.senderId == nx.currentActorId;
              final isSystem = msg.senderRole == 'system';

              if (isSystem) {
                return Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: OmniTheme.alpha(OmniTheme.amber400, 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: OmniTheme.alpha(OmniTheme.amber400, 0.45)),
                    ),
                    child: Text(
                      msg.text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: OmniTheme.amber400,
                      ),
                    ),
                  ),
                );
              }

              return Align(
                alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.78,
                  ),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isMe
                        ? OmniTheme.alpha(OmniTheme.neonCyan, 0.16)
                        : OmniTheme.bgCard,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isMe
                          ? OmniTheme.alpha(OmniTheme.neonCyan, 0.5)
                          : OmniTheme.slate800,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        msg.senderName,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: isMe ? OmniTheme.neonCyan : OmniTheme.amber400,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        msg.text,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Colors.white,
                          height: 1.3,
                        ),
                      ),
                      if (msg.offeredPriceBrl != null) ...[
                        const SizedBox(height: 6),
                        OmniPillBadge(
                          text:
                              'Proposta: R\$ ${msg.offeredPriceBrl!.toStringAsFixed(2)}',
                          color: OmniTheme.neonEmerald,
                          icon: Icons.local_offer_rounded,
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // Composer de Mensagem + Proposta
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: const BoxDecoration(
            color: OmniTheme.slate950,
            border: Border(top: BorderSide(color: OmniTheme.slate800)),
          ),
          child: Column(
            children: [
              if (_includeOfferAmount)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: _offerCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: OmniTheme.monoStyle(
                        fontSize: 14, color: OmniTheme.neonEmerald),
                    decoration: const InputDecoration(
                      labelText: 'Valor da Proposta (R\$)',
                      prefixIcon: Icon(Icons.local_offer_rounded,
                          size: 16, color: OmniTheme.neonEmerald),
                    ),
                  ),
                ),
              Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(
                        () => _includeOfferAmount = !_includeOfferAmount),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _includeOfferAmount
                            ? OmniTheme.alpha(OmniTheme.neonEmerald, 0.2)
                            : OmniTheme.slate900,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _includeOfferAmount
                              ? OmniTheme.neonEmerald
                              : OmniTheme.slate700,
                        ),
                      ),
                      child: Icon(
                        Icons.local_offer_rounded,
                        size: 18,
                        color: _includeOfferAmount
                            ? OmniTheme.neonEmerald
                            : OmniTheme.slate300,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _messageCtrl,
                      onSubmitted: (_) => _sendMessage(nx, activeThread),
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: const InputDecoration(
                        hintText: 'Escreva uma mensagem ou negocie...',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () => _sendMessage(nx, activeThread),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                    ),
                    child: const Icon(Icons.send_rounded, size: 18),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVisitsTab(
    BuildContext context,
    NexusClassifiedsProvider nx,
    List<VisitInspectionSchedule> visits,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: OmniTheme.neonCardDecoration(
            borderColor: OmniTheme.alpha(OmniTheme.neonEmerald, 0.45),
          ),
          child: Row(
            children: [
              const Icon(Icons.event_note_rounded,
                  color: OmniTheme.neonEmerald, size: 24),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Visitas, Test-Drives & Vistorias',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Detecção automática de conflito na agenda + previsão climática local.',
                      style:
                          TextStyle(fontSize: 11, color: OmniTheme.slate400),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _openQuickScheduleDialog(context, nx),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Agendar'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (visits.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: OmniTheme.neonCardDecoration(),
            child: const Column(
              children: [
                Icon(Icons.calendar_month_rounded,
                    size: 42, color: OmniTheme.slate500),
                SizedBox(height: 8),
                Text(
                  'Nenhum agendamento registrado ainda.',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5),
                ),
                SizedBox(height: 4),
                Text(
                  'Toque em "Agendar" acima ou em qualquer anúncio para marcar visita ou vistoria.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, color: OmniTheme.slate400),
                ),
              ],
            ),
          )
        else
          ...visits.map((v) {
            final dt = DateTime.tryParse(v.scheduledAtIso);
            final whenLabel = dt != null
                ? '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} às ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}'
                : v.scheduledAtIso;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(13),
              decoration: OmniTheme.neonCardDecoration(
                borderColor: OmniTheme.alpha(OmniTheme.neonEmerald, 0.4),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      OmniPillBadge(
                        text: v.scheduleType.label,
                        color: OmniTheme.neonEmerald,
                        icon: Icons.verified_rounded,
                      ),
                      const SizedBox(width: 6),
                      OmniPillBadge(
                        text: v.status.label,
                        color: OmniTheme.neonCyan,
                      ),
                      const Spacer(),
                      Text(
                        whenLabel,
                        style: OmniTheme.monoStyle(
                          fontSize: 11.5,
                          color: OmniTheme.amber400,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    v.listingTitle,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined,
                          size: 14, color: OmniTheme.slate400),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          v.address,
                          style: const TextStyle(
                              fontSize: 11.5, color: OmniTheme.slate300),
                        ),
                      ),
                    ],
                  ),
                  if (v.notes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Obs: ${v.notes}',
                      style: const TextStyle(
                          fontSize: 11.5, color: OmniTheme.slate400),
                    ),
                  ],
                  if (v.weatherConditionSummary.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: OmniTheme.slate900,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: OmniTheme.alpha(OmniTheme.sky400, 0.35)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.wb_cloudy_rounded,
                              size: 15, color: OmniTheme.sky400),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              v.weatherConditionSummary,
                              style: const TextStyle(
                                  fontSize: 11, color: OmniTheme.slate200),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
      ],
    );
  }
}

class _SubTabPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  const _SubTabPill({
    required this.icon,
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: active ? OmniTheme.alpha(accent, 0.16) : OmniTheme.slate900,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: active ? accent : OmniTheme.slate800),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: active ? accent : OmniTheme.slate400),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: active ? accent : OmniTheme.slate300,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProposalBanner extends StatelessWidget {
  final ProposalOffer proposal;
  final VoidCallback onAccept;
  final VoidCallback onCounter;
  final VoidCallback onDecline;

  const _ProposalBanner({
    required this.proposal,
    required this.onAccept,
    required this.onCounter,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    final color = proposal.status == ProposalStatus.aceita
        ? OmniTheme.neonEmerald
        : proposal.status == ProposalStatus.recusada
            ? OmniTheme.neonRose
            : OmniTheme.amber400;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: OmniTheme.alpha(color, 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: OmniTheme.alpha(color, 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              OmniPillBadge(text: proposal.status.label, color: color),
              const Spacer(),
              Text(
                'R\$ ${proposal.offeredPriceBrl.toStringAsFixed(2)}',
                style: OmniTheme.monoStyle(
                  fontSize: 15,
                  color: color,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          if (proposal.status == ProposalStatus.pendente ||
              proposal.status == ProposalStatus.contraProposta) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: onAccept,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: OmniTheme.neonEmerald,
                      foregroundColor: const Color(0xFF05080F),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: const Text('Aceitar',
                        style: TextStyle(fontSize: 11.5)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onCounter,
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: OmniTheme.amber400),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: const Text('Contra',
                        style: TextStyle(
                            fontSize: 11.5, color: OmniTheme.amber400)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onDecline,
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: OmniTheme.neonRose),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    child: const Text('Recusar',
                        style: TextStyle(
                            fontSize: 11.5, color: OmniTheme.neonRose)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
