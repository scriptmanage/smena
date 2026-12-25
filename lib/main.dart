import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'l10n/smena_l10n.dart';
import 'services/alarm_service.dart';
import 'state/smena_store.dart';

export 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initSmenaDateFormatting();

  final store = SmenaStore();
  await store.init();

  try {
    await AlarmService.instance.init();
  } catch (e) {
    debugPrint('AlarmService init skipped: $e');
  }

  runApp(SmenaApp(store: store));
}
