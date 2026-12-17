import 'package:material_ui/material_ui.dart';

import '../../core/format.dart' as f;
import '../../engine/claim_file.dart';
import '../../engine/deadlines.dart';
import '../screens/loss_detail_screen.dart';
import '../theme.dart';
import 'common.dart';

/// A loss in a list, with its next deadline.
class LossCard extends StatelessWidget {
  const LossCard({super.key, required this.summary});

  final LossSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loss = summary.loss;
    final next = summary.next;
    final missed = summary.deadlines.any(
      (d) => d.state == DeadlineState.missed,
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => LossDetailScreen(lossId: loss.id!),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CauseAvatar(loss.cause),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loss.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${loss.cause.label} · ${loss.stateCode} · found '
                          '${f.dateShort(loss.discoveredAt)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StagePill(summary.stage),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.photo_camera_outlined,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${summary.evidenceCount}',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(width: 14),
                  Icon(
                    Icons.request_quote_outlined,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    summary.paid > 0
                        ? '${f.moneyWhole(summary.paid)} paid'
                        : f.moneyWhole(summary.claimed),
                    style: theme.textTheme.bodySmall,
                  ),
                  const Spacer(),
                  if (missed)
                    const _MissedBadge()
                  else if (next != null)
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              next.rule.title,
                              style: theme.textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          CountdownBadge(next, dense: true),
                        ],
                      ),
                    )
                  else if (summary.program == null)
                    Text(
                      'No rule pack',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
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

class _MissedBadge extends StatelessWidget {
  const _MissedBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Palette.overdue.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Text(
        'Deadline missed',
        style: TextStyle(
          color: Palette.overdue,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}
