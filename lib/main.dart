import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/cloud_sync.dart';
import 'data/platform_storage.dart';
import 'data/rates_sync.dart';
import 'data/reminders.dart';
import 'data/store.dart';
import 'data/update_sync.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  LicenseRegistry.addLicense(() async* {
    for (final (name, file) in [
      ('Figtree', 'OFL.txt'),
      ('Hugeicons', 'LICENSE-Hugeicons.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        name,
      ], await rootBundle.loadString('assets/fonts/$file'));
    }
  });
  try {
    final store = await Store.open(await createStorage());
    final cloud = CloudSync(store);
    runApp(MiPlataApp(store: store, cloud: cloud));
    cloud.start();
    ReminderSync(store).start();
    RatesSync(store).start();
    UpdateSync(store).start();
  } catch (error) {
    runApp(StartupError(error: error));
  }
}
