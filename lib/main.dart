import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'data/storage.dart';
import 'data/store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  try {
    final directory = await getApplicationDocumentsDirectory();
    final store = await Store.open(FileStorage(directory));
    runApp(MiPlataApp(store: store));
  } catch (error) {
    runApp(StartupError(error: error));
  }
}
