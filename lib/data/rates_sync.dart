/// Trae las tasas al abrir la app y al volver a ella.
library;

import 'package:flutter/widgets.dart';

import 'rates_feed.dart';
import 'store.dart';

class RatesSync with WidgetsBindingObserver {
  RatesSync(this.store);

  final Store store;
  DateTime? _got;
  bool _busy = false;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    final last = _got;
    if (_busy ||
        !store.settings.autoRates ||
        last != null &&
            store.now().difference(last) < const Duration(minutes: 30)) {
      return;
    }
    _busy = true;
    try {
      await store.applyFeed(await fetchRates());
      _got = store.now();
    } on RatesException {
      // Sin conexión o sin servidor se quedan las últimas.
    } finally {
      _busy = false;
    }
  }
}
