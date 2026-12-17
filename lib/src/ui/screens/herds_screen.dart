import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../core/format.dart' as f;
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../../domain/us_states.dart';
import '../../engine/herd_ledger.dart';
import '../theme.dart';
import '../widgets/common.dart';

Future<List<HerdLedger>> _loadLedgers(AppServices s) async {
  final out = <HerdLedger>[];
  for (final h in await s.repository.herds()) {
    out.add(
      HerdLedger.build(
        h,
        await s.repository.counts(h.id!),
        await s.repository.lossesForHerd(h.id!),
      ),
    );
  }
  return out;
}

/// Herds and their count books.
class HerdsScreen extends StatelessWidget {
  const HerdsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Herds')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-herd',
        onPressed: () => showHerdSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Add herd'),
      ),
      body: DataView<List<HerdLedger>>(
        load: _loadLedgers,
        builder: (context, ledgers) {
          if (ledgers.isEmpty) {
            return const Center(
              child: EmptyState(
                icon: Icons.format_list_numbered,
                title: 'Keep head counts',
                message:
                    'Count at turnout, during the season and at shipping. '
                    'The counts back up claims for missing animals, and '
                    'shipping weights back up claims for lighter calves.',
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              for (final l in ledgers)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _HerdCard(ledger: l),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _HerdCard extends StatelessWidget {
  const _HerdCard({required this.ledger});

  final HerdLedger ledger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = ledger.herd;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HerdDetailScreen(herdId: h.id!),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      h.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text('${h.seasonYear}', style: theme.textTheme.labelLarge),
                ],
              ),
              Text(
                [
                  h.species.label,
                  if (h.allotment != null) h.allotment!,
                  if (h.stateCode != null) h.stateCode!,
                ].join(' · '),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _Figure('Turned out', '${ledger.turnout.total}'),
                  _Figure(
                    ledger.lastCountKind?.label ?? 'Last count',
                    ledger.lastCount == null
                        ? '-'
                        : '${ledger.lastCount!.total}',
                  ),
                  _Figure('Wildlife kills', '${ledger.confirmedLosses.total}'),
                  _Figure(
                    'Missing',
                    '${ledger.missing.total}',
                    color: ledger.missing.total > 0 ? Palette.rust : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, {this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// One herd's season.
class HerdDetailScreen extends StatelessWidget {
  const HerdDetailScreen({super.key, required this.herdId});

  final int herdId;

  @override
  Widget build(BuildContext context) {
    return DataView<HerdLedger?>(
      load: (s) async {
        final h = await s.repository.herd(herdId);
        if (h == null) return null;
        return HerdLedger.build(
          h,
          await s.repository.counts(herdId),
          await s.repository.lossesForHerd(herdId),
        );
      },
      builder: (context, ledger) {
        if (ledger == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Herd not found')),
          );
        }
        return _HerdDetail(ledger: ledger);
      },
    );
  }
}

class _HerdDetail extends StatelessWidget {
  const _HerdDetail({required this.ledger});

  final HerdLedger ledger;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final h = ledger.herd;
    final sp = h.species;
    String pair(HeadPair p) => sp.hasYoung
        ? '${p.adults} ${sp.adultLabel.toLowerCase()}, ${p.young} ${sp.youngLabel!.toLowerCase()}'
        : '${p.adults} ${sp.adultLabel.toLowerCase()}';
    final shortfall = ledger.weightShortfallPerHeadLb;
    return Scaffold(
      appBar: AppBar(
        title: Text(h.name),
        actions: [
          IconButton(
            tooltip: 'Edit herd',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => showHerdSheet(context, existing: h),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-count',
        onPressed: () => showCountSheet(context, herd: h, ledger: ledger),
        icon: const Icon(Icons.add),
        label: const Text('Add count'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${h.seasonYear} season · ${sp.label}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (h.allotment != null) Text(h.allotment!),
                  const SizedBox(height: 10),
                  InfoRow('Turned out', pair(ledger.turnout)),
                  if (ledger.removed.total > 0)
                    InfoRow('Removed early', pair(ledger.removed)),
                  if (ledger.knownDeaths.total > 0)
                    InfoRow('Known deaths', pair(ledger.knownDeaths)),
                  InfoRow('Wildlife kills', pair(ledger.confirmedLosses)),
                  InfoRow('Should be', pair(ledger.expected)),
                  InfoRow(
                    ledger.lastCountKind?.label ?? 'Counted',
                    ledger.lastCount == null
                        ? 'No count yet'
                        : '${pair(ledger.lastCount!)} on ${f.date(ledger.lastCountOn!)}',
                  ),
                  const Divider(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Unaccounted for',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        pair(ledger.missing),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: Palette.rust,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  if (h.normalLossPct != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Beyond the normal ${f.quantity(h.normalLossPct!)}% loss: '
                      '${pair(ledger.excessMissing)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  if (ledger.lossRatePct != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Death loss including missing: '
                      '${ledger.lossRatePct!.toStringAsFixed(1)}% of turnout',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (h.referenceWeightLb != null) ...[
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.scale_outlined, color: Palette.sky),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        ledger.shippedWeightLb == null
                            ? 'Reference weight ${f.quantity(h.referenceWeightLb!)} lb. '
                                  'Add the average weight at shipping to compare.'
                            : 'Shipped at ${f.quantity(ledger.shippedWeightLb!)} lb against '
                                  'a ${f.quantity(h.referenceWeightLb!)} lb reference'
                                  '${shortfall != null && shortfall > 0 ? ': ${f.quantity(shortfall)} lb lighter per head, ${f.quantity(ledger.weightShortfallTotalLb!)} lb in all.' : '.'}',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          SectionHeader('Count book (${ledger.counts.length})'),
          if (ledger.counts.isEmpty)
            const EmptyState(
              icon: Icons.format_list_numbered,
              title: 'Start with turnout',
              message:
                  'Record how many went out, then every range count, any '
                  'known deaths, and the count at gather or shipping.',
            )
          else
            Card(
              child: Column(
                children: [
                  for (final (i, c) in ledger.counts.indexed) ...[
                    if (i > 0) const Divider(indent: 16, endIndent: 16),
                    ListTile(
                      onTap: () => showCountSheet(
                        context,
                        herd: h,
                        ledger: ledger,
                        existing: c,
                      ),
                      leading: Icon(_countIcon(c.kind)),
                      title: Text(c.kind.label),
                      subtitle: Text(
                        '${f.date(c.countedOn)}'
                        '${(sp.hasYoung ? c.youngAvgWeightLb : c.adultAvgWeightLb) == null ? '' : ' · avg ${f.quantity((sp.hasYoung ? c.youngAvgWeightLb : c.adultAvgWeightLb)!)} lb'}'
                        '${c.notes == null ? '' : ' · ${c.notes}'}',
                      ),
                      trailing: Text(
                        sp.hasYoung
                            ? '${c.adults} / ${c.young}'
                            : '${c.adults}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          if (sp.hasYoung && ledger.counts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 4),
              child: Text(
                'Counts show ${sp.adultLabel.toLowerCase()} / ${sp.youngLabel!.toLowerCase()}.',
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

IconData _countIcon(CountKind k) => switch (k) {
  CountKind.turnout => Icons.logout,
  CountKind.tally => Icons.visibility_outlined,
  CountKind.removed => Icons.local_shipping_outlined,
  CountKind.knownDeath => Icons.healing_outlined,
  CountKind.shipping => Icons.login,
};

/// Add or edit a herd.
Future<void> showHerdSheet(BuildContext context, {Herd? existing}) {
  return showFormSheet<void>(
    context,
    title: existing == null ? 'Add a herd' : 'Edit herd',
    builder: (_) => _HerdForm(existing: existing),
  );
}

class _HerdForm extends StatefulWidget {
  const _HerdForm({this.existing});

  final Herd? existing;

  @override
  State<_HerdForm> createState() => _HerdFormState();
}

class _HerdFormState extends State<_HerdForm> {
  late HerdSpecies _species = widget.existing?.species ?? HerdSpecies.cowCalf;
  late bool _openRange = widget.existing?.openRange ?? true;
  late String? _state = widget.existing?.stateCode;
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _year = TextEditingController(
    text: '${widget.existing?.seasonYear ?? DateTime.now().year}',
  );
  late final _allotment = TextEditingController(
    text: widget.existing?.allotment,
  );
  late final _normal = TextEditingController(
    text: widget.existing?.normalLossPct == null
        ? ''
        : f.quantity(widget.existing!.normalLossPct!),
  );
  late final _reference = TextEditingController(
    text: widget.existing?.referenceWeightLb == null
        ? ''
        : f.quantity(widget.existing!.referenceWeightLb!),
  );

  @override
  void dispose() {
    for (final c in [_name, _year, _allotment, _normal, _reference]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      toast(context, 'Give the herd a name');
      return;
    }
    final h = Herd(
      id: widget.existing?.id,
      name: _name.text,
      species: _species,
      seasonYear: int.tryParse(_year.text.trim()) ?? DateTime.now().year,
      stateCode: _state,
      allotment: _allotment.text,
      openRange: _openRange,
      normalLossPct: parseNumber(_normal.text),
      referenceWeightLb: parseNumber(_reference.text),
    );
    await AppScope.of(context).repository.saveHerd(h);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await confirm(
      context,
      title: 'Delete this herd?',
      message: 'Its count book is deleted. Losses linked to it are kept.',
    );
    if (!ok || !mounted) return;
    await AppScope.of(context).repository.deleteHerd(widget.existing!.id!);
    if (!mounted) return;
    Navigator.of(context)
      ..pop()
      ..pop();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _name,
          decoration: const InputDecoration(
            labelText: 'Name',
            hintText: 'North allotment pairs',
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: DropdownButtonFormField<HerdSpecies>(
                initialValue: _species,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Kind'),
                items: [
                  for (final s in HerdSpecies.values)
                    DropdownMenuItem(value: s, child: Text(s.label)),
                ],
                onChanged: (s) => setState(() => _species = s!),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: TextField(
                controller: _year,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Season'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _allotment,
                decoration: const InputDecoration(
                  labelText: 'Allotment or pasture',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<String?>(
                initialValue: _state,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'State'),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('-'),
                  ),
                  for (final s in usStates.keys)
                    DropdownMenuItem<String?>(value: s, child: Text(s)),
                ],
                onChanged: (s) => setState(() => _state = s),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _openRange,
          onChanged: (v) => setState(() => _openRange = v),
          title: const Text('Open range or rough country'),
          subtitle: const Text(
            'Where carcasses are hard to find. Missing-animal multipliers '
            'usually only apply here.',
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _normal,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Normal loss %',
                  helperText: 'Non-wildlife, prior years',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _reference,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Reference weight (lb)',
                  helperText:
                      'Avg ${(_species.youngLabel ?? _species.adultLabel).toLowerCase()} at shipping',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            if (widget.existing != null)
              TextButton.icon(
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete'),
                style: TextButton.styleFrom(foregroundColor: Palette.urgent),
              ),
            const Spacer(),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      ],
    );
  }
}

/// Add or edit a count.
Future<void> showCountSheet(
  BuildContext context, {
  required Herd herd,
  required HerdLedger ledger,
  HerdCount? existing,
}) {
  return showFormSheet<void>(
    context,
    title: existing == null ? 'Add a count' : 'Edit count',
    builder: (_) => _CountForm(herd: herd, ledger: ledger, existing: existing),
  );
}

class _CountForm extends StatefulWidget {
  const _CountForm({required this.herd, required this.ledger, this.existing});

  final Herd herd;
  final HerdLedger ledger;
  final HerdCount? existing;

  @override
  State<_CountForm> createState() => _CountFormState();
}

class _CountFormState extends State<_CountForm> {
  late CountKind _kind =
      widget.existing?.kind ??
      (widget.ledger.hasTurnout ? CountKind.tally : CountKind.turnout);
  late DateTime _on = widget.existing?.countedOn ?? DateTime.now();
  late final _adults = TextEditingController(
    text: widget.existing == null ? '' : '${widget.existing!.adults}',
  );
  late final _young = TextEditingController(
    text: widget.existing == null ? '' : '${widget.existing!.young}',
  );
  late final _weight = TextEditingController(
    text: _weightValue == null ? '' : f.quantity(_weightValue!),
  );
  late final _notes = TextEditingController(text: widget.existing?.notes);

  double? get _weightValue => widget.herd.species.hasYoung
      ? widget.existing?.youngAvgWeightLb
      : widget.existing?.adultAvgWeightLb;

  @override
  void dispose() {
    for (final c in [_adults, _young, _weight, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final sp = widget.herd.species;
    final w = parseNumber(_weight.text);
    final c = HerdCount(
      id: widget.existing?.id,
      herdId: widget.herd.id!,
      countedOn: _on,
      kind: _kind,
      adults: int.tryParse(_adults.text.trim()) ?? 0,
      young: sp.hasYoung ? int.tryParse(_young.text.trim()) ?? 0 : 0,
      youngAvgWeightLb: sp.hasYoung ? w : null,
      adultAvgWeightLb: sp.hasYoung ? null : w,
      notes: _notes.text,
    );
    await AppScope.of(context).repository.saveCount(c);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    await AppScope.of(context).repository.deleteCount(widget.existing!.id!);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final sp = widget.herd.species;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<CountKind>(
          initialValue: _kind,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Entry',
            helperText: _kind.help,
          ),
          items: [
            for (final k in CountKind.values)
              DropdownMenuItem(value: k, child: Text(k.label)),
          ],
          onChanged: (k) => setState(() => _kind = k!),
        ),
        const SizedBox(height: 12),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: _on,
              firstDate: DateTime(2000),
              lastDate: DateTime.now().add(const Duration(days: 1)),
            );
            if (d != null) setState(() => _on = d);
          },
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Date',
              suffixIcon: Icon(Icons.event),
            ),
            child: Text(f.date(_on)),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _adults,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: sp.adultLabel),
              ),
            ),
            if (sp.hasYoung) ...[
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _young,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: sp.youngLabel),
                ),
              ),
            ],
          ],
        ),
        if (_kind == CountKind.shipping) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _weight,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText:
                  'Average ${(sp.youngLabel ?? sp.adultLabel).toLowerCase()} weight (lb)',
              helperText: 'From the scale tickets',
            ),
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: _notes,
          decoration: const InputDecoration(
            labelText: 'Notes',
            hintText: 'Who counted, where, brand inspection number…',
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            if (widget.existing != null)
              TextButton.icon(
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete'),
                style: TextButton.styleFrom(foregroundColor: Palette.urgent),
              ),
            const Spacer(),
            FilledButton(onPressed: _save, child: const Text('Save')),
          ],
        ),
      ],
    );
  }
}
