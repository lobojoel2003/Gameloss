import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_services.dart';
import '../../core/format.dart' as f;
import '../../domain/rules.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Browse the state rule packs.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final rules = AppScope.of(context).rules;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('State rules')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Text(
            'Deadlines and price rules are kept as open data files, one per '
            'state, with a citation and a source link for every rule.',
            style: theme.textTheme.bodyMedium,
          ),
          for (final pack in rules.packs) ...[
            SectionHeader(
              pack.stateName,
              trailing: Text(
                'Reviewed ${f.date(pack.reviewedOn)}',
                style: theme.textTheme.bodySmall,
              ),
            ),
            for (final p in pack.programs)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                    title: Text(
                      '${p.agencyShort}: ${p.name}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(p.summary),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ProgramScreen(program: p),
                      ),
                    ),
                  ),
                ),
              ),
          ],
          const SizedBox(height: 16),
          Callout(
            icon: Icons.add_location_alt_outlined,
            text:
                'Your state missing? Rule packs are plain JSON under '
                'assets/rules/. See CONTRIBUTING.md in the repository to '
                'add one with its citations.',
          ),
        ],
      ),
    );
  }
}

/// One program's deadlines, valuation and sources.
class ProgramScreen extends StatelessWidget {
  const ProgramScreen({super.key, required this.program});

  final Program program;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final v = program.valuation;
    return Scaffold(
      appBar: AppBar(title: Text(program.agencyShort)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Text(
            program.name,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text('${program.agency} · ${program.stateName}'),
          const SizedBox(height: 8),
          Text(program.summary),
          const SizedBox(height: 6),
          Text(program.authority.join(' · '), style: theme.textTheme.bodySmall),
          const SectionHeader('Deadlines'),
          for (final d in program.deadlines)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 54,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              color: d.strict
                                  ? theme.colorScheme.primaryContainer
                                  : theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '${d.days}',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  d.days == 1 ? 'day' : 'days',
                                  style: theme.textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  d.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'after ${d.anchor.label}'
                                  '${d.strict ? '' : ' · best practice'}'
                                  '${d.optional ? ' · if needed' : ''}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(d.action),
                      const SizedBox(height: 6),
                      Text(
                        d.consequence,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: d.strict
                              ? Palette.urgent
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _SourceLink(label: d.citation, url: d.sourceUrl),
                    ],
                  ),
                ),
              ),
            ),
          const SectionHeader('Valuation'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(v.livestock),
                  const SizedBox(height: 6),
                  Text(v.youngOfYear),
                  const SizedBox(height: 6),
                  Text(v.crops),
                  const SizedBox(height: 6),
                  Text(
                    v.priceDateLabel,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (v.capPerHead != null)
                    Text(
                      'Cap: ${f.moneyWhole(v.capPerHead!)} per animal',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                ],
              ),
            ),
          ),
          for (final m in v.missingFactors) ...[
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '×${f.quantity(m.factor)}',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Palette.rust,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            m.label,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(m.conditions),
                    if (m.needsVerification)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Taken from a secondary source: confirm with the agency.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Palette.soon,
                          ),
                        ),
                      ),
                    const SizedBox(height: 4),
                    _SourceLink(label: m.citation, url: m.sourceUrl),
                  ],
                ),
              ),
            ),
          ],
          if (program.notices.isNotEmpty) ...[
            const SectionHeader('Notices'),
            for (final n in program.notices)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color: theme.colorScheme.tertiary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(n)),
                  ],
                ),
              ),
          ],
          const SectionHeader('Sources'),
          for (final s in program.sources)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _SourceLink(label: s.title, url: s.url),
            ),
          const SizedBox(height: 16),
          Text(
            '${program.disclaimer} Reviewed ${f.date(program.reviewedOn)}.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceLink extends StatelessWidget {
  const _SourceLink({required this.label, required this.url});

  final String label;
  final String url;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.tertiary;
    return InkWell(
      onTap: () =>
          launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      child: Row(
        children: [
          Icon(Icons.open_in_new, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
