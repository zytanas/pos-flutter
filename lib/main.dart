import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/screens/app_shell.dart';
import 'package:pos_flutter/services/database_service.dart';
import 'package:pos_flutter/services/settings_service.dart';
import 'package:pos_flutter/theme/app_theme.dart';

// Dart note: `main()` is where every Dart program starts. It is `async` so
// we can `await` the orientation lock before the first screen is drawn.
Future<void> main() async {
  // Needed before calling platform features (like SystemChrome or the
  // database) in main().
  WidgetsFlutterBinding.ensureInitialized();

  // Lock the app to landscape (either way round).
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  // One database service for the whole app. The database file is opened
  // (and created + seeded on first launch) the first time it's used, which
  // here is loading the owner's settings (store name, receipt options).
  final databaseService = DatabaseService();
  final settingsService = SettingsService(databaseService);
  await settingsService.load();

  runApp(
    PosApp(databaseService: databaseService, settingsService: settingsService),
  );
}

class PosApp extends StatelessWidget {
  final DatabaseService databaseService;
  final SettingsService settingsService;

  const PosApp({
    super.key,
    required this.databaseService,
    required this.settingsService,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'POS',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: AppShell(
        databaseService: databaseService,
        settingsService: settingsService,
      ),
    );
  }
}
