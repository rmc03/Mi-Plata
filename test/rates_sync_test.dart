import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mi_plata/data/device.dart';
import 'package:mi_plata/data/models.dart';
import 'package:mi_plata/data/rates_feed.dart';
import 'package:mi_plata/data/rates_sync.dart';
import 'package:mi_plata/data/storage.dart';
import 'package:mi_plata/data/store.dart';

import 'support.dart';

RateFeed feed(DateTime at, double usd) => RateFeed(
  takenAt: at,
  days: {
    '2026-12-23': {'USD': usd},
  },
);

void main() {
  /// Lo que la app le pide a Android, y lo que este tiene guardado.
  late List<MethodCall> calls;
  String? downloaded;

  void fakeAndroid(WidgetTester tester) {
    calls = [];
    downloaded = null;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      Device.channel,
      (call) async {
        calls.add(call);
        return call.method == 'ratesCached' ? downloaded : null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        Device.channel,
        null,
      ),
    );
  }

  List<Object?> scheduled() => [
    for (final c in calls)
      if (c.method == 'ratesSchedule') c.arguments,
  ];

  testWidgets('con mala conexión reintenta, también en segundo plano', (
    tester,
  ) async {
    fakeAndroid(tester);
    final store = Store(MemoryStorage(), AppData(), clock: () => today);
    var asked = 0, online = false;
    final sync = RatesSync(
      store,
      fetch: () async {
        asked++;
        if (!online) throw const RatesException();
        return feed(today, 985);
      },
    );
    unawaited(sync.start());
    await tester.pump();
    expect(asked, 1);
    expect(scheduled(), [ratesSources]);

    // Cada vez espera más.
    await tester.pump(const Duration(seconds: 30));
    expect(asked, 2);
    await tester.pump(const Duration(seconds: 59));
    expect(asked, 2);
    await tester.pump(const Duration(seconds: 1));
    expect(asked, 3);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    online = true;
    await tester.pump(const Duration(minutes: 2));
    expect(asked, 4);
    expect(store.rateOf('USD'), 985);

    // Ya las tiene: la siguiente, en una hora.
    await tester.pump(const Duration(minutes: 59));
    expect(asked, 4);
    await tester.pump(const Duration(minutes: 1));
    expect(asked, 5);

    // Apagar «Poner solas» lo para todo, aquí y en Android.
    await store.setAutoRates(false);
    await tester.pump(const Duration(hours: 3));
    expect(asked, 5);
    expect(scheduled(), [ratesSources, null]);
    sync.stop();
  });

  testWidgets('al volver toma lo que Android bajó mientras no se veía', (
    tester,
  ) async {
    fakeAndroid(tester);
    final store = Store(MemoryStorage(), AppData(), clock: () => today);
    downloaded = jsonEncode(feed(today, 980).toJson());
    final sync = RatesSync(
      store,
      fetch: () async => throw const RatesException(),
    );
    unawaited(sync.start());
    await tester.pump();
    expect(store.rateOf('USD'), 980);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    downloaded = jsonEncode(
      feed(today.add(const Duration(hours: 2)), 990).toJson(),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    // Aunque en ese momento no haya conexión.
    expect(store.rateOf('USD'), 990);
    sync.stop();
  });
}
