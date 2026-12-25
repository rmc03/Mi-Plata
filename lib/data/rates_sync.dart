/// Mantiene las tasas al día mientras la app esté abierta, también en segundo
/// plano. Con mala conexión reintenta sola.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';

import 'device.dart';
import 'rates_feed.dart';
import 'store.dart';

class RatesSync with WidgetsBindingObserver {
  RatesSync(this.store, {this.fetch = fetchRates});

  final Store store;
  final Future<RateFeed> Function() fetch;

  /// Cada cuánto se vuelven a pedir cuando todo va bien.
  static const every = Duration(hours: 1);

  /// Lo que se espera tras cada fallo seguido; después, siempre el último.
  static const retries = [
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
    Duration(minutes: 10),
    Duration(minutes: 15),
  ];

  Timer? _timer;
  DateTime? _got;
  int _failures = 0;
  bool _busy = false;
  bool? _auto;

  Future<void> start() async {
    WidgetsBinding.instance.addObserver(this);
    await _takeDownloaded();
    store.addListener(_follow);
    _follow();
  }

  void stop() {
    _timer?.cancel();
    store.removeListener(_follow);
    WidgetsBinding.instance.removeObserver(this);
  }

  /// Arranca o para según «Poner solas».
  void _follow() {
    final auto = store.settings.autoRates;
    if (auto == _auto) return;
    _auto = auto;
    unawaited(Device.downloadRates(auto ? ratesSources : null));
    if (auto) {
      refresh();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _resume();
  }

  Future<void> _resume() async {
    await _takeDownloaded();
    final got = _got;
    if (got == null ||
        _failures > 0 ||
        store.now().difference(got) >= const Duration(minutes: 30)) {
      await refresh();
    }
  }

  /// Las que Android haya bajado con la app en segundo plano.
  Future<void> _takeDownloaded() async {
    final text = await Device.downloadedRates();
    if (text == null) return;
    try {
      final feed = RateFeed.tryFromJson(jsonDecode(text));
      if (feed != null) await store.applyFeed(feed);
    } on FormatException {
      // Un archivo a medias se sustituye en la próxima descarga.
    }
  }

  Future<void> refresh() async {
    if (_busy || !store.settings.autoRates) return;
    _busy = true;
    _timer?.cancel();
    var wait = every;
    try {
      await store.applyFeed(await fetch());
      _got = store.now();
      _failures = 0;
    } on RatesException {
      // Sin conexión o sin servidor se quedan las últimas.
      wait = retries[min(_failures++, retries.length - 1)];
    } finally {
      _busy = false;
      // El reloj de la app no se para al dejar de verse.
      if (store.settings.autoRates) _timer = Timer(wait, refresh);
    }
  }
}
