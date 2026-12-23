import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/platform_storage.dart';
import 'data/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  try {
    final store = await Store.open(await createStorage());
    runApp(MiPlataApp(store: store));
  } catch (error) {
    runApp(StartupError(error: error));
  }
}
