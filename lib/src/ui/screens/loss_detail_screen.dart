import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_services.dart';
import '../../core/format.dart' as f;
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../../engine/claim_file.dart';
import '../../engine/deadlines.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'event_sheet.dart';
import 'evidence_tab.dart';
import 'loss_form_screen.dart';
import 'packet_screen.dart';
import 'timeline_tab.dart';
import 'worksheet_tab.dart';

class _DetailData {
  _DetailData(this.file, this.contacts);
  final ClaimFile? file;
  final List<AgencyContact> contacts;
}

/// One loss: its clock, evidence, timeline and worksheet.
class LossDetailScreen extends StatelessWidget {
  const LossDetailScreen({
    super.key,
    required this.lossId,
    this.initialTab = 0,
  });

  final int lossId;
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return DataView<_DetailData>(
      load: (s) async {
        final file = await s.claims.load(lossId);
        return _DetailData(
          file,
          file == null
              ? const []
              : await s.repository.contacts(stateCode: file.loss.stateCode),
        );
      },
      builder: (context, data) {
        final file = data.file;
        if (file == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('This loss was deleted.')),
          );
        }
        return _LossDetail(
          file: file,
          contacts: data.contacts,
          initialTab: initialTab,
        );
      },
    );
  }
}

class _LossDetail extends StatelessWidget {
  const _LossDetail({
    required this.file,
    required this.contacts,
    required this.initialTab,
  });

  final ClaimFile file;
  final List<AgencyContact> contacts;
  final int initialTab;

  Future<void> _menu(BuildContext context, String action) async {
    final services = AppScope.of(context);
    final loss = file.loss;
    switch (action) {
      case 'edit':
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => LossFormScreen(existing: loss),
          ),
        );
      case 'close':
        await services.repository.saveLoss(loss.copyWith(closed: !loss.closed));
      case 'delete':
        final ok = await confirm(
          context,
          title: 'Delete this loss?',
          message:
              'Its photos, timeline and worksheet will be deleted from this '
              'device. Build and keep a packet first if you may need them.',
        );
        if (!ok || !context.mounted) return;
        await services.repository.deleteLoss(loss.id!);
        await services.storage.deleteLossFiles(loss.id!);
        if (context.mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final loss = file.loss;
    return DefaultTabController(
      length: 4,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: Text(loss.title, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: 'Claim packet',
              icon: const Icon(Icons.inventory_2_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PacketScreen(lossId: loss.id!),
                ),
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (a) => _menu(context, a),
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Edit details')),
                PopupMenuItem(
                  value: 'close',
                  child: Text(loss.closed ? 'Reopen' : 'Close without a claim'),
                ),
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ],
          bottom: TabBar(
            isScrollable: false,
            tabs: [
              const Tab(icon: Icon(Icons.timer_outlined), text: 'Clock'),
              Tab(
                icon: Badge(
                  isLabelVisible: file.activeEvidence.isNotEmpty,
                  label: Text('${file.activeEvidence.length}'),
                  child: const Icon(Icons.photo_camera_outlined),
                ),
                text: 'Evidence',
              ),
              const Tab(icon: Icon(Icons.timeline), text: 'Timeline'),
              const Tab(
                icon: Icon(Icons.request_quote_outlined),
                text: 'Value',
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            ClockTab(file: file, contacts: contacts),
            EvidenceTab(file: file),
            TimelineTab(file: file),
            WorksheetTab(file: file),
          ],
        ),
      ),
    );
  }
}

/// Deadlines and what to do next.
class ClockTab extends StatelessWidget {
  const ClockTab({super.key, required this.file, required this.contacts});

  final ClaimFile file;
  final List<AgencyContact> contacts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loss = file.loss;
    final program = file.program;
    final strict = file.deadlines.where((d) => d.rule.strict).toList();
    final advice = file.deadlines.where((d) => !d.rule.strict).toList();
    final callContact = contacts.where((c) => c.phone != null).firstOrNull;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        if (!loss.closed && !file.isReported && program != null) ...[
          _CallWardenCard(file: file, contact: callContact),
          const SizedBox(height: 12),
        ],
        _Header(file: file),
        for (final w in file.deliveryWarnings) ...[
          const SizedBox(height: 12),
          Callout(
            icon: Icons.local_shipping_outlined,
            color: Palette.soon,
            title: 'Prove delivery',
            text: w,
          ),
        ],
        if (file.hasMissedDeadline) ...[
          const SizedBox(height: 12),
          Callout(
            icon: Icons.block,
            color: Palette.overdue,
            title: 'A deadline was missed',
            text:
                'Missed filing deadlines usually cannot be appealed. Call the '
                'agency to ask whether any part of the claim can still be '
                'considered, and keep a note of the answer on the timeline.',
          ),
        ],
        if (program == null) ...[
          const SizedBox(height: 12),
          Callout(
            icon: Icons.info_outline,
            color: theme.colorScheme.outline,
            text:
                'No rule pack covers this loss, so no deadlines are tracked. '
                'Ask the agency for its deadlines and log them as notes on '
                'the timeline.',
          ),
        ] else ...[
          SectionHeader('${program.agencyShort} deadlines'),
          for (final d in strict)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: DeadlineCard(file: file, status: d),
            ),
          if (advice.isNotEmpty) ...[
            const SectionHeader('Good practice'),
            for (final d in advice)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DeadlineCard(file: file, status: d),
              ),
          ],
          if (program.notices.isNotEmpty) ...[
            const SectionHeader('Know before you file'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final n in program.notices)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: theme.colorScheme.tertiary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(child: Text(n)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          if (program.requiredDocuments.isNotEmpty) ...[
            const SectionHeader('What the agency will want'),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    for (final doc in program.requiredDocuments)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.description_outlined),
                        title: Text(doc),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            '${program.disclaimer} Rules reviewed ${f.date(program.reviewedOn)}.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.file});

  final ClaimFile file;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loss = file.loss;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CauseAvatar(loss.cause, size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loss.cause.label,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        file.program == null
                            ? loss.stateCode
                            : '${file.program!.agencyShort} · ${file.program!.name}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                StagePill(file.stage),
              ],
            ),
            const SizedBox(height: 12),
            InfoRow(
              'Found',
              '${f.dateTime(loss.discoveredAt)} (${f.ago(loss.discoveredAt, file.now)})',
              icon: Icons.event,
            ),
            if (loss.lastDamageAt != null)
              InfoRow(
                'Last damage',
                f.dateTime(loss.lastDamageAt!),
                icon: Icons.event_repeat,
              ),
            if (loss.hasLocation || loss.locationNote != null)
              InfoRow(
                'Where',
                [
                  if (loss.locationNote != null) loss.locationNote!,
                  if (loss.hasLocation)
                    f.latLon(loss.latitude!, loss.longitude!),
                ].join('\n'),
                icon: Icons.place_outlined,
              ),
            if (loss.kind == LossKind.livestock)
              InfoRow(
                'Animals',
                '${loss.headDead} dead, ${loss.headInjured} injured'
                    '${loss.livestockClass == null ? '' : ' · ${loss.livestockClass!.plural.toLowerCase()}'}',
                icon: Icons.pets,
              ),
            if (loss.kind == LossKind.crop)
              InfoRow(
                'Crop',
                [
                  loss.cropType ?? 'Crop',
                  if (loss.acresAffected != null)
                    '${f.quantity(loss.acresAffected!)} acres',
                ].join(' · '),
                icon: Icons.agriculture,
              ),
            InfoRow(
              'Finding',
              loss.finding.label,
              icon: Icons.verified_outlined,
            ),
            if (file.herd != null)
              InfoRow(
                'Herd',
                '${file.herd!.herd.name} · ${file.herd!.missing.total} unaccounted',
                icon: Icons.format_list_numbered,
              ),
            if (loss.description != null) ...[
              const SizedBox(height: 6),
              Text(loss.description!, style: theme.textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}

class _CallWardenCard extends StatelessWidget {
  const _CallWardenCard({required this.file, required this.contact});

  final ClaimFile file;
  final AgencyContact? contact;

  @override
  Widget build(BuildContext context) {
    final program = file.program!;
    final report = file.deadlines
        .where((d) => d.state == DeadlineState.open && d.rule.strict)
        .firstOrNull;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Palette.rust, Palette.rust.withValues(alpha: 0.85)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.phone_in_talk, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Report it to ${program.agencyShort} today',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Call ${program.reportTo} while the evidence is fresh: it is '
            'gone within days.'
            '${report == null ? '' : ' ${report.rule.title}: ${report.countdown.toLowerCase()} (due ${f.dateDay(report.dueAt!)}).'}',
            style: const TextStyle(color: Colors.white),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (contact != null)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Palette.rust,
                  ),
                  onPressed: () =>
                      launchUrl(Uri(scheme: 'tel', path: contact!.phone)),
                  icon: const Icon(Icons.call),
                  label: Text('Call ${contact!.name}'),
                ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white),
                ),
                onPressed: () => showEventSheet(
                  context,
                  file: file,
                  initialType: EventType.report,
                  initialParty: contact?.name,
                ),
                icon: const Icon(Icons.edit_note),
                label: const Text('Log the report'),
              ),
            ],
          ),
          if (contact == null) ...[
            const SizedBox(height: 8),
            Text(
              'Tip: add your warden in Settings to call from here.',
              style: TextStyle(color: scheme.onPrimary.withValues(alpha: 0.85)),
            ),
          ],
        ],
      ),
    );
  }
}

/// A single deadline with its countdown, rule and a "done" action.
class DeadlineCard extends StatelessWidget {
  const DeadlineCard({super.key, required this.file, required this.status});

  final ClaimFile file;
  final DeadlineStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rule = status.rule;
    final color = urgencyColor(status.urgency, theme.colorScheme);
    final open = status.state == DeadlineState.open;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: open || status.state == DeadlineState.missed
                  ? color
                  : theme.colorScheme.outlineVariant,
              width: 5,
            ),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    rule.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                CountdownBadge(status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              status.state == DeadlineState.waiting
                  ? '${rule.days} days after ${rule.anchor.label}. '
                        '${rule.optional ? 'Only if you need it.' : ''}'
                  : status.satisfiedAt != null
                  ? 'Done ${f.dateTime(status.satisfiedAt!)}; due ${f.dateDay(status.dueAt!)}.'
                  : 'Due ${f.dateDay(status.dueAt!)} · ${rule.days} days '
                        'after ${rule.anchor.label}.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (open || status.state == DeadlineState.missed) ...[
              const SizedBox(height: 8),
              Text(rule.action),
            ],
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Tooltip(
                    message: rule.consequence,
                    triggerMode: TooltipTriggerMode.tap,
                    child: Row(
                      children: [
                        Icon(
                          Icons.menu_book_outlined,
                          size: 14,
                          color: theme.colorScheme.outline,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            rule.citation,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.outline,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (open || status.state == DeadlineState.missed)
                  TextButton.icon(
                    onPressed: () => showEventSheet(
                      context,
                      file: file,
                      initialType: rule.satisfiedBy.first,
                    ),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Log it'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
