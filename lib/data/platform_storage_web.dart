import 'package:web/web.dart' show window;

import 'storage.dart';

Future<Storage> createStorage() async => KeyValueStorage(
  (key) => window.localStorage.getItem(key),
  (key, value) => window.localStorage.setItem(key, value),
);
