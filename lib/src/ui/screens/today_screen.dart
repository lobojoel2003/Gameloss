import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../core/format.dart' as f;
import '../../domain/models.dart';
import '../../engine/claim_file.dart';
import '../../engine/deadlines.dart';
import '../../engine/herd_ledger.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/loss_card.dart';
import 'loss_detail_screen.dart';
import 'settings_screen.dart';

class _TodayData {
  _TodayData(this.profile, this.summaries, this.ledgers);
  final RanchProfile profile;
  final List<LossSummary> summaries;
  final List<HerdLedger> ledgers;
}

/// The dashboard: what is due, what is open, and how the season stands.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  static Future<_TodayData> _load(AppServices s) async {
    final herds = await s.repository.herds();
    final ledgers = <HerdLedger>[];
    for (final h in herds.where((h) => h.seasonYear == s.clock().year)) {
      ledgers.add(
        HerdLedger.build(
          h,
          await s.repository.counts(h.id!),
          await s.repository.lossesForHerd(h.id!),
        ),
      );
    }
    return _TodayData(
      await s.repository.profile(),
      await s.claims.summaries(),
      ledgers,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gameloss'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: DataView<_TodayData>(
        load: _load,
        builder: (context, data) =>
            _TodayBody(data: data, onOpenTab: onOpenTab),
      ),
    );
  }
}

class _TodayBody extends StatelessWidget {
  const _TodayBody({required this.data, required this.onOpenTab});

  final _TodayData data;
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = AppScope.of(context).clock();
    final active = data.summaries.where((s) => s.isActive).toList();
    final due =
        <(LossSummary, DeadlineStatus)>[
          for (final s in active)
            for (final d in s.deadlines)
              if (d.state == DeadlineState.open ||
                  d.state == DeadlineState.missed)
                (s, d),
        ]..sort((a, b) {
          if (a.$2.state != b.$2.state) {
            return a.$2.state == DeadlineState.missed ? -1 : 1;
          }
          return a.$2.dueAt!.compareTo(b.$2.dueAt!);
        });
    final claimed = active.fold<double>(0, (s, l) => s + l.claimed);
    final paid = data.summaries.fold<double>(0, (s, l) => s + l.paid);
    final missing = data.ledgers.fold<int>(0, (s, l) => s + l.missing.total);
    final greeting = switch (now.hour) {
      < 12 => 'Good morning',
      < 18 => 'Good afternoon',
      _ => 'Good evening',
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [
        Text(
          data.profile.isEmpty
              ? greeting
              : '$greeting, ${data.profile.ownerName?.split(' ').first ?? data.profile.displayName}',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          f.dateDay(now),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (data.profile.isEmpty) ...[
          const SizedBox(height: 16),
          Callout(
            icon: Icons.badge_outlined,
            title: 'Add your details',
            text:
                'Your name, address and brand go on every claim packet. Add '
                'your local warden too, so you can call from the carcass.',
            action: FilledButton.tonal(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              ),
              child: const Text('Set up profile'),
            ),
          ),
        ],
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) {
            final tiles = [
              StatTile(
                icon: Icons.assignment_outlined,
                label: 'Open losses',
                value: '${active.length}',
              ),
              StatTile(
                icon: Icons.request_quote_outlined,
                label: 'Being claimed',
                value: f.moneyWhole(claimed),
                color: Palette.rust,
              ),
              StatTile(
                icon: Icons.payments_outlined,
                label: 'Paid to date',
                value: f.moneyWhole(paid),
                color: Palette.calm,
              ),
              StatTile(
                icon: Icons.search,
                label: 'Head unaccounted',
                value: '$missing',
                color: Palette.sky,
              ),
            ];
            final perRow = c.maxWidth > 700 ? 4 : 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final t in tiles)
                  SizedBox(
                    width: (c.maxWidth - 10 * (perRow - 1)) / perRow,
                    child: t,
                  ),
              ],
            );
          },
        ),
        SectionHeader(
          'Deadlines',
          trailing: due.isEmpty
              ? null
              : Text('${due.length} open', style: theme.textTheme.bodySmall),
        ),
        if (due.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline, color: Palette.calm),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      active.isEmpty
                          ? 'No open losses. When you find a carcass or damage, '
                                'tap Record a loss and the clock starts.'
                          : 'Nothing is due right now.',
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (final (i, item) in due.take(6).indexed) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  _DeadlineTile(summary: item.$1, status: item.$2),
                ],
              ],
            ),
          ),
        SectionHeader(
          'Open losses',
          trailing: TextButton(
            onPressed: () => onOpenTab(1),
            child: const Text('See all'),
          ),
        ),
        if (active.isEmpty)
          const EmptyState(
            icon: Icons.add_a_photo_outlined,
            title: 'No open losses',
            message:
                'Record a loss at the carcass or the field. Gameloss guides '
                'the photos and starts every deadline.',
          )
        else
          for (final s in active.take(4))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: LossCard(summary: s),
            ),
        if (data.ledgers.isNotEmpty) ...[
          SectionHeader(
            'This season',
            trailing: TextButton(
              onPressed: () => onOpenTab(2),
              child: const Text('Herds'),
            ),
          ),
          for (final l in data.ledgers)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _HerdStrip(ledger: l),
            ),
        ],
      ],
    );
  }
}

class _DeadlineTile extends StatelessWidget {
  const _DeadlineTile({required this.summary, required this.status});

  final LossSummary summary;
  final DeadlineStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LossDetailScreen(lossId: summary.loss.id!),
        ),
      ),
      title: Text(
        status.rule.title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        '${status.dueAt == null ? '' : 'Due ${f.dateShort(status.dueAt!)} · '}'
        '${summary.loss.title}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall,
      ),
      trailing: CountdownBadge(status, dense: true),
    );
  }
}

class _HerdStrip extends StatelessWidget {
  const _HerdStrip({required this.ledger});

  final HerdLedger ledger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = ledger.herd;
    final species = h.species;
    final parts = <String>[
      'Turned out ${ledger.turnout.adults} ${species.adultLabel.toLowerCase()}'
          '${species.hasYoung ? ', ${ledger.turnout.young} ${species.youngLabel!.toLowerCase()}' : ''}',
      if (ledger.lastCountOn != null)
        '${ledger.lastCountKind!.label} ${f.dateShort(ledger.lastCountOn!)}',
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    h.name,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(parts.join(' · '), style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${ledger.missing.total}',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: ledger.missing.total > 0
                        ? Palette.rust
                        : theme.colorScheme.onSurface,
                  ),
                ),
                Text('missing', style: theme.textTheme.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
