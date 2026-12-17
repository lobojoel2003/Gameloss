import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../core/format.dart' as f;
import '../../domain/evidence_steps.dart';
import '../../domain/models.dart';
import '../../engine/claim_file.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'evidence_tab.dart';

/// Full-size photo with its ledger record.
class EvidenceViewer extends StatelessWidget {
  const EvidenceViewer({super.key, required this.file, required this.evidence});

  final ClaimFile file;
  final Evidence evidence;

  Future<void> _editNote(BuildContext context) async {
    final controller = TextEditingController(text: evidence.note);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Note'),
        content: TextField(
          controller: controller,
          minLines: 2,
          maxLines: 5,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'What this photo shows'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (saved == null || !context.mounted) return;
    await AppScope.of(context).repository
        .updateEvidenceNote(evidence.id!, saved);
    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> _retract(BuildContext context) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Retract this photo?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Photos are never deleted, so the ledger stays verifiable. A '
              'retracted photo is left out of the packet but stays listed '
              'with your reason.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Reason',
                hintText: 'Blurred, wrong animal…',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.urgent),
            onPressed: () => Navigator.pop(
              ctx,
              controller.text.trim().isEmpty ? 'Retracted' : controller.text,
            ),
            child: const Text('Retract'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || !context.mounted) return;
    final services = AppScope.of(context);
    await services.repository.retractEvidence(
      evidence.id!,
      reason,
      services.clock(),
    );
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final step = stepByKey(file.loss.kind, evidence.step);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('#${evidence.seq} · ${step.title}'),
        actions: [
          IconButton(
            tooltip: 'Edit note',
            icon: const Icon(Icons.edit_note),
            onPressed: () => _editNote(context),
          ),
          if (!evidence.retracted)
            IconButton(
              tooltip: 'Retract',
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: () => _retract(context),
            ),
        ],
      ),
      body: ListView(
        children: [
          Container(
            color: Colors.black,
            height: MediaQuery.of(context).size.height * 0.5,
            child: InteractiveViewer(
              maxScale: 6,
              child: EvidenceImage(
                file: services.storage.evidenceFile(evidence.filePath),
                fit: BoxFit.contain,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (evidence.retracted)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Callout(
                      icon: Icons.remove_circle_outline,
                      color: Palette.urgent,
                      title: 'Retracted ${f.dateTime(evidence.retractedAt!)}',
                      text: evidence.retractReason ?? '',
                    ),
                  ),
                if (evidence.note != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      evidence.note!,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                InfoRow(
                  'Taken',
                  f.dateTime(evidence.capturedAt),
                  icon: Icons.schedule,
                ),
                InfoRow(
                  'Position',
                  evidence.hasLocation
                      ? '${f.latLon(evidence.latitude!, evidence.longitude!)}'
                            '${evidence.accuracyM == null ? '' : '  ±${evidence.accuracyM!.round()} m'}'
                            '${evidence.altitudeM == null ? '' : '\n${evidence.altitudeM!.round()} m elevation'}'
                      : 'No GPS fix',
                  icon: Icons.place_outlined,
                ),
                InfoRow(
                  'Source',
                  evidence.source.label,
                  icon: Icons.photo_camera_outlined,
                ),
                InfoRow(
                  'Size',
                  f.fileSize(evidence.sizeBytes),
                  icon: Icons.sd_storage_outlined,
                ),
                const SizedBox(height: 8),
                _HashRow(label: 'Photo SHA-256', value: evidence.sha256),
                _HashRow(label: 'Ledger entry', value: evidence.entryHash),
                _HashRow(label: 'Links to', value: evidence.prevHash),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HashRow extends StatelessWidget {
  const _HashRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        onTap: () {
          Clipboard.setData(ClipboardData(text: value));
          toast(context, '$label copied');
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            SelectableText(
              value,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
