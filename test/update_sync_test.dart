import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mi_plata/data/models.dart';
import 'package:mi_plata/data/storage.dart';
import 'package:mi_plata/data/store.dart';
import 'package:mi_plata/data/update_sync.dart';
import 'package:mi_plata/data/updates.dart';

import 'support.dart';

void main() {
  late DateTime now;
  late Store store;
  late UpdateSync sync;
  var asked = 0;
  var online = true;

  setUp(() {
    now = today;
    store = Store(MemoryStorage(), AppData(), clock: () => now);
    asked = 0;
    online = true;
    sync = UpdateSync(
      store,
      asset: 'MiPlata.apk',
      find: (asset) async {
        asked++;
        if (!online) throw Exception('sin red');
        return Update('v99.0.0', asset);
      },
    );
  });

  Future<void> pass(WidgetTester tester, Duration time) async {
    now = now.add(time);
    await tester.pump(time);
  }

  testWidgets('pregunta al abrir y después cada 7 días', (tester) async {
    await sync.start();
    await tester.pump();
    expect(asked, 1);
    expect(store.settings.updateTag, 'v99.0.0');
    expect(store.settings.updateChecked, today);

    await pass(tester, const Duration(days: 6));
    expect(asked, 1);
    await pass(tester, const Duration(days: 1));
    expect(asked, 2);

    // Al volver a la app, si ya pasó la semana.
    now = now.add(const Duration(days: 8));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(asked, 3);
    sync.stop();
  });

  testWidgets('si se preguntó hace poco, espera lo que falte', (tester) async {
    store.settings.updateChecked = today.subtract(const Duration(days: 5));
    await sync.start();
    await tester.pump();
    expect(asked, 0);
    await pass(tester, const Duration(days: 2));
    expect(asked, 1);
    sync.stop();
  });

  testWidgets('con mala conexión reintenta solo', (tester) async {
    online = false;
    await sync.start();
    await tester.pump();
    expect(asked, 1);
    expect(store.settings.updateChecked, isNull);

    await pass(tester, const Duration(seconds: 30));
    expect(asked, 2);
    await pass(tester, const Duration(minutes: 1));
    expect(asked, 3);
    online = true;
    await pass(tester, const Duration(minutes: 5));
    expect(asked, 4);
    expect(store.settings.updateTag, 'v99.0.0');
    await pass(tester, const Duration(days: 6));
    expect(asked, 4);
    sync.stop();
  });

  testWidgets('lo dejado para después vuelve a los 3 días', (tester) async {
    await sync.start();
    await tester.pump();
    Update? pending() =>
        pendingUpdate(store.settings, now, asset: 'MiPlata.apk');
    expect(pending()?.version, '99.0.0');

    await store.updateSettings(
      (s) => s.updateSnooze = now.add(UpdateSync.snooze),
    );
    await tester.pump();
    expect(pending(), isNull);

    var told = 0;
    store.addListener(() => told++);
    await pass(tester, const Duration(days: 2));
    expect(pending(), isNull);
    expect(told, 0);
    await pass(tester, const Duration(days: 1));
    // La pantalla se entera sola.
    expect(told, greaterThan(0));
    expect(store.settings.updateSnooze, isNull);
    expect(pending()?.url, endsWith('/releases/download/v99.0.0/MiPlata.apk'));
    // No hizo falta volver a preguntar.
    expect(asked, 1);
    sync.stop();
  });

  test('solo avisa si la que se vio es más nueva y el equipo instala', () {
    final settings = Settings(updateTag: 'v1.0.12');
    Update? pending({
      String? asset = 'MiPlata.apk',
      String current = '1.0.11',
    }) => pendingUpdate(settings, today, asset: asset, current: current);
    expect(pending()?.version, '1.0.12');
    expect(pending(current: '1.0.12'), isNull, reason: 'ya se instaló');
    expect(pending(asset: null), isNull, reason: 'en la web no se instala');

    // Va en los ajustes guardados y vuelve igual.
    settings
      ..updateChecked = today
      ..updateSnooze = today.add(const Duration(days: 3));
    final back = Settings.fromJson(settings.toJson());
    expect(back.updateTag, 'v1.0.12');
    expect(back.updateChecked, today);
    expect(back.updateSnooze, settings.updateSnooze);
  });
}
