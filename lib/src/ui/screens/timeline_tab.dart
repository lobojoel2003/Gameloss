import 'package:material_ui/material_ui.dart';

import '../../core/format.dart' as f;
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../../engine/claim_file.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'event_sheet.dart';

/// Everything that happened, from the first call to the check.
class TimelineTab extends StatelessWidget {
  const TimelineTab({super.key, required this.file});

  final ClaimFile file;

  static const _quick = [
    EventType.report,
    EventType.noticeForm,
    EventType.investigation,
    EventType.claimSent,
    EventType.claimReceived,
    EventType.decision,
    EventType.payment,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = <_Item>[
      _Item.discovered(file.loss),
      for (final e in file.events) _Item.event(e),
    ]..sort((a, b) => a.at.compareTo(b.at));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        if (file.awarded != null || file.paid > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'Claimed',
                    value: f.moneyWhole(file.claimed),
                    icon: Icons.request_quote_outlined,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    label: 'Offered',
                    value: file.awarded == null
                        ? '-'
                        : f.moneyWhole(file.awarded!),
                    icon: Icons.gavel_outlined,
                    color: Palette.rust,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    label: 'Paid',
                    value: f.moneyWhole(file.paid),
                    icon: Icons.payments_outlined,
                    color: Palette.calm,
                  ),
                ),
              ],
            ),
          ),
        Text('Log', style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final t in _quick)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    avatar: Icon(_icon(t), size: 18),
                    label: Text(_short(t)),
                    onPressed: () =>
                        showEventSheet(context, file: file, initialType: t),
                  ),
                ),
              ActionChip(
                avatar: const Icon(Icons.more_horiz, size: 18),
                label: const Text('Other'),
                onPressed: () => showEventSheet(
                  context,
                  file: file,
                  initialType: EventType.note,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        for (final (i, item) in items.indexed)
          _TimelineRow(
            item: item,
            first: i == 0,
            last: i == items.length - 1,
            onTap: item.event == null
                ? null
                : () =>
                      showEventSheet(context, file: file, existing: item.event),
          ),
        if (file.events.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'Log each call, form, delivery, decision and payment here. '
              'The deadlines on the Clock tab update from this timeline.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  static String _short(EventType t) => switch (t) {
    EventType.report => 'Reported',
    EventType.noticeForm => 'Notice filed',
    EventType.investigation => 'Investigated',
    EventType.claimSent => 'Claim sent',
    EventType.claimReceived => 'Claim received',
    EventType.decision => 'Decision',
    EventType.payment => 'Paid',
    _ => t.label,
  };
}

IconData _icon(EventType t) => switch (t) {
  EventType.report => Icons.phone_in_talk_outlined,
  EventType.noticeForm => Icons.description_outlined,
  EventType.investigation => Icons.search,
  EventType.contact => Icons.forum_outlined,
  EventType.claimSent => Icons.outbox_outlined,
  EventType.claimReceived => Icons.mark_email_read_outlined,
  EventType.decision => Icons.gavel_outlined,
  EventType.appealSent => Icons.outbox_outlined,
  EventType.appealReceived => Icons.mark_email_read_outlined,
  EventType.arbitrationRequested => Icons.balance_outlined,
  EventType.arbitrationDecision => Icons.balance,
  EventType.payment => Icons.payments_outlined,
  EventType.note => Icons.sticky_note_2_outlined,
};

class _Item {
  _Item.discovered(Loss loss)
    : at = loss.discoveredAt,
      title = 'Loss discovered',
      detail = loss.locationNote,
      icon = Icons.flag_outlined,
      event = null;

  _Item.event(LossEvent e)
    : at = e.occurredAt,
      title = e.type.label,
      detail = [
        if (e.method != null) e.method!.label,
        if (e.party != null) e.party!,
        if (e.reference != null) '#${e.reference}',
        if (e.amount != null) f.money(e.amount!),
        if (e.outcome != null) _outcome(e.outcome!),
        if (e.notes != null) e.notes!,
      ].join(' · '),
      icon = _icon(e.type),
      event = e;

  final DateTime at;
  final String title;
  final String? detail;
  final IconData icon;
  final LossEvent? event;

  static String _outcome(String id) {
    for (final fd in Finding.values) {
      if (fd.id == id) return fd.label;
    }
    return switch (id) {
      'approved' => 'Approved in full',
      'partial' => 'Approved in part',
      'denied' => 'Denied',
      _ => id,
    };
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.item,
    required this.first,
    required this.last,
    this.onTap,
  });

  final _Item item;
  final bool first;
  final bool last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lineColor = theme.colorScheme.outlineVariant;
    final paid = item.event?.type == EventType.payment;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Container(
                  width: 2,
                  height: 10,
                  color: first ? Colors.transparent : lineColor,
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: paid
                        ? Palette.calm
                        : theme.colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    item.icon,
                    size: 17,
                    color: paid
                        ? Colors.white
                        : theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: last ? Colors.transparent : lineColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          f.dateShort(item.at),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                    if (item.detail != null && item.detail!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.detail!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
