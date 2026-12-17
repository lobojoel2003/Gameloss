import 'package:material_ui/material_ui.dart';

import '../../domain/enums.dart';
import '../../engine/claim_file.dart';
import '../widgets/common.dart';
import '../widgets/loss_card.dart';

enum _Filter { open, paid, all }

class LossesScreen extends StatefulWidget {
  const LossesScreen({super.key});

  @override
  State<LossesScreen> createState() => _LossesScreenState();
}

class _LossesScreenState extends State<LossesScreen> {
  _Filter _filter = _Filter.open;

  bool _keep(LossSummary s) => switch (_filter) {
    _Filter.open => s.isActive,
    _Filter.paid => s.stage == LossStage.paid,
    _Filter.all => true,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Losses')),
      body: DataView<List<LossSummary>>(
        load: (s) => s.claims.summaries(),
        builder: (context, all) {
          final list = all.where(_keep).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final f in _Filter.values)
                    ChoiceChip(
                      label: Text(switch (f) {
                        _Filter.open =>
                          'Open (${all.where((s) => s.isActive).length})',
                        _Filter.paid =>
                          'Paid (${all.where((s) => s.stage == LossStage.paid).length})',
                        _Filter.all => 'All (${all.length})',
                      }),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const EmptyState(
                  icon: Icons.assignment_outlined,
                  title: 'Nothing here',
                  message:
                      'Losses you record appear here with their next '
                      'deadline and where the claim stands.',
                )
              else
                for (final s in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: LossCard(summary: s),
                  ),
            ],
          );
        },
      ),
    );
  }
}
