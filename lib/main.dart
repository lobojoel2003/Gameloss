import 'package:material_ui/material_ui.dart';

import 'src/app.dart';
import 'src/app_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final services = await AppServices.open();
    runApp(GamelossApp(services: services));
  } catch (error, stack) {
    debugPrint('Gameloss could not start: $error\n$stack');
    runApp(StartupErrorApp(error: error));
  }
}
