import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../core/format.dart' as f;
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../../domain/rules.dart';
import '../../domain/us_states.dart';
import '../widgets/common.dart';
import 'loss_detail_screen.dart';

/// Records a new loss, or edits one.
class LossFormScreen extends StatefulWidget {
  const LossFormScreen({super.key, this.existing});

  final Loss? existing;

  @override
  State<LossFormScreen> createState() => _LossFormScreenState();
}

class _LossFormScreenState extends State<LossFormScreen> {
  final _form = GlobalKey<FormState>();
  late LossKind _kind;
  late Cause _cause;
  String? _state;
  String? _programId;
  late DateTime _discovered;
  DateTime? _lastDamage;
  double? _lat;
  double? _lon;
  int? _herdId;
  LivestockClass? _class;
  bool _locating = false;
  String? _gpsMessage;
  bool _titleEdited = false;
  List<Herd> _herds = const [];

  late final _title = TextEditingController(text: widget.existing?.title);
  late final _locationNote = TextEditingController(
    text: widget.existing?.locationNote,
  );
  late final _dead = TextEditingController(
    text: widget.existing == null ? '1' : '${widget.existing!.headDead}',
  );
  late final _injured = TextEditingController(
    text: widget.existing == null ? '0' : '${widget.existing!.headInjured}',
  );
  late final _crop = TextEditingController(text: widget.existing?.cropType);
  late final _acres = TextEditingController(
    text: widget.existing?.acresAffected == null
        ? ''
        : f.quantity(widget.existing!.acresAffected!),
  );
  late final _description = TextEditingController(
    text: widget.existing?.description,
  );

  bool _initialised = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialised) return;
    _initialised = true;
    final services = AppScope.of(context);
    final e = widget.existing;
    _kind = e?.kind ?? LossKind.livestock;
    _cause = e?.cause ?? Cause.wolf;
    _discovered = e?.discoveredAt ?? services.clock();
    _lastDamage = e?.lastDamageAt;
    _lat = e?.latitude;
    _lon = e?.longitude;
    _herdId = e?.herdId;
    _class = e?.livestockClass ?? LivestockClass.calf;
    _titleEdited = e != null;
    _programId = e?.programId;
    _state = e?.stateCode;
    services.repository.profile().then((p) {
      if (!mounted) return;
      setState(() {
        _state ??=
            p.defaultState ?? services.rules.packs.firstOrNull?.stateCode;
        _syncProgram(services.rules);
      });
    });
    services.repository.herds().then((h) {
      if (mounted) setState(() => _herds = h);
    });
    if (e == null) _captureGps();
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _locationNote,
      _dead,
      _injured,
      _crop,
      _acres,
      _description,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  List<Program> _programs(RuleCatalog rules) =>
      _state == null ? const [] : rules.programsFor(_state!, _cause, _kind);

  void _syncProgram(RuleCatalog rules) {
    final options = _programs(rules);
    if (!options.any((p) => p.id == _programId)) {
      _programId = options.firstOrNull?.id;
    }
    if (!_titleEdited) _title.text = _suggestTitle();
  }

  String _suggestTitle() {
    final where = _locationNote.text.trim();
    final what = switch (_kind) {
      LossKind.livestock =>
        '${_class?.label ?? 'Animal'} ${_cause.isPredator ? 'killed' : 'lost'}',
      LossKind.crop =>
        '${_crop.text.trim().isEmpty ? 'Crop' : _crop.text.trim()} damage',
      LossKind.property => 'Property damage',
    };
    return where.isEmpty ? what : '$what, $where';
  }

  Future<void> _captureGps() async {
    setState(() {
      _locating = true;
      _gpsMessage = null;
    });
    final fix = await AppScope.of(context).location.currentFix();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (fix.ok) {
        _lat = fix.latitude;
        _lon = fix.longitude;
        _gpsMessage = fix.accuracyM == null
            ? null
            : '±${fix.accuracyM!.round()} m${fix.isLastKnown ? ' (last known)' : ''}';
      } else {
        _gpsMessage = fix.error;
      }
    });
  }

  List<Cause> get _causeOptions {
    final predators = Cause.values.where((c) => c.isPredator);
    final others = Cause.values.where((c) => !c.isPredator);
    return _kind == LossKind.livestock
        ? [...predators, ...others]
        : [...others.where((c) => c != Cause.other), ...predators, Cause.other];
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final services = AppScope.of(context);
    final e = widget.existing;
    final loss = Loss(
      id: e?.id,
      title: _title.text.trim(),
      kind: _kind,
      cause: _cause,
      stateCode: _state!,
      programId: _programId,
      discoveredAt: _discovered,
      lastDamageAt: _kind == LossKind.livestock ? null : _lastDamage,
      latitude: _lat,
      longitude: _lon,
      locationNote: _locationNote.text,
      herdId: _kind == LossKind.livestock ? _herdId : null,
      livestockClass: _kind == LossKind.livestock ? _class : null,
      headDead: _kind == LossKind.livestock
          ? int.tryParse(_dead.text.trim()) ?? 0
          : 0,
      headInjured: _kind == LossKind.livestock
          ? int.tryParse(_injured.text.trim()) ?? 0
          : 0,
      cropType: _kind == LossKind.crop ? _crop.text : null,
      acresAffected: _kind == LossKind.crop ? parseNumber(_acres.text) : null,
      description: _description.text,
      finding: e?.finding ?? Finding.pending,
      closed: e?.closed ?? false,
      createdAt: e?.createdAt ?? services.clock(),
    );
    final id = await services.repository.saveLoss(loss);
    if (!mounted) return;
    if (e == null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => LossDetailScreen(lossId: id, initialTab: 1),
        ),
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final rules = services.rules;
    final theme = Theme.of(context);
    final programs = _programs(rules);
    final program = rules.program(_programId);
    final stateCodes = {
      for (final p in rules.packs) p.stateCode,
      ...usStates.keys,
    }.toList();
    final packStates = {for (final p in rules.packs) p.stateCode};

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Record a loss' : 'Edit loss'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          children: [
            SegmentedButton<LossKind>(
              segments: [
                for (final k in LossKind.values)
                  ButtonSegment(
                    value: k,
                    icon: Icon(kindIcon(k)),
                    label: Text(k == LossKind.crop ? 'Crops' : k.label),
                  ),
              ],
              selected: {_kind},
              onSelectionChanged: (s) => setState(() {
                _kind = s.first;
                if (_kind != LossKind.livestock && _cause.isPredator) {
                  _cause = Cause.elk;
                } else if (_kind == LossKind.livestock && !_cause.isPredator) {
                  _cause = Cause.wolf;
                }
                _syncProgram(rules);
              }),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<Cause>(
                    initialValue: _cause,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Caused by'),
                    items: [
                      for (final c in _causeOptions)
                        DropdownMenuItem(value: c, child: Text(c.label)),
                    ],
                    onChanged: (c) => setState(() {
                      _cause = c!;
                      _syncProgram(rules);
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    initialValue: _state,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'State'),
                    validator: (v) => v == null ? 'Pick a state' : null,
                    items: [
                      for (final s in stateCodes)
                        DropdownMenuItem(
                          value: s,
                          child: Text(
                            packStates.contains(s) ? '$s ✓' : s,
                            style: packStates.contains(s)
                                ? const TextStyle(fontWeight: FontWeight.w700)
                                : null,
                          ),
                        ),
                    ],
                    onChanged: (s) => setState(() {
                      _state = s;
                      _syncProgram(rules);
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (programs.length > 1)
              DropdownButtonFormField<String>(
                initialValue: _programId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Program'),
                items: [
                  for (final p in programs)
                    DropdownMenuItem(
                      value: p.id,
                      child: Text('${p.agencyShort}: ${p.name}'),
                    ),
                ],
                onChanged: (v) => setState(() => _programId = v),
              )
            else if (program != null)
              Callout(
                icon: Icons.gavel_outlined,
                title: '${program.agencyShort}: ${program.name}',
                text: [
                  for (final d in program.deadlines.where(
                    (d) => d.strict && !d.optional,
                  ))
                    '${d.title}: ${d.days} days after ${d.anchor.label}',
                ].join('\n'),
              )
            else
              Callout(
                icon: Icons.info_outline,
                color: theme.colorScheme.outline,
                text: _state == null
                    ? 'Pick a state.'
                    : packStates.contains(_state)
                    ? 'No ${usStates[_state] ?? _state} program covers '
                          '${_cause.label.toLowerCase()} damage to '
                          '${_kind.label.toLowerCase()}. You can still keep '
                          'the evidence and timeline.'
                    : 'There is no rule pack for ${usStates[_state] ?? _state} '
                          'yet, so deadlines are not tracked. Evidence, '
                          'timeline and worksheet still work.',
              ),
            const SizedBox(height: 16),
            _DateField(
              label: 'Found on',
              value: _discovered,
              onTap: () async {
                final d = await pickDateTime(
                  context,
                  initial: _discovered,
                  last: services.clock(),
                );
                if (d != null) setState(() => _discovered = d);
              },
            ),
            if (_kind != LossKind.livestock) ...[
              const SizedBox(height: 12),
              _DateField(
                label: 'Last damage found (if it continued)',
                value: _lastDamage,
                onClear: _lastDamage == null
                    ? null
                    : () => setState(() => _lastDamage = null),
                onTap: () async {
                  final d = await pickDateTime(
                    context,
                    initial: _lastDamage ?? services.clock(),
                    first: _discovered,
                    last: services.clock(),
                  );
                  if (d != null) setState(() => _lastDamage = d);
                },
              ),
            ],
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: _locating
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Icon(
                        _lat == null
                            ? Icons.location_searching
                            : Icons.my_location,
                        color: theme.colorScheme.primary,
                      ),
                title: Text(
                  _lat == null
                      ? (_locating ? 'Getting a GPS fix…' : 'No GPS position')
                      : f.latLon(_lat!, _lon!),
                ),
                subtitle: _gpsMessage == null ? null : Text(_gpsMessage!),
                trailing: TextButton(
                  onPressed: _locating ? null : _captureGps,
                  child: Text(_lat == null ? 'Locate' : 'Update'),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _locationNote,
              decoration: const InputDecoration(
                labelText: 'Place',
                hintText: 'Allotment, pasture or field name',
              ),
              onChanged: (_) {
                if (!_titleEdited) {
                  setState(() => _title.text = _suggestTitle());
                }
              },
            ),
            const SizedBox(height: 16),
            if (_kind == LossKind.livestock) ...[
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<LivestockClass>(
                      initialValue: _class,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Animal'),
                      items: [
                        for (final c in LivestockClass.values)
                          DropdownMenuItem(value: c, child: Text(c.label)),
                      ],
                      onChanged: (c) => setState(() {
                        _class = c;
                        if (!_titleEdited) _title.text = _suggestTitle();
                      }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _dead,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Dead'),
                      validator: (v) =>
                          int.tryParse(v ?? '') == null ? 'Number' : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _injured,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Injured'),
                      validator: (v) =>
                          int.tryParse(v ?? '') == null ? 'Number' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                initialValue: _herds.any((h) => h.id == _herdId)
                    ? _herdId
                    : null,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Herd',
                  helperText:
                      'Linking a herd puts its turnout and shipping counts '
                      'behind a missing-animal claim.',
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('None'),
                  ),
                  for (final h in _herds)
                    DropdownMenuItem<int?>(
                      value: h.id,
                      child: Text('${h.name} (${h.seasonYear})'),
                    ),
                ],
                onChanged: (v) => setState(() => _herdId = v),
              ),
            ],
            if (_kind == LossKind.crop) ...[
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _crop,
                      decoration: const InputDecoration(
                        labelText: 'Crop',
                        hintText: 'Alfalfa hay, winter wheat…',
                      ),
                      onChanged: (_) {
                        if (!_titleEdited) {
                          setState(() => _title.text = _suggestTitle());
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _acres,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(labelText: 'Acres'),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Title'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Give it a name' : null,
              onChanged: (_) => _titleEdited = true,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: 'What you found',
                hintText:
                    'Condition of the carcass, how long it had been dead, '
                    'tracks or animals seen, weather…',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _save,
            icon: Icon(
              widget.existing == null
                  ? Icons.photo_camera_outlined
                  : Icons.check,
            ),
            label: Text(
              widget.existing == null
                  ? 'Save and start photos'
                  : 'Save changes',
            ),
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: onClear == null
              ? const Icon(Icons.event)
              : IconButton(icon: const Icon(Icons.clear), onPressed: onClear),
        ),
        child: Text(value == null ? 'Not set' : f.dateTime(value!)),
      ),
    );
  }
}
