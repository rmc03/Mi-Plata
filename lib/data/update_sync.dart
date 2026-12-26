/// Mira cada semana si hay una versión nueva, mientras la app esté abierta o al
/// volver a ella. Con mala conexión reintenta sola.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';

import 'device.dart';
import 'store.dart';
import 'updates.dart';

class UpdateSync with WidgetsBindingObserver {
  UpdateSync(this.store, {String? asset, this.find = findUpdate})
    : asset = asset ?? Device.updateAsset;

  final Store store;

  /// El instalador de este equipo; null en la web, que se actualiza sola.
  final String? asset;
  final Future<Update?> Function(String asset) find;

  /// Cada cuánto se pregunta.
  static const every = Duration(days: 7);

  /// Lo que tarda en volver el aviso si se deja para después.
  static const snooze = Duration(days: 3);

  /// Lo que se espera tras cada fallo seguido; después, siempre el último.
  static const retries = [
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 15),
    Duration(hours: 1),
  ];

  Timer? _timer;
  DateTime? _snoozed;
  int _failures = 0;
  bool _busy = false;

  Future<void> start() async {
    if (asset == null) return;
    WidgetsBinding.instance.addObserver(this);
    _snoozed = store.settings.updateSnooze;
    store.addListener(_follow);
    await check();
  }

  void stop() {
    _timer?.cancel();
    store.removeListener(_follow);
    WidgetsBinding.instance.removeObserver(this);
  }

  /// Al dejarlo para después, hay que despertar cuando toque.
  void _follow() {
    final until = store.settings.updateSnooze;
    if (until == _snoozed) return;
    _snoozed = until;
    unawaited(check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  /// Pregunta si ya toca, y deja puesto el reloj para la próxima.
  Future<void> check() async {
    if (_busy) return;
    _busy = true;
    _timer?.cancel();
    var wait = every;
    try {
      final until = store.settings.updateSnooze;
      if (until != null && !store.now().isBefore(until)) {
        // Guardar avisa a la pantalla: el texto vuelve a salir.
        await store.updateSettings((s) => s.updateSnooze = null);
      }
      final last = store.settings.updateChecked;
      final since = last == null ? every : store.now().difference(last);
      // Un reloj que se atrasó tampoco deja de preguntar.
      if (since >= every || since.isNegative) {
        try {
          final found = await find(asset!);
          await store.updateSettings((s) {
            s.updateChecked = store.now();
            s.updateTag = found?.tag;
          });
          _failures = 0;
        } catch (_) {
          // Sin conexión o sin GitHub se queda lo último que se supo.
          wait = retries[min(_failures++, retries.length - 1)];
        }
      } else {
        wait = every - since;
      }
    } finally {
      _busy = false;
    }
    final until = store.settings.updateSnooze;
    if (until != null) {
      final left = until.difference(store.now());
      if (left < wait) wait = left;
    }
    _timer = Timer(wait, check);
  }
}
