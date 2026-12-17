import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../core/format.dart' as f;
import '../../domain/enums.dart';
import '../../domain/models.dart';
import '../../engine/claim_file.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Opens the form for adding or editing a timeline event.
Future<void> showEventSheet(
  BuildContext context, {
  required ClaimFile file,
  EventType? initialType,
  String? initialParty,
  LossEvent? existing,
}) {
  return showFormSheet<void>(
    context,
    title: existing == null ? 'Log an event' : 'Edit event',
    builder: (_) => _EventForm(
      file: file,
      initialType: existing?.type ?? initialType ?? EventType.report,
      initialParty: initialParty,
      existing: existing,
    ),
  );
}

class _EventForm extends StatefulWidget {
  const _EventForm({
    required this.file,
    required this.initialType,
    this.initialParty,
    this.existing,
  });

  final ClaimFile file;
  final EventType initialType;
  final String? initialParty;
  final LossEvent? existing;

  @override
  State<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends State<_EventForm> {
  late EventType _type = widget.initialType;
  late DateTime _at = widget.existing?.occurredAt ?? DateTime.now();
  late ContactMethod? _method =
      widget.existing?.method ?? _defaultMethod(_type);
  late String? _outcome = widget.existing?.outcome;
  late final _party = TextEditingController(
    text: widget.existing?.party ?? widget.initialParty,
  );
  late final _reference = TextEditingController(
    text: widget.existing?.reference,
  );
  late final _amount = TextEditingController(
    text: widget.existing?.amount?.toStringAsFixed(2),
  );
  late final _notes = TextEditingController(text: widget.existing?.notes);

  static ContactMethod? _defaultMethod(EventType t) => switch (t) {
    EventType.report || EventType.contact => ContactMethod.phone,
    EventType.investigation => ContactMethod.inPerson,
    EventType.claimSent ||
    EventType.appealSent ||
    EventType.noticeForm => ContactMethod.certifiedMail,
    _ => null,
  };

  @override
  void dispose() {
    _party.dispose();
    _reference.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  String get _partyLabel => switch (_type) {
    EventType.report ||
    EventType.contact ||
    EventType.investigation => 'Who you spoke to',
    EventType.decision || EventType.arbitrationDecision => 'Decided by',
    EventType.payment => 'Paid by',
    _ => 'Sent to',
  };

  String get _referenceLabel => switch (_type) {
    EventType.claimSent ||
    EventType.appealSent ||
    EventType.noticeForm => 'Tracking number',
    EventType.payment => 'Check or transfer number',
    _ => 'Case or reference number',
  };

  Future<void> _save() async {
    final services = AppScope.of(context);
    final event = LossEvent(
      id: widget.existing?.id,
      lossId: widget.file.loss.id!,
      type: _type,
      occurredAt: _at,
      method: _method,
      party: _party.text,
      reference: _reference.text,
      amount: _type.hasAmount ? parseNumber(_amount.text) : null,
      outcome: _outcome,
      notes: _notes.text,
    );
    await services.repository.saveEvent(event);
    if (_type == EventType.investigation && _outcome != null) {
      await services.repository.saveLoss(
        widget.file.loss.copyWith(finding: Finding.fromId(_outcome)),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await confirm(
      context,
      title: 'Delete this event?',
      message: 'It will be removed from the timeline and the deadlines.',
    );
    if (!ok || !mounted) return;
    await AppScope.of(context).repository.deleteEvent(widget.existing!.id!);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<EventType>(
          initialValue: _type,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'What happened'),
          items: [
            for (final t in EventType.values)
              DropdownMenuItem(value: t, child: Text(t.label)),
          ],
          onChanged: (t) => setState(() {
            _type = t!;
            _method = _defaultMethod(_type);
            _outcome = null;
          }),
        ),
        const SizedBox(height: 12),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final d = await pickDateTime(
              context,
              initial: _at,
              first: widget.file.loss.discoveredAt.subtract(
                const Duration(days: 1),
              ),
              last: services.clock().add(const Duration(days: 1)),
            );
            if (d != null) setState(() => _at = d);
          },
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'When',
              suffixIcon: Icon(Icons.event),
            ),
            child: Text(f.dateTime(_at)),
          ),
        ),
        if (_type.isContact || _type.isDelivery) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<ContactMethod>(
            initialValue: _method,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'How'),
            items: [
              for (final m in ContactMethod.values)
                DropdownMenuItem(value: m, child: Text(m.label)),
            ],
            onChanged: (m) => setState(() => _method = m),
          ),
          if (_type.isDelivery && _method != null && !_method!.provesReceipt)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Callout(
                icon: Icons.warning_amber,
                color: Palette.soon,
                text:
                    'This method leaves no proof that the agency received it. '
                    'Mail carriers are not the agency\'s agents: use certified '
                    'mail, a tracked courier or hand delivery.',
              ),
            ),
        ],
        if (_type == EventType.investigation) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _outcome,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Finding'),
            items: [
              for (final fd in Finding.values)
                DropdownMenuItem(value: fd.id, child: Text(fd.label)),
            ],
            onChanged: (v) => setState(() => _outcome = v),
          ),
        ],
        if (_type == EventType.decision ||
            _type == EventType.arbitrationDecision) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _outcome,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Outcome'),
            items: const [
              DropdownMenuItem(
                value: 'approved',
                child: Text('Approved in full'),
              ),
              DropdownMenuItem(
                value: 'partial',
                child: Text('Approved in part'),
              ),
              DropdownMenuItem(value: 'denied', child: Text('Denied')),
            ],
            onChanged: (v) => setState(() => _outcome = v),
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: _party,
          decoration: InputDecoration(labelText: _partyLabel),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _reference,
          decoration: InputDecoration(labelText: _referenceLabel),
        ),
        if (_type.hasAmount) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: _type == EventType.payment
                  ? 'Amount paid'
                  : 'Amount offered',
              prefixText: r'$ ',
            ),
          ),
        ],
        const SizedBox(height: 12),
        TextField(
          controller: _notes,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Notes',
            hintText: 'What was said or agreed',
            alignLabelWithHint: true,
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
