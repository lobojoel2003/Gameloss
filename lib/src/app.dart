import 'package:material_ui/material_ui.dart';

import 'app_services.dart';
import 'ui/screens/home_shell.dart';
import 'ui/theme.dart';

class GamelossApp extends StatelessWidget {
  const GamelossApp({super.key, required this.services, this.home});

  final AppServices services;

  /// Overrides the start screen (used by tests and screenshots).
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: services,
      child: MaterialApp(
        title: 'Gameloss',
        debugShowCheckedModeBanner: false,
        theme: gamelossTheme(Brightness.light),
        darkTheme: gamelossTheme(Brightness.dark),
        home: home ?? const HomeShell(),
      ),
    );
  }
}

/// Shown when the database or data folder cannot be opened, instead of a
/// blank window.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gameloss',
      debugShowCheckedModeBanner: false,
      theme: gamelossTheme(Brightness.light),
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 48,
                  color: Palette.urgent,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Gameloss could not open its data',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                SelectableText('$error', textAlign: TextAlign.center),
                const SizedBox(height: 16),
                const Text(
                  'Your existing records are untouched. Check that the '
                  'device has free space, then restart the app.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
