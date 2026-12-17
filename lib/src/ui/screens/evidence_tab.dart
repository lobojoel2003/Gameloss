import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../app_services.dart';
import '../../core/format.dart' as f;
import '../../domain/evidence_steps.dart';
import '../../domain/models.dart';
import '../../engine/claim_file.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'evidence_viewer.dart';

/// Guided photo steps and the evidence ledger.
class EvidenceTab extends StatefulWidget {
  const EvidenceTab({super.key, required this.file});

  final ClaimFile file;

  @override
  State<EvidenceTab> createState() => _EvidenceTabState();
}

class _EvidenceTabState extends State<EvidenceTab> {
  String? _busyStep;

  Future<void> _capture(EvidenceStep step, {bool fromLibrary = false}) async {
    final services = AppScope.of(context);
    setState(() => _busyStep = step.key);
    try {
      final e = await services.evidence.capture(
        loss: widget.file.loss,
        step: step.key,
        fromLibrary: fromLibrary || !services.evidence.canUseCamera,
      );
      if (!mounted || e == null) return;
      toast(
        context,
        'Photo ${e.seq} saved · SHA-256 ${f.shortHash(e.sha256)}'
        '${e.hasLocation ? '' : ' · no GPS'}',
      );
      if (!widget.file.isReported &&
          widget.file.program != null &&
          e.seq == 1) {
        _promptCall();
      }
    } catch (err) {
      if (mounted) toast(context, 'Could not save the photo: $err');
    } finally {
      if (mounted) setState(() => _busyStep = null);
    }
  }

  void _promptCall() {
    final program = widget.file.program!;
    final report = widget.file.deadlines
        .where((d) => d.rule.strict && d.isActionable)
        .firstOrNull;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.phone_in_talk, color: Palette.rust),
        title: const Text('Call the warden today'),
        content: Text(
          'An investigator has to see the carcass to confirm the kill, and '
          'that evidence is gone within days. ${program.agencyShort} needs a '
          'report${report == null ? '' : ' within ${report.rule.days} days (${report.countdown.toLowerCase()})'}. '
          'Cover the carcass with a tarp and keep taking photos.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Future<void> _verify() async {
    final services = AppScope.of(context);
    final result = await services.evidence.verify(widget.file.evidence);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          result.ok ? Icons.verified : Icons.gpp_bad_outlined,
          color: result.ok ? Palette.calm : Palette.urgent,
          size: 36,
        ),
        title: Text(result.ok ? 'Evidence verified' : 'Problems found'),
        content: Text(
          result.ok
              ? 'All ${result.checked} photos match the hashes taken when '
                    'they were captured, and the ledger chain is unbroken.'
              : result.problems.join('\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final file = widget.file;
    final steps = stepsFor(file.loss.kind);
    final active = file.activeEvidence;
    final requiredSteps = steps.where((s) => s.required).toList();
    final doneRequired = requiredSteps
        .where((s) => active.any((e) => e.step == s.key))
        .length;
    final services = AppScope.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$doneRequired of ${requiredSteps.length} key photos',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      f.plural(active.length, 'photo'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: requiredSteps.isEmpty
                        ? 1
                        : doneRequired / requiredSteps.length,
                    minHeight: 8,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Each photo is stamped with the time and GPS position and '
                  'hashed with SHA-256 the moment it is saved, so anyone can '
                  'check later that it was not altered.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SectionHeader('Photo steps'),
        for (final (i, step) in steps.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _StepCard(
              index: i + 1,
              step: step,
              count: active.where((e) => e.step == step.key).length,
              busy: _busyStep == step.key,
              cameraAvailable: services.evidence.canUseCamera,
              onCamera: () => _capture(step),
              onLibrary: () => _capture(step, fromLibrary: true),
            ),
          ),
        SectionHeader(
          'Evidence ledger',
          trailing: file.evidence.isEmpty
              ? null
              : TextButton.icon(
                  onPressed: _verify,
                  icon: const Icon(Icons.verified_outlined, size: 18),
                  label: const Text('Check integrity'),
                ),
        ),
        if (file.evidence.isEmpty)
          const EmptyState(
            icon: Icons.photo_library_outlined,
            title: 'No photos yet',
            message: 'Work through the steps above, starting with the scene.',
          )
        else
          LayoutBuilder(
            builder: (context, c) {
              final cols = (c.maxWidth / 180).floor().clamp(2, 6);
              return GridView.count(
                crossAxisCount: cols,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.82,
                children: [
                  for (final e in file.evidence.reversed)
                    _EvidenceTile(file: file, evidence: e),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.index,
    required this.step,
    required this.count,
    required this.busy,
    required this.cameraAvailable,
    required this.onCamera,
    required this.onLibrary,
  });

  final int index;
  final EvidenceStep step;
  final int count;
  final bool busy;
  final bool cameraAvailable;
  final VoidCallback onCamera;
  final VoidCallback onLibrary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = count > 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: done
                      ? Palette.calm
                      : theme.colorScheme.surfaceContainerHighest,
                  child: done
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : Text(
                          '$index',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    step.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (step.required && !done)
                  Text(
                    'Key photo',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Palette.rust,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (done)
                  Text(
                    f.plural(count, 'photo'),
                    style: theme.textTheme.labelMedium,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(step.prompt),
            for (final tip in step.tips)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lightbulb_outline,
                      size: 16,
                      color: theme.colorScheme.tertiary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        tip,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (cameraAvailable)
                  FilledButton.icon(
                    onPressed: busy ? null : onCamera,
                    icon: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.photo_camera),
                    label: Text(done ? 'Another' : 'Take photo'),
                  ),
                if (cameraAvailable) const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: busy ? null : onLibrary,
                  icon: busy && !cameraAvailable
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.photo_library_outlined),
                  label: Text(cameraAvailable ? 'Import' : 'Add photo'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EvidenceTile extends StatelessWidget {
  const _EvidenceTile({required this.file, required this.evidence});

  final ClaimFile file;
  final Evidence evidence;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final services = AppScope.of(context);
    final image = services.storage.evidenceFile(evidence.filePath);
    final step = stepByKey(file.loss.kind, evidence.step);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => EvidenceViewer(file: file, evidence: evidence),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  EvidenceImage(file: image, cacheWidth: 360),
                  Positioned(
                    left: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '#${evidence.seq}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                  if (evidence.retracted)
                    Container(
                      color: Colors.black.withValues(alpha: 0.55),
                      alignment: Alignment.center,
                      child: const Text(
                        'Retracted',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    f.dateTime(evidence.capturedAt),
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                  ),
                  Row(
                    children: [
                      Icon(
                        evidence.hasLocation
                            ? Icons.location_on
                            : Icons.location_off,
                        size: 12,
                        color: evidence.hasLocation
                            ? Palette.calm
                            : theme.colorScheme.outline,
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          f.shortHash(evidence.sha256),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                            fontSize: 10,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows a stored photo, or a placeholder when it cannot be read.
class EvidenceImage extends StatelessWidget {
  const EvidenceImage({
    super.key,
    required this.file,
    this.cacheWidth,
    this.fit = BoxFit.cover,
  });

  final File file;
  final int? cacheWidth;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return Image.file(
      file,
      fit: fit,
      cacheWidth: cacheWidth,
      errorBuilder: (context, error, stack) => Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: const Icon(Icons.broken_image_outlined),
      ),
    );
  }
}
