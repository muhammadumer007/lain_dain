import 'package:material_ui/material_ui.dart';

import 'screens/app_shell.dart';
import 'services/api_service.dart';
import 'services/shop_prefs.dart';
import 'state/ledger_controller.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await ShopPrefs.load();
  final api = ApiService(baseUrl: prefs.apiBaseUrl);
  final controller = LedgerController(api: api, prefs: prefs);
  controller.initialize();
  runApp(LainDainApp(controller: controller));
}

class LainDainApp extends StatelessWidget {
  const LainDainApp({super.key, required this.controller});

  final LedgerController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lain Dain',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: AppShell(controller: controller),
    );
  }
}
