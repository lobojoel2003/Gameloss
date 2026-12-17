import 'package:material_ui/material_ui.dart';

import 'herds_screen.dart';
import 'loss_form_screen.dart';
import 'losses_screen.dart';
import 'rules_screen.dart';
import 'today_screen.dart';

/// Bottom navigation on phones, a rail on tablets and desktops.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _index = widget.initialIndex;

  static const _destinations = [
    (Icons.today_outlined, Icons.today, 'Today'),
    (Icons.assignment_outlined, Icons.assignment, 'Losses'),
    (Icons.format_list_numbered, Icons.format_list_numbered, 'Herds'),
    (Icons.gavel_outlined, Icons.gavel, 'Rules'),
  ];

  void _go(int i) => setState(() => _index = i);

  Widget _body() => switch (_index) {
    0 => TodayScreen(onOpenTab: _go),
    1 => const LossesScreen(),
    2 => const HerdsScreen(),
    _ => const RulesScreen(),
  };

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 760;
    final fab = _index <= 1
        ? FloatingActionButton.extended(
            heroTag: 'new-loss',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const LossFormScreen()),
            ),
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('Record a loss'),
          )
        : null;
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: _go,
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Image.asset(
                  'assets/brand/icon.png',
                  width: 40,
                  height: 40,
                ),
              ),
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: Icon(d.$1),
                    selectedIcon: Icon(d.$2),
                    label: Text(d.$3),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: _body()),
          ],
        ),
        floatingActionButton: fab,
      );
    }
    return Scaffold(
      body: _body(),
      floatingActionButton: fab,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _go,
        destinations: [
          for (final d in _destinations)
            NavigationDestination(
              icon: Icon(d.$1),
              selectedIcon: Icon(d.$2),
              label: d.$3,
            ),
        ],
      ),
    );
  }
}
