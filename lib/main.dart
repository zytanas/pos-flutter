import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:pos_flutter/screens/order_screen.dart';
import 'package:pos_flutter/theme/app_theme.dart';

// Dart note: `main()` is where every Dart program starts. It is `async` so
// we can `await` the orientation lock before the first screen is drawn.
Future<void> main() async {
  // Needed before calling platform features (like SystemChrome) in main().
  WidgetsFlutterBinding.ensureInitialized();

  // Lock the app to landscape (either way round).
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  runApp(const PosApp());
}

class PosApp extends StatelessWidget {
  const PosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'POS',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const OrderScreen(),
    );
  }
}
