import 'dart:convert';
import 'dart:io';

import 'models.dart';
import 'storage.dart';

/// Guarda todo en un archivo JSON privado de la app, con escritura atómica y
/// una copia de la versión anterior.
class FileStorage implements Storage {
  FileStorage(this.directory);
  final Directory directory;

  File get _main => File('${directory.path}/mi_plata.json');
  File get _backup => File('${directory.path}/mi_plata.bak.json');
  File get _temp => File('${directory.path}/mi_plata.tmp.json');

  Future<void> _queue = Future.value();

  Future<AppData> _read(File file) async => AppData.fromJson(
    jsonDecode(await file.readAsString()) as Map<String, dynamic>,
  );

  @override
  Future<AppData> load() async {
    Object? error;
    for (final file in [_main, _backup]) {
      if (!await file.exists()) continue;
      try {
        return await _read(file);
      } catch (e) {
        error = e;
      }
    }
    if (error != null) throw CorruptDataException(error);
    return AppData();
  }

  @override
  Future<void> save(AppData data) {
    // Se serializa ahora para capturar el estado actual; las escrituras se
    // encadenan para que nunca se pisen.
    final text = jsonEncode(data.toJson());
    final next = _queue.then((_) => _write(text));
    _queue = next.catchError((_) {});
    return next;
  }

  Future<void> _write(String text) async {
    await _temp.writeAsString(text, flush: true);
    if (await _main.exists()) {
      try {
        await _read(_main);
        await _main.copy(_backup.path);
      } catch (_) {
        // Si el principal está dañado se conserva la copia anterior.
      }
    }
    await _temp.rename(_main.path);
  }
}
