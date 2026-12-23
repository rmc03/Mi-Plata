import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'storage.dart';
import 'storage_io.dart';

Future<Storage> createStorage() async {
  // En Windows la carpeta de soporte (AppData); en el móvil, la privada.
  final directory = Platform.isAndroid || Platform.isIOS
      ? await getApplicationDocumentsDirectory()
      : await getApplicationSupportDirectory();
  return FileStorage(directory);
}
