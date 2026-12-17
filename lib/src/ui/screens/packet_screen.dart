import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_services.dart';
import '../../core/format.dart' as f;
import '../../domain/evidence_steps.dart';
import '../../domain/models.dart';
import '../../engine/claim_file.dart';
import '../../services/packet_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class _PacketData {
  _PacketData(this.file, this.profile);
  final ClaimFile? file;
  final RanchProfile profile;
}

/// Builds the packet the agency can verify.
class PacketScreen extends StatefulWidget {
  const PacketScreen({super.key, required this.lossId});

  final int lossId;

  @override
  State<PacketScreen> createState() => _PacketScreenState();
}

class _PacketScreenState extends State<PacketScreen> {
  Packet? _packet;
  bool _building = false;
  String? _error;

  Future<void> _build(ClaimFile file, RanchProfile profile) async {
    setState(() {
      _building = true;
      _error = null;
    });
    try {
      final services = AppScope.of(context);
      final packet = await services.packets.build(
        file,
        profile,
        now: services.clock(),
      );
      if (mounted) setState(() => _packet = packet);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _building = false);
    }
  }

  Future<void> _share(File file, String subject) async {
    final box = context.findRenderObject() as RenderBox?;
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: subject,
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      await _openFolder(file);
    }
  }

  Future<void> _openFolder(File file) async {
    final ok = await launchUrl(Uri.file(file.parent.path));
    if (!ok && mounted) toast(context, 'Saved to ${file.path}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Claim packet')),
      body: DataView<_PacketData>(
        load: (s) async => _PacketData(
          await s.claims.load(widget.lossId),
          await s.repository.profile(),
        ),
        builder: (context, data) {
          final file = data.file;
          if (file == null) return const Center(child: Text('Loss not found'));
          return _body(context, file, data.profile);
        },
      ),
    );
  }

  Widget _body(BuildContext context, ClaimFile file, RanchProfile profile) {
    final theme = Theme.of(context);
    final steps = stepsFor(file.loss.kind).where((s) => s.required);
    final missingSteps = steps
        .where((s) => !file.activeEvidence.any((e) => e.step == s.key))
        .toList();
    final checks = <(bool, String, String)>[
      (
        !profile.isEmpty && profile.address != null,
        'Your name and address',
        'Add them in Settings so the packet identifies the claimant.',
      ),
      (
        missingSteps.isEmpty,
        'Key photos',
        missingSteps.isEmpty
            ? '${file.activeEvidence.length} photos, all key steps covered.'
            : 'Missing: ${missingSteps.map((s) => s.title).join(', ')}.',
      ),
      (
        file.isReported,
        'Reported to the agency',
        file.isReported
            ? 'The report is on the timeline.'
            : 'Log your call or notice on the timeline.',
      ),
      (
        file.lines.isNotEmpty,
        'Value worksheet',
        file.lines.isEmpty
            ? 'Add at least one line with a price source.'
            : '${f.plural(file.lines.length, 'line')}, ${f.money(file.claimed)}.',
      ),
      (
        file.worksheet.warnings.isEmpty,
        'Prices documented',
        file.worksheet.warnings.isEmpty
            ? 'Every price has a source and a date.'
            : '${f.plural(file.worksheet.warnings.length, 'warning')} on the worksheet.',
      ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        Text(
          'The packet is a PDF summary plus the original photos, a manifest '
          'and a SHA256SUMS file, zipped together. Anyone can check with '
          'standard tools that no photo was changed since it was taken.',
          style: theme.textTheme.bodyMedium,
        ),
        const SectionHeader('Before you send it'),
        Card(
          child: Column(
            children: [
              for (final c in checks)
                ListTile(
                  leading: Icon(
                    c.$1 ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: c.$1 ? Palette.calm : Palette.soon,
                  ),
                  title: Text(c.$2),
                  subtitle: Text(c.$3),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _building ? null : () => _build(file, profile),
          icon: _building
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.inventory_2_outlined),
          label: Text(_packet == null ? 'Build packet' : 'Build again'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Callout(
            icon: Icons.error_outline,
            color: Palette.urgent,
            text: _error!,
          ),
        ],
        if (_packet != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.verified, color: Palette.calm),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Packet ready · ${_packet!.fileCount} files',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Fingerprint (SHA-256 of manifest.json)',
                    style: theme.textTheme.labelMedium,
                  ),
                  const SizedBox(height: 2),
                  SelectableText(
                    _packet!.manifestSha256,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Write this on your cover letter or read it to the '
                    'agency: it identifies exactly this packet.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => _share(
                          _packet!.zip,
                          'Wildlife damage claim: ${file.loss.title}',
                        ),
                        icon: const Icon(Icons.ios_share),
                        label: const Text('Share ZIP'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _share(
                          _packet!.pdf,
                          'Wildlife damage claim: ${file.loss.title}',
                        ),
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: const Text('Share PDF'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: _packet!.manifestSha256),
                          );
                          toast(context, 'Fingerprint copied');
                        },
                        icon: const Icon(Icons.copy),
                        label: const Text('Copy fingerprint'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Saved in ${_packet!.zip.parent.path}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Callout(
            icon: Icons.local_shipping_outlined,
            color: Palette.soon,
            title: 'Deliver it so you can prove it',
            text:
                'A claim usually counts when the agency receives it, and mail '
                'carriers are not the agency\'s agents. Hand-deliver it or use '
                'a tracked service, then log "Claim sent" and "Claim received" '
                'on the timeline.',
          ),
        ],
      ],
    );
  }
}
