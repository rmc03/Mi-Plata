import 'dart:convert';

import 'models.dart';

abstract class Storage {
  Future<AppData> load();
  Future<void> save(AppData data);
}

/// Los archivos de datos existen pero ninguno se puede leer. No se debe
/// escribir encima de ellos.
class CorruptDataException implements Exception {
  CorruptDataException(this.cause);
  final Object cause;

  @override
  String toString() => 'No se pudieron leer los datos guardados: $cause';
}

class MemoryStorage implements Storage {
  MemoryStorage([this.saved]);
  String? saved;

  @override
  Future<AppData> load() async => saved == null
      ? AppData()
      : AppData.fromJson(jsonDecode(saved!) as Map<String, dynamic>);

  @override
  Future<void> save(AppData data) async => saved = jsonEncode(data.toJson());
}

/// Para el navegador: dos entradas de texto, la actual y la anterior.
class KeyValueStorage implements Storage {
  KeyValueStorage(this.read, this.write);

  final String? Function(String key) read;
  final void Function(String key, String value) write;

  static const mainKey = 'mi_plata';
  static const backupKey = 'mi_plata.bak';

  AppData _parse(String text) =>
      AppData.fromJson(jsonDecode(text) as Map<String, dynamic>);

  @override
  Future<AppData> load() async {
    Object? error;
    for (final key in [mainKey, backupKey]) {
      final text = read(key);
      if (text == null) continue;
      try {
        return _parse(text);
      } catch (e) {
        error = e;
      }
    }
    if (error != null) throw CorruptDataException(error);
    return AppData();
  }

  @override
  Future<void> save(AppData data) async {
    final previous = read(mainKey);
    if (previous != null) {
      try {
        _parse(previous);
        write(backupKey, previous);
      } catch (_) {
        // Se conserva la copia anterior, o no cabe una segunda copia.
      }
    }
    write(mainKey, jsonEncode(data.toJson()));
  }
}
