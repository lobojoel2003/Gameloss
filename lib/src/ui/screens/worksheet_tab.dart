import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../core/format.dart' as f;
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../../domain/rules.dart';
import '../../engine/claim_file.dart';
import '../../engine/worksheet.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// What the claim is worth under the state's price rules.
class WorksheetTab extends StatelessWidget {
  const WorksheetTab({super.key, required this.file});

  final ClaimFile file;

  List<_Suggestion> _suggestions() {
    final loss = file.loss;
    final out = <_Suggestion>[];
    bool hasKind(LineKind k) => file.lines.any((l) => l.kind == k);
    if (loss.kind == LossKind.livestock &&
        loss.headDead > 0 &&
        !hasKind(LineKind.confirmed)) {
      out.add(
        _Suggestion(
          'Add ${f.plural(loss.headDead, loss.livestockClass?.label.toLowerCase() ?? 'animal')} killed',
          WorksheetLine(
            lossId: loss.id!,
            kind: LineKind.confirmed,
            description:
                '${loss.livestockClass?.plural ?? 'Animals'} killed (${loss.finding.label.toLowerCase()})',
            livestockClass: loss.livestockClass,
            quantity: loss.headDead.toDouble(),
            unit: Unit.head,
            unitPrice: 0,
          ),
        ),
      );
    }
    final factor = file.program?.valuation.factorFor(
      loss.cause,
      loss.livestockClass,
    );
    final herd = file.herd;
    if (factor != null && loss.headDead > 0 && !hasKind(LineKind.missing)) {
      final young = loss.livestockClass?.isYoung ?? false;
      final documented = herd == null
          ? 0
          : (young ? herd.excessMissing.young : herd.excessMissing.adults);
      out.add(
        _Suggestion(
          'Add missing ${loss.livestockClass?.plural.toLowerCase() ?? 'animals'} (×${f.quantity(factor.factor)})',
          WorksheetLine(
            lossId: loss.id!,
            kind: LineKind.missing,
            description:
                'Missing ${loss.livestockClass?.plural.toLowerCase() ?? 'animals'}: ${factor.label}',
            livestockClass: loss.livestockClass,
            quantity: documented.toDouble(),
            unit: Unit.head,
            unitPrice: 0,
            factor: factor.factor,
            factorMode: factor.mode,
            basisCount: loss.headDead,
            priceSource: null,
          ),
        ),
      );
    }
    final shortfall = herd?.weightShortfallTotalLb;
    if (herd != null &&
        shortfall != null &&
        shortfall > 0 &&
        !hasKind(LineKind.weightLoss)) {
      out.add(
        _Suggestion(
          'Add reduced weights (${f.quantity(shortfall)} lb)',
          WorksheetLine(
            lossId: loss.id!,
            kind: LineKind.weightLoss,
            description:
                '${herd.weighedHead} head shipped '
                '${f.quantity(herd.weightShortfallPerHeadLb!)} lb under the '
                '${f.quantity(herd.herd.referenceWeightLb!)} lb reference',
            quantity: shortfall,
            unit: Unit.lb,
            unitPrice: 0,
          ),
        ),
      );
    }
    if (loss.kind == LossKind.crop && !hasKind(LineKind.crop)) {
      out.add(
        _Suggestion(
          'Add crop loss',
          WorksheetLine(
            lossId: loss.id!,
            kind: LineKind.crop,
            description: '${loss.cropType ?? 'Crop'} lost',
            quantity: 0,
            unit: Unit.ton,
            unitPrice: 0,
          ),
        ),
      );
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final valuation = file.program?.valuation;
    final result = file.worksheet;
    final suggestions = _suggestions();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        Card(
          color: theme.colorScheme.primary,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Claim value',
                        style: TextStyle(
                          color: theme.colorScheme.onPrimary.withValues(
                            alpha: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        f.money(result.total),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: theme.colorScheme.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.request_quote_outlined,
                  size: 40,
                  color: theme.colorScheme.onPrimary.withValues(alpha: 0.7),
                ),
              ],
            ),
          ),
        ),
        if (valuation != null) ...[
          const SizedBox(height: 12),
          _ValuationCard(valuation: valuation, file: file),
        ],
        for (final w in result.warnings) ...[
          const SizedBox(height: 8),
          Callout(icon: Icons.warning_amber, color: Palette.soon, text: w),
        ],
        if (suggestions.isNotEmpty) ...[
          const SectionHeader('Suggested lines'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in suggestions)
                ActionChip(
                  avatar: const Icon(Icons.add, size: 18),
                  label: Text(s.label),
                  onPressed: () =>
                      showLineSheet(context, file: file, draft: s.line),
                ),
            ],
          ),
        ],
        SectionHeader(
          'Lines',
          trailing: TextButton.icon(
            onPressed: () => showLineSheet(context, file: file),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add line'),
          ),
        ),
        if (result.lines.isEmpty)
          const EmptyState(
            icon: Icons.request_quote_outlined,
            title: 'No lines yet',
            message:
                'Add each animal class, crop or repair with its price and '
                'where the price came from.',
          )
        else
          Card(
            child: Column(
              children: [
                for (final (i, r) in result.lines.indexed) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  _LineTile(result: r, file: file),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _Suggestion {
  const _Suggestion(this.label, this.line);
  final String label;
  final WorksheetLine line;
}

class _ValuationCard extends StatelessWidget {
  const _ValuationCard({required this.valuation, required this.file});

  final ValuationRule valuation;
  final ClaimFile file;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final factor = valuation.factorFor(
      file.loss.cause,
      file.loss.livestockClass,
    );
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        leading: const Icon(Icons.price_check),
        title: Text(
          '${file.program!.agencyShort} price rules',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(valuation.priceDateLabel),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(valuation.livestock),
          const SizedBox(height: 6),
          Text(valuation.youngOfYear),
          if (valuation.capPerHead != null) ...[
            const SizedBox(height: 6),
            Text(
              'Capped at ${f.moneyWhole(valuation.capPerHead!)} per animal.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
          if (file.loss.kind == LossKind.crop) ...[
            const SizedBox(height: 6),
            Text(valuation.crops),
          ],
          if (factor != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  '×${f.quantity(factor.factor)}',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Palette.rust,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    factor.label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(factor.conditions, style: theme.textTheme.bodySmall),
            if (factor.needsVerification)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.fact_check_outlined,
                      size: 16,
                      color: Palette.soon,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'From ${factor.citation}: confirm with your damage '
                        'biologist that it applies to this loss.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Palette.soon,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _LineTile extends StatelessWidget {
  const _LineTile({required this.result, required this.file});

  final LineResult result;
  final ClaimFile file;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = result.line;
    return ListTile(
      onTap: () => showLineSheet(context, file: file, existing: l),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      title: Text(
        l.description,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${f.quantity(result.effectiveQuantity)} ${l.unit.label} × '
            '${f.money(result.effectiveUnitPrice)}'
            '${result.capped ? ' (capped)' : ''}',
          ),
          if (result.explanation != null)
            Text(
              result.explanation!,
              style: theme.textTheme.bodySmall?.copyWith(color: Palette.rust),
            ),
          if (l.priceSource != null)
            Text(
              '${l.priceSource}${l.priceDate == null ? '' : ', ${f.date(l.priceDate!)}'}',
              style: theme.textTheme.bodySmall,
            ),
        ],
      ),
      trailing: Text(
        f.money(result.total),
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Add or edit a worksheet line.
Future<void> showLineSheet(
  BuildContext context, {
  required ClaimFile file,
  WorksheetLine? existing,
  WorksheetLine? draft,
}) {
  return showFormSheet<void>(
    context,
    title: existing == null ? 'Add a line' : 'Edit line',
    builder: (_) => _LineForm(file: file, existing: existing, draft: draft),
  );
}

class _LineForm extends StatefulWidget {
  const _LineForm({required this.file, this.existing, this.draft});

  final ClaimFile file;
  final WorksheetLine? existing;
  final WorksheetLine? draft;

  @override
  State<_LineForm> createState() => _LineFormState();
}

class _LineFormState extends State<_LineForm> {
  late final WorksheetLine? _seed = widget.existing ?? widget.draft;
  late LineKind _kind = _seed?.kind ?? LineKind.confirmed;
  late Unit _unit = _seed?.unit ?? Unit.head;
  late LivestockClass? _class =
      _seed?.livestockClass ?? widget.file.loss.livestockClass;
  late DateTime? _priceDate = _seed?.priceDate;
  late final _description = TextEditingController(text: _seed?.description);
  late final _quantity = TextEditingController(
    text: _seed == null ? '' : f.quantity(_seed.quantity),
  );
  late final _price = TextEditingController(
    text: _seed == null || _seed.unitPrice == 0
        ? ''
        : _seed.unitPrice.toStringAsFixed(2),
  );
  late final _source = TextEditingController(text: _seed?.priceSource);
  late final _factor = TextEditingController(
    text: _seed?.factor == null ? '' : f.quantity(_seed!.factor!),
  );
  late final _basis = TextEditingController(
    text: _seed?.basisCount == null ? '' : '${_seed!.basisCount}',
  );
  late FactorMode _mode = _seed?.factorMode ?? FactorMode.total;
  final _weight = TextEditingController();
  final _cwt = TextEditingController();

  @override
  void dispose() {
    for (final c in [
      _description,
      _quantity,
      _price,
      _source,
      _factor,
      _basis,
      _weight,
      _cwt,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _applyCwt() {
    final w = parseNumber(_weight.text);
    final p = parseNumber(_cwt.text);
    if (w == null || p == null) return;
    setState(() {
      if (_unit == Unit.lb) {
        _price.text = (p / 100).toStringAsFixed(4);
      } else {
        _price.text = WorksheetEngine.valueFromCwt(w, p).toStringAsFixed(2);
      }
      if (_source.text.trim().isEmpty) {
        _source.text = '${f.quantity(w)} lb at ${f.money(p)}/cwt';
      }
    });
  }

  Future<void> _save() async {
    final services = AppScope.of(context);
    final desc = _description.text.trim();
    if (desc.isEmpty) {
      toast(context, 'Describe the line');
      return;
    }
    final line = WorksheetLine(
      id: widget.existing?.id,
      lossId: widget.file.loss.id!,
      kind: _kind,
      description: desc,
      livestockClass: _class,
      quantity: parseNumber(_quantity.text) ?? 0,
      unit: _unit,
      unitPrice: parseNumber(_price.text) ?? 0,
      factor: _kind == LineKind.missing ? parseNumber(_factor.text) : null,
      factorMode: _kind == LineKind.missing ? _mode : null,
      basisCount: _kind == LineKind.missing
          ? int.tryParse(_basis.text.trim())
          : null,
      priceSource: _source.text,
      priceDate: _priceDate,
      sortOrder: widget.existing?.sortOrder ?? widget.file.lines.length,
    );
    await services.repository.saveLine(line);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    await AppScope.of(context).repository.deleteLine(widget.existing!.id!);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final valuation = widget.file.program?.valuation;
    final livestockLine = _unit == Unit.head || _unit == Unit.lb;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<LineKind>(
          initialValue: _kind,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Kind'),
          items: [
            for (final k in LineKind.values)
              DropdownMenuItem(value: k, child: Text(k.label)),
          ],
          onChanged: (k) => setState(() {
            _kind = k!;
            _unit = switch (_kind) {
              LineKind.confirmed ||
              LineKind.missing ||
              LineKind.injured => Unit.head,
              LineKind.weightLoss => Unit.lb,
              LineKind.crop => Unit.ton,
              LineKind.forage => Unit.aum,
              LineKind.veterinary ||
              LineKind.property ||
              LineKind.other => Unit.dollars,
            };
            if (_unit == Unit.dollars && _price.text.isEmpty) {
              _price.text = '1.00';
            }
          }),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _description,
          decoration: const InputDecoration(labelText: 'Description'),
        ),
        if (_kind == LineKind.confirmed ||
            _kind == LineKind.missing ||
            _kind == LineKind.injured) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<LivestockClass>(
            initialValue: _class,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Class'),
            items: [
              for (final c in LivestockClass.values)
                DropdownMenuItem(value: c, child: Text(c.label)),
            ],
            onChanged: (c) => setState(() => _class = c),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _quantity,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: _kind == LineKind.missing
                      ? 'Documented missing'
                      : _unit == Unit.dollars
                      ? 'Amount'
                      : 'Quantity',
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<Unit>(
                initialValue: _unit,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Unit'),
                items: [
                  for (final u in Unit.values)
                    DropdownMenuItem(value: u, child: Text(u.label)),
                ],
                onChanged: (u) => setState(() => _unit = u!),
              ),
            ),
          ],
        ),
        if (_kind == LineKind.missing) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _basis,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Confirmed kills',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _factor,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Multiplier'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<FactorMode>(
            segments: const [
              ButtonSegment(
                value: FactorMode.total,
                label: Text('Includes confirmed'),
              ),
              ButtonSegment(
                value: FactorMode.additional,
                label: Text('On top of confirmed'),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() => _mode = s.first),
          ),
        ],
        if (_unit != Unit.dollars) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Price per ${_unit.label}',
              prefixText: r'$ ',
              helperText: valuation?.capPerHead != null && _unit == Unit.head
                  ? 'Capped at ${f.moneyWhole(valuation!.capPerHead!)} per head'
                  : null,
            ),
          ),
        ] else ...[
          const SizedBox(height: 4),
          Text(
            'For dollar amounts, enter the total as the amount.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (livestockLine) ...[
          const SizedBox(height: 12),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Work out the price from weight and \$/cwt'),
            childrenPadding: const EdgeInsets.only(bottom: 8),
            children: [
              Row(
                children: [
                  if (_unit == Unit.head) ...[
                    Expanded(
                      child: TextField(
                        controller: _weight,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Weight (lb)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: TextField(
                      controller: _cwt,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: r'$ per cwt',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    onPressed: () {
                      if (_unit == Unit.lb && _weight.text.isEmpty) {
                        _weight.text = '1';
                      }
                      _applyCwt();
                    },
                    icon: const Icon(Icons.calculate_outlined),
                  ),
                ],
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: _source,
          decoration: const InputDecoration(
            labelText: 'Price source',
            hintText: 'Sale barn report, invoice or written valuation',
          ),
        ),
        const SizedBox(height: 12),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: _priceDate ?? DateTime.now(),
              firstDate: DateTime(2000),
              lastDate: DateTime.now().add(const Duration(days: 30)),
            );
            if (d != null) setState(() => _priceDate = d);
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: 'Price date',
              helperText: valuation?.priceDateLabel,
              suffixIcon: const Icon(Icons.event),
            ),
            child: Text(_priceDate == null ? 'Not set' : f.date(_priceDate!)),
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
