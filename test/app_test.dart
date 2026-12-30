import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mi_plata/app.dart';
import 'package:mi_plata/util/app_icons.dart';
import 'package:mi_plata/data/device.dart';
import 'package:mi_plata/screens/accounts.dart';
import 'package:mi_plata/screens/install_guide.dart';
import 'package:mi_plata/screens/rates.dart';
import 'package:mi_plata/theme.dart';
import 'package:mi_plata/util/format.dart';
import 'package:mi_plata/util/author.dart';
import 'package:provider/provider.dart';
import 'package:mi_plata/data/models.dart';
import 'package:mi_plata/data/mood.dart';
import 'package:mi_plata/data/planning.dart';
import 'package:mi_plata/data/rates_feed.dart';
import 'package:mi_plata/data/store.dart';
import 'package:mi_plata/widgets/cheque.dart';
import 'package:mi_plata/widgets/common.dart';
import 'package:mi_plata/widgets/money_selector.dart';
import 'package:mi_plata/widgets/motion.dart';
import 'package:mi_plata/widgets/nav_bar.dart';
import 'package:mi_plata/util/haptics.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'package:mi_plata/widgets/selection.dart';

import 'support.dart';

/// Desplaza las listas hasta que el elemento exista.
Future<void> reveal(WidgetTester tester, Finder finder) async {
  for (final delta in [const Offset(0, 250), const Offset(0, -150)]) {
    for (var i = 0; i < 20 && finder.evaluate().isEmpty; i++) {
      final lists = find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .hitTestable();
      if (lists.evaluate().isEmpty) return;
      await tester.drag(lists.first, delta);
      await tester.pumpAndSettle();
    }
  }
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await reveal(tester, finder);
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

/// Abre los tres puntos del Resumen y elige una acción.
Future<void> action(WidgetTester tester, String label) async {
  await tap(tester, find.byTooltip('Más acciones'));
  await tap(tester, find.text(label));
}

/// Desde el Resumen: con varias billeteras, un toque se queda con una y
/// «Movimientos» la abre.
Future<void> openAccount(WidgetTester tester, String name) async {
  await tap(tester, find.text(name));
  if (find.byType(AccountScreen).evaluate().isEmpty) {
    await tap(tester, find.widgetWithText(OutlinedButton, 'Movimientos'));
  }
}

/// Una opción del selector de dinero del Resumen.
Finder pick(String label) =>
    find.descendant(of: find.byType(MoneySelector), matching: find.text(label));

Finder nav(String label) =>
    find.descendant(of: find.byType(AppNavBar), matching: find.text(label));

Finder get add => find.byTooltip('Anotar movimiento');

/// La flecha de una tasa, por lo que le dice a quien no la ve.
Finder moved(String label) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == label,
);

void main() {
  setUpAll(setUpFonts);
  // Un toque que no llega a su destino es un fallo.
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('primer uso, anotar un gasto y ver el saldo', (tester) async {
    usePhone(tester);
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      Device.channel,
      (call) async {
        calls.add(call.method);
        return call.method == 'request' ? true : null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        Device.channel,
        null,
      ),
    );
    final store = emptyStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    await tap(tester, find.text('Comenzar'));
    await tester.enterText(find.byType(TextField).at(1), '5000');
    await tap(tester, find.text('Continuar'));
    await tester.enterText(find.byType(TextField).first, '968');
    await tap(tester, find.text('Continuar'));
    expect(find.text('Activa las notificaciones'), findsOneWidget);
    await tap(tester, find.text('Activar'));

    expect(calls, contains('request'));
    expect(store.settings.askedNotifications, true);
    expect(store.settings.onboarded, true);
    // 5,000 CUP: la cara de «regular».
    expect(find.byIcon(AppIcons.faceNeutral), findsOneWidget);
    expect(store.accounts.length, 2);
    expect(store.rateOf('USD'), 968);
    expect(find.text('5,000 CUP'), findsWidgets);

    await tap(tester, add);
    // El monto se escribe con el teclado del propio teléfono.
    expect(tester.testTextInput.isVisible, true);
    await tester.enterText(find.byKey(const Key('amount')), '750');
    await tester.pumpAndSettle();
    await tap(tester, find.textContaining('Guardar'));
    expect(find.text('Elige una categoría'), findsOneWidget);
    await tap(tester, find.text('Categoría'));
    await tap(tester, find.text('Agro'));
    await tap(tester, find.textContaining('Guardar'));

    expect(store.data.txs.single.amount, 75000);
    expect(find.text('4,250 CUP'), findsWidgets);
    await reveal(tester, find.text('−750 CUP'));
    expect(find.text('−750 CUP'), findsOneWidget);
  });

  testWidgets('seleccionar con pulsación larga, borrar y deshacer', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    final total = store.data.txs.length;
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    await tap(tester, nav('Movimientos'));

    final tiles = find.byType(TxTile);
    await tester.longPress(tiles.first);
    await tester.pumpAndSettle();
    expect(find.byType(SelectionBar), findsOneWidget);
    expect(find.byType(AppNavBar), findsNothing);
    await tester.tap(tiles.at(1));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(SelectionBar), matching: find.text('2')),
      findsOneWidget,
    );

    // Atrás suelta la selección sin salir de la pantalla.
    await back(tester);
    expect(find.byType(SelectionBar), findsNothing);
    expect(find.byType(AppNavBar), findsOneWidget);

    await tester.longPress(tiles.first);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Todos').last);
    await tap(tester, find.widgetWithText(TextButton, 'Borrar'));
    await tap(tester, find.widgetWithText(FilledButton, 'Borrar'));
    final left = store.data.txs.length;
    expect(left, lessThan(total));
    expect(find.byType(SelectionBar), findsNothing);
    await tap(tester, find.text('Deshacer'));
    expect(store.data.txs.length, total);
  });

  testWidgets('el menú de billeteras filtra los movimientos', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    await tap(tester, nav('Movimientos'));
    final all = tester.widgetList(find.byType(TxTile)).length;

    await tap(tester, find.byTooltip('Filtrar por billetera'));
    expect(find.text('Todas'), findsOneWidget);
    // Atrás cierra el menú sin cambiar nada.
    await back(tester);
    expect(find.text('Todas'), findsNothing);
    expect(tester.widgetList(find.byType(TxTile)).length, all);

    await tap(tester, find.byTooltip('Filtrar por billetera'));
    await tap(tester, find.text('Tarjeta CUP').last);
    final shown = tester.widgetList<TxTile>(find.byType(TxTile)).toList();
    expect(shown, isNotEmpty);
    for (final tile in shown) {
      expect([tile.tx.accountId, tile.tx.toAccountId], contains('card'));
    }
  });

  testWidgets('crear una categoría desde el selector al anotar', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    await tap(tester, add);
    await tap(tester, find.text('Categoría'));
    await tap(tester, find.text('Nueva'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Nombre'),
      'Panadería',
    );
    await tap(tester, find.text('Comida').last);
    await tap(tester, find.byKey(const ValueKey('icono-bread')));
    await tap(tester, find.widgetWithText(FilledButton, 'Guardar'));

    final made = store.data.categories.singleWhere(
      (c) => c.name == 'Panadería',
    );
    expect(made.icon, 'bread');
    // Queda elegida en el movimiento que se estaba anotando.
    expect(find.text('Panadería'), findsOneWidget);
  });

  testWidgets('cambiar dólares a pesos', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    final usd = store.balanceOf('usd'), cash = store.balanceOf('cash');
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    await action(tester, 'Cambiar');
    await tester.enterText(find.byKey(const Key('amount')), '10');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Sale de'));
    await tap(tester, find.widgetWithText(ListTile, 'Efectivo USD'));
    await tap(tester, find.text('Llega a'));
    await tap(tester, find.widgetWithText(ListTile, 'Efectivo CUP'));
    await tester.enterText(
      find.descendant(
        of: find.widgetWithText(FieldRow, 'Monto que llega'),
        matching: find.byType(TextField),
      ),
      '9700',
    );
    await tester.pumpAndSettle();
    expect(find.text('Cambio a 970 CUP por 1 USD'), findsOneWidget);
    await tap(tester, find.textContaining('Guardar'));

    expect(store.balanceOf('usd'), usd - 1000);
    expect(store.balanceOf('cash'), cash + 970000);
    final saved = store.data.txs.firstWhere((t) => t.amount == 1000);
    expect(saved.type, TxType.transfer);
  });

  testWidgets('editar, borrar y deshacer', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    final count = store.data.txs.length;

    await tap(tester, nav('Movimientos'));
    await tester.enterText(find.byType(TextField).first, 'frijol');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Agro'));
    expect(find.text('Editar'), findsOneWidget);
    await tap(tester, find.byTooltip('Eliminar'));
    expect(store.data.txs.length, count - 1);
    await tap(tester, find.text('Deshacer'));
    expect(store.data.txs.length, count);
  });

  for (final theme in ['light', 'dark']) {
    testWidgets('todas las pantallas caben en un teléfono pequeño ($theme)', (
      tester,
    ) async {
      usePhone(tester, size: const Size(320, 600));
      final store = await demoStore();
      await store.updateSettings((s) {
        s.theme = theme;
        // Con las tasas desplegadas, que es cuando más ocupa.
        s.ratesOpen = true;
        s.displayCurrency = 'USD';
      });
      await tester.pumpWidget(MiPlataApp(store: store));
      await tester.pumpAndSettle();

      Future<void> scrollAll() async {
        for (var i = 0; i < 6; i++) {
          final list = find.byType(Scrollable).hitTestable();
          if (list.evaluate().isEmpty) return;
          await tester.drag(list.first, const Offset(0, -400));
          await tester.pumpAndSettle();
        }
      }

      await scrollAll();
      for (var i = 0; i < 6; i++) {
        final list = find.byType(Scrollable).hitTestable().first;
        await tester.drag(list, const Offset(0, 400));
        await tester.pumpAndSettle();
      }
      for (final option in ['CUP', 'Transferencia', 'Efectivo', 'TODO']) {
        await tap(tester, pick(option));
      }
      await tap(tester, find.byTooltip('Más acciones'));
      await back(tester);
      for (final tab in ['Movimientos', 'Informes']) {
        await tap(tester, nav(tab));
        await scrollAll();
      }
      await tap(tester, find.text('Proyección'));
      await scrollAll();
      await tap(tester, nav('Más'));
      for (final entry in [
        '¿Me da?',
        'Reparto',
        'Presupuestos',
        'Metas de ahorro',
        'Deudas',
        'Pagos fijos',
        'Billeteras',
        'Categorías',
        'Tasas de cambio',
        'Convertidor',
        'Contador de efectivo',
        'Respaldo y exportar',
        'Ajustes',
      ]) {
        await tap(tester, find.text(entry));
        await scrollAll();
        await back(tester);
      }

      // Formularios y detalles.
      Future<void> open(String screen, List<Finder> steps) async {
        await tap(tester, find.text(screen));
        for (final step in steps) {
          await tap(tester, step);
          await scrollAll();
          await back(tester);
        }
        await back(tester);
      }

      final fab = find.byType(FloatingActionButton);
      await open('Presupuestos', [fab, find.text('Transporte')]);
      await open('Metas de ahorro', [fab, find.text('Panel solar y batería')]);
      await open('Deudas', [fab, find.text('Yusniel')]);
      await open('Pagos fijos', [
        fab,
        find.text('Internet Nauta Hogar'),
        find.text('Ya pagué'),
      ]);
      await open('Billeteras', [fab, find.text('Efectivo CUP')]);
      await open('Categorías', [fab, find.text('Comida')]);
    });
  }

  testWidgets('las tasas de elTOQUE se traen y dicen si subieron', (
    tester,
  ) async {
    usePhone(tester);
    final store = emptyStore();
    await store.setRate('CAD', 600);
    var online = false;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: buildTheme(Brightness.dark),
          home: RatesScreen(
            fetch: () async {
              if (!online) throw const RatesException('sin_clave');
              return RateFeed(
                takenAt: today,
                days: {
                  '2026-12-22': {'USD': 980, 'EUR': 1050, 'USDT': 990},
                  '2026-12-23': {'USD': 985, 'EUR': 1040, 'USDT': 990},
                },
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Sin datos se buscan al entrar, y se dice por qué no llegan.
    expect(find.textContaining('todavía no tiene la clave'), findsOneWidget);
    expect(find.text('Aún sin datos de elTOQUE'), findsOneWidget);

    online = true;
    await tap(tester, find.text('Actualizar'));
    expect(find.textContaining('Actualizado hoy'), findsOneWidget);
    expect(moved('subió 5'), findsOneWidget);
    expect(moved('bajó 10'), findsOneWidget);
    expect(find.text('= igual'), findsOneWidget);
    expect(find.text('985 CUP'), findsOneWidget);
    expect(store.rateOf('CAD'), 600);

    // Las que pone elTOQUE no se escriben a mano.
    await tap(tester, find.text('985 CUP'));
    expect(find.byType(ChequeDialog), findsNothing);
    expect(find.textContaining('La pone elTOQUE'), findsOneWidget);

    await tap(tester, find.text('Poner solas las de elTOQUE'));
    expect(store.settings.autoRates, false);
    expect(moved('subió 5'), findsNothing);
    await tap(tester, find.text('985 CUP'));
    expect(find.byType(ChequeDialog), findsOneWidget);
  });

  testWidgets('el Resumen dice a cómo está cada moneda y se despliega', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    await store.applyFeed(
      RateFeed(
        takenAt: today,
        days: {
          '2026-12-22': {'USD': 980, 'EUR': 1050, 'USDT': 990},
          '2026-12-23': {'USD': 985, 'EUR': 1040, 'USDT': 990},
        },
      ),
    );
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    // Plegado: debajo del total, cuánto es en la primera moneda y a cómo.
    expect(find.textContaining('USD · a 985'), findsOneWidget);
    expect(moved('subió'), findsOneWidget);
    expect(find.text('Ver todas'), findsNothing);
    // La que no tiene billetera no sale en el selector.
    expect(pick('EUR'), findsNothing);

    // Un toque pasa a la siguiente moneda, y la app se acuerda.
    await tap(tester, find.textContaining('USD · a 985'));
    expect(store.settings.displayCurrency, 'EUR');
    expect(find.textContaining('EUR · a 1,040'), findsOneWidget);
    expect(moved('bajó'), findsOneWidget);

    // Elegir una moneda pone el total en ella. De camino no se ven cantidades
    // falsas, como el total en CUP contando hacia abajo en USD.
    await tester.tap(pick('USD'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.textContaining(RegExp(r'\d,\d{3}(\.\d+)? USD$')), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('En USD'), findsOneWidget);
    expect(find.textContaining('CUP · a 985'), findsOneWidget);

    // La flecha despliega todas, y la app se acuerda.
    await tap(tester, find.byTooltip('Ver las tasas'));
    expect(store.settings.ratesOpen, true);
    expect(moved('subió 5'), findsOneWidget);
    expect(moved('bajó 10'), findsOneWidget);
    expect(moved('igual que ayer'), findsOneWidget);
    expect(find.textContaining('elTOQUE, hoy'), findsOneWidget);
    await tap(tester, find.text('Ver todas'));
    expect(find.byType(RatesScreen), findsOneWidget);
    await back(tester);

    // Se recoge poco a poco, no de golpe.
    await tester.ensureVisible(find.byTooltip('Ocultar las tasas'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ocultar las tasas'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Ver todas'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Ver todas'), findsNothing);
    expect(store.settings.ratesOpen, false);
  });

  testWidgets('el Resumen filtra por moneda y por forma de tenerlo', (
    tester,
  ) async {
    usePhone(tester, size: const Size(400, 1400));
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    double height() => tester.getSize(find.byType(MoneySelector)).height;
    String cup(String id) => money(store.balanceOf(id), 'CUP');

    expect(find.text('Dinero total'), findsOneWidget);
    expect(find.text('Ajustar saldo'), findsNothing);
    expect(pick('Efectivo'), findsNothing);

    // En CUP se despliega la segunda fila, poco a poco.
    final closed = height();
    await tester.tap(pick('CUP'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final half = height();
    await tester.pumpAndSettle();
    expect(half, greaterThan(closed));
    expect(half, lessThan(height()));
    expect(find.text('En CUP'), findsOneWidget);
    expect(find.text('Efectivo USD'), findsNothing);

    // Con una sola tarjeta, sus atajos salen solos.
    await tap(tester, pick('Transferencia'));
    expect(find.text('Por transferencia (CUP)'), findsOneWidget);
    expect(find.text(cup('card')), findsWidgets);
    expect(find.text('Ajustar saldo'), findsOneWidget);
    await tap(tester, pick('Efectivo'));
    expect(find.text('En efectivo CUP'), findsOneWidget);

    // En USD solo hay efectivo: la segunda fila se recoge.
    await tester.tap(pick('USD'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(height(), greaterThan(closed));
    await tester.pumpAndSettle();
    expect(height(), closed);
    expect(pick('Efectivo'), findsNothing);

    // En todo, tocar una billetera se queda con ella; después se abre.
    await tap(tester, pick('TODO'));
    await tap(tester, find.text('Efectivo CUP'));
    expect(find.byType(AccountScreen), findsNothing);
    expect(find.text('Ajustar saldo'), findsOneWidget);
    expect(find.text('Movimientos aquí'), findsOneWidget);
    await tap(tester, find.widgetWithText(OutlinedButton, 'Movimientos'));
    expect(find.byType(AccountScreen), findsOneWidget);
  });

  testWidgets('cada moneda es un billete con lo que hay en ella', (
    tester,
  ) async {
    usePhone(tester, size: const Size(400, 1400));
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    // Los billetes no llevan iconos: se distinguen por el color del borde.
    Finder icons([IconData? data]) => find.descendant(
      of: find.byType(MoneySelector),
      matching: data == null ? find.byType(Icon) : find.byIcon(data),
    );
    expect(icons(), findsNothing);
    expect(pick(number(store.balanceOf('usd'))), findsOneWidget);

    // Otro toque en la forma elegida vuelve a enseñar toda la moneda.
    await tap(tester, pick('CUP'));
    // Debajo, las formas sí llevan el suyo.
    expect(icons(AppIcons.banknote), findsOneWidget);
    expect(icons(AppIcons.creditCard), findsOneWidget);
    await tap(tester, pick('Efectivo'));
    expect(find.text('En efectivo CUP'), findsOneWidget);
    await tap(tester, pick('Efectivo'));
    expect(find.text('En CUP'), findsOneWidget);

    // Con las cifras ocultas, los billetes tampoco las dicen.
    await tap(tester, find.byTooltip('Ocultar cantidades'));
    expect(pick(number(store.balanceOf('usd'))), findsNothing);
    expect(pick('••••'), findsWidgets);
  });

  testWidgets('el saldo del móvil es otro billete, con la tasa que pongas', (
    tester,
  ) async {
    usePhone(tester, size: const Size(400, 1400));
    final store = await demoStore();
    await store.saveAccount(
      account(
        'movil',
        'Mi móvil',
        'Saldo',
        initial: 50000,
        kind: AccountKind.mobile,
      ),
    );
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    // Sin ponerle tasa, vale lo que un CUP.
    final antes = store.netWorth('CUP')!;

    await tap(tester, pick('SALDO'));
    expect(find.text('En saldo móvil'), findsOneWidget);
    // Es una sola cosa: no hay formas debajo.
    expect(pick('Efectivo'), findsNothing);

    // Se cambia tocando la línea de debajo del total.
    await tap(tester, find.byTooltip('Cambiar la tasa'));
    expect(find.text('1 Saldo equivale a'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '0.8');
    await tester.pumpAndSettle();
    // Antes de guardar dice en qué se queda lo que hay.
    expect(find.text('Tus 500 Saldo = 400 CUP'), findsOneWidget);
    await tap(tester, find.widgetWithText(FilledButton, 'Guardar'));
    expect(store.rateOf('Saldo'), 0.8);
    expect(store.netWorth('CUP'), antes - 10000);
  });

  testWidgets('una billetera de saldo móvil se guarda en Saldo', (
    tester,
  ) async {
    usePhone(tester, size: const Size(400, 1400));
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    await tap(tester, nav('Más'));
    await tap(tester, find.text('Billeteras'));
    await tap(tester, find.byType(FloatingActionButton));
    await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Cubacel');
    // Con «Saldo móvil» no se pregunta la moneda; con otra forma no se ofrece.
    expect(find.widgetWithText(ChoiceChip, 'Saldo'), findsNothing);
    await tap(tester, find.widgetWithText(ChoiceChip, 'Saldo móvil'));
    expect(find.widgetWithText(ChoiceChip, 'CUP'), findsNothing);
    await tap(tester, find.text('Guardar'));

    final saved = store.accounts.singleWhere((a) => a.name == 'Cubacel');
    expect((saved.kind, saved.currency), (AccountKind.mobile, 'Saldo'));
  });

  testWidgets('la fecha, el ojo y los tres puntos van a la misma distancia', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    final month = tester.getRect(find.text(monthName(today)));
    final eye = tester.getRect(find.byIcon(AppIcons.eye));
    // Los puntos miden 4 de ancho, centrados en su botón.
    final dots = tester.getCenter(find.byTooltip('Más acciones')).dx - 2;
    expect(eye.left - month.right, closeTo(dots - eye.right, 0.5));
  });

  testWidgets('«Dónde está» se pliega con su flecha y se recuerda', (
    tester,
  ) async {
    usePhone(tester, size: const Size(400, 1400));
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    double height() => tester.getSize(find.byType(Fold)).height;
    final open = height();
    expect(find.text('4 billeteras'), findsNothing);

    await tester.tap(find.byTooltip('Contraer'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(height(), greaterThan(0));
    expect(height(), lessThan(open));
    await tester.pumpAndSettle();
    expect(height(), 0);
    expect(find.text('Efectivo USD'), findsNothing);
    expect(find.text('4 billeteras'), findsOneWidget);
    expect(store.settings.whereOpen, false);
    expect(Settings.fromJson(store.settings.toJson()).whereOpen, false);

    // Plegada, los billetes siguen filtrando.
    await tap(tester, pick('CUP'));
    expect(find.text('2 billeteras'), findsOneWidget);

    await tap(tester, find.text('Dónde está'));
    expect(store.settings.whereOpen, true);
    expect(find.text('Efectivo CUP'), findsOneWidget);
    expect(find.text('2 billeteras'), findsNothing);
  });

  testWidgets('el Resumen se abre con el filtro en que se dejó', (
    tester,
  ) async {
    usePhone(tester, size: const Size(400, 1400));
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    await tap(tester, pick('CUP'));
    await tap(tester, pick('Transferencia'));

    // Lo guardado basta para volver al mismo sitio.
    final saved = Settings.fromJson(store.settings.toJson());
    expect(saved.filterCurrency, 'CUP');
    expect(saved.filterKind, 'transfer');

    // La app se cierra y se vuelve a abrir.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Por transferencia (CUP)'), findsOneWidget);

    // Si ya no queda ninguna billetera así, se suelta esa parte.
    await store.updateSettings((s) => s.filterKind = 'wallet');
    await tester.pumpAndSettle();
    expect(find.text('En CUP'), findsOneWidget);
    await tap(tester, pick('TODO'));
    expect(store.settings.filterCurrency, isNull);
    expect(find.text('Dinero total'), findsOneWidget);
  });

  testWidgets('las acciones van tras los tres puntos', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    // La Clásica no lleva el icono de las otras tarjetas.
    expect(find.byIcon(AppIcons.cardStar), findsOneWidget);
    const labels = ['Cambiar', 'Convertir', 'Contar', '¿Me da?'];
    for (final label in labels) {
      expect(find.text(label), findsNothing);
    }
    await tap(tester, find.byTooltip('Más acciones'));
    for (final label in labels) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tapAt(const Offset(20, 500));
    await tester.pumpAndSettle();
    expect(find.text('Convertir'), findsNothing);
  });

  testWidgets('lo que aparece y desaparece lo hace poco a poco', (
    tester,
  ) async {
    Future<void> show(bool visible) => tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: Reveal(visible: visible, child: const SizedBox(height: 100)),
        ),
      ),
    );
    double height() => tester.getSize(find.byType(Reveal)).height;
    await show(false);
    for (final visible in [true, false]) {
      await show(visible);
      await tester.pump(const Duration(milliseconds: 110));
      expect(height(), greaterThan(0));
      expect(height(), lessThan(100));
      await tester.pumpAndSettle();
      expect(height(), visible ? 100 : 0);
    }
  });

  testWidgets('con letra grande no se desborda nada', (tester) async {
    usePhone(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final store = await demoStore();
    await store.updateSettings((v) {
      v.ratesOpen = true;
      v.displayCurrency = 'USD';
    });
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    await tap(tester, pick('CUP'));
    await tap(tester, pick('Transferencia'));
    await action(tester, 'Cambiar');
    await back(tester);
    await tap(tester, add);
    await back(tester);
    for (final tab in ['Movimientos', 'Informes', 'Más']) {
      await tap(tester, nav(tab));
    }
    for (final entry in [
      '¿Me da?',
      'Reparto',
      'Presupuestos',
      'Metas de ahorro',
      'Deudas',
      'Pagos fijos',
      'Billeteras',
      'Convertidor',
      'Contador de efectivo',
      'Ajustes',
    ]) {
      await tap(tester, find.text(entry));
      await back(tester);
    }
  });

  testWidgets('borrar todo vuelve al inicio', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    await tap(tester, nav('Más'));
    await tap(tester, find.text('Ajustes'));
    await tap(tester, find.text('Borrar todos los datos'));
    await tap(tester, find.text('Borrar todo'));

    expect(store.data.txs, isEmpty);
    expect(find.text('Comenzar'), findsOneWidget);
  });

  testWidgets('editar una transferencia no inventa comisiones', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await store.saveTx(
      tx(
        TxType.transfer,
        100000,
        'card',
        to: 'cash',
        received: 100000,
        toCurrency: 'CUP',
        note: 'sacar efectivo',
      ),
    );
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    await tap(tester, nav('Movimientos'));
    await tap(tester, find.text('Transferencia'));
    await tester.enterText(find.byKey(const Key('amount')), '10,000');
    await tester.pumpAndSettle();
    await tap(tester, find.textContaining('Guardar'));

    final edited = store.data.txs.firstWhere((t) => t.note == 'sacar efectivo');
    expect(edited.amount, 1000000);
    expect(edited.toAmount, 1000000);
  });

  testWidgets('en una ventana ancha, Enter guarda', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    usePhone(tester, size: const Size(1280, 800));
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AppNavBar)).width, 560);

    await tap(tester, add);
    await tester.enterText(find.byKey(const Key('amount')), '450');
    await tap(tester, find.text('Categoría'));
    await tap(tester, find.text('Agro'));
    await tester.showKeyboard(find.byKey(const Key('amount')));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(store.data.txs.any((t) => t.amount == 45000), true);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('el PIN bloquea la app', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await store.setPin('2468');
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('Escribe tu PIN'), findsOneWidget);

    for (final d in ['1', '1', '1', '1']) {
      await tap(tester, find.widgetWithText(TextButton, d));
    }
    expect(find.text('PIN incorrecto'), findsOneWidget);
    for (final d in ['2', '4', '6', '8']) {
      await tap(tester, find.widgetWithText(TextButton, d));
    }
    expect(find.text('Escribe tu PIN'), findsNothing);
  });

  testWidgets('buscar actualizaciones avisa según la última de GitHub', (
    tester,
  ) async {
    usePhone(tester);
    var latest = 'v$appVersion';
    final launcher = _Launcher();
    final real = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = launcher;
    addTearDown(() => UrlLauncherPlatform.instance = real);

    await http.runWithClient(
      () async {
        await tester.pumpWidget(MiPlataApp(store: await demoStore()));
        await tap(tester, nav('Más'));
        await tap(tester, find.text('Acerca de'));

        await tap(tester, find.text('Buscar actualizaciones'));
        expect(find.text('Ya tienes la última versión'), findsOneWidget);

        latest = 'v99.0.0';
        await tap(tester, find.text('Buscar actualizaciones'));
        expect(find.text('Hay una versión nueva'), findsOneWidget);
        await tap(tester, find.text('Descargar'));
        expect(launcher.opened.single, endsWith('/v99.0.0/MiPlata.apk'));

        latest = '';
        await tap(tester, find.text('Buscar actualizaciones'));
        expect(find.textContaining('No se pudo comprobar'), findsOneWidget);
      },
      () => MockClient(
        (request) async => latest.isEmpty
            ? http.Response('', 500)
            : http.Response(
                '',
                302,
                headers: {'location': '$repoUrl/releases/tag/$latest'},
              ),
      ),
    );
  });

  testWidgets('el aviso de versión nueva va entre el saludo y el total', (
    tester,
  ) async {
    usePhone(tester);
    final launcher = _Launcher();
    final real = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = launcher;
    addTearDown(() => UrlLauncherPlatform.instance = real);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    final notice = find.text('Nueva versión disponible');
    expect(notice, findsNothing);

    await store.updateSettings((s) => s.updateTag = 'v99.0.0');
    await tester.pumpAndSettle();
    final y = tester.getCenter(notice).dy;
    expect(y, greaterThan(tester.getCenter(find.text('Hola, Dani')).dy));
    expect(y, lessThan(tester.getCenter(find.text('Dinero total')).dy));
    // Azul, salvo en el tema azul.
    Color color() => tester.widget<Text>(notice).style!.color!;
    const blue = Color(0xFF93ACD4);
    expect(color(), blue);
    await store.updateSettings((s) => s.palette = 'azul');
    await tester.pumpAndSettle();
    expect(color(), isNot(blue));

    // Cerrarlo sin elegir lo deja donde está.
    await tap(tester, notice);
    expect(find.text('99.0.0'), findsOneWidget);
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
    expect(store.settings.updateSnooze, isNull);
    expect(notice, findsOneWidget);

    await tap(tester, notice);
    await tap(tester, find.text('Recordar más tarde'));
    expect(notice, findsNothing);
    expect(store.settings.updateSnooze, today.add(const Duration(days: 3)));

    // Cumplido el plazo, vuelve.
    await store.updateSettings((s) => s.updateSnooze = today);
    await tester.pumpAndSettle();
    await tap(tester, notice);
    await tap(tester, find.text('Descargar'));
    expect(launcher.opened.single, endsWith('/v99.0.0/MiPlata.apk'));
    expect(notice, findsOneWidget, reason: 'aún no está instalada');
  });

  testWidgets('al ajustar el saldo se ve la diferencia antes de guardar', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    final before = store.balanceOf('cash');
    await tap(tester, find.text('Efectivo CUP'));
    await tap(tester, find.text('Ajustar saldo'));
    expect(find.text('AJUSTE'), findsOneWidget);
    expect(find.textContaining('Se anotará un ajuste'), findsOneWidget);

    await tap(tester, find.widgetWithText(FilledButton, 'Guardar'));
    expect(find.text('Escribe un monto válido'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      '${(before - 61000) ~/ 100}',
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Diferencia: −610 CUP, no cuenta como gasto'),
      findsOneWidget,
    );
    await tap(tester, find.widgetWithText(FilledButton, 'Guardar'));
    expect(store.balanceOf('cash'), before - 61000);
  });

  testWidgets('Acerca de muestra el autor', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(MiPlataApp(store: await demoStore()));
    await tap(tester, nav('Más'));
    await tap(tester, find.text('Acerca de'));
    expect(find.text('rmc03'), findsOneWidget);
    expect(find.text('github.com/rmc03'), findsOneWidget);
    expect(find.text('Versión 1.0.13'), findsOneWidget);
    expect(find.text('Buscar actualizaciones'), findsOneWidget);

    // La otra app del autor, con sus tres contactos.
    final launcher = _Launcher();
    final real = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = launcher;
    addTearDown(() => UrlLauncherPlatform.instance = real);
    await reveal(tester, find.text('WhatsApp'));
    expect(find.text('MiPyUtil'), findsOneWidget);
    for (final label in ['Página web', 'Canal de Telegram', 'WhatsApp']) {
      await tap(tester, find.text(label));
    }
    expect(launcher.opened, [
      mipyutilUrl,
      mipyutilTelegramUrl,
      mipyutilWhatsappUrl,
    ]);
  });

  testWidgets('un pago fijo se puede repetir cada tantas semanas', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tap(tester, nav('Más'));
    await tap(tester, find.text('Pagos fijos'));
    final before = store.data.recurring.length;
    await tap(tester, find.byType(FloatingActionButton));
    await tester.enterText(find.byType(TextField).at(0), 'Gas');
    await tester.enterText(find.byType(TextField).at(1), '300');
    await tap(tester, find.text('Categoría'));
    await tap(tester, find.text('Agro'));
    await reveal(tester, find.text('Cada día'));
    await tap(tester, find.text('Personalizado'));
    await tester.enterText(find.widgetWithText(TextField, 'Cada'), '3');
    await tap(tester, find.text('semanas'));
    await tap(tester, find.text('Guardar'));

    expect(store.data.recurring.length, before + 1);
    final gas = store.data.recurring.firstWhere((r) => r.name == 'Gas');
    expect(gas.repeatLabel, 'Cada 3 semanas');
  });

  testWidgets('las seis caritas miden lo mismo', (tester) async {
    usePhone(tester);
    final sizes = <double>{};
    final faces = <IconData>{};
    for (final pesos in [-5000, -1000, 5000, 20000, 60000, 150000]) {
      final store = emptyStore();
      await store.updateSettings((s) => s.onboarded = true);
      await store.saveAccount(
        account('a', 'Efectivo', 'CUP', initial: pesos * 100),
      );
      await tester.pumpWidget(MiPlataApp(key: UniqueKey(), store: store));
      await tester.pumpAndSettle();
      final face = tester.widget<Icon>(
        find.byWidgetPredicate(
          (w) => w is Icon && w.key == ValueKey(Mood.of(pesos * 100)),
        ),
      );
      faces.add(face.icon!);
      sizes.add(face.size!);
    }
    expect(faces, hasLength(6));
    expect(sizes, hasLength(1));
  });

  testWidgets('¿Me da? responde antes de comprar', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    await action(tester, '¿Me da?');
    expect(find.text('Hoy'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('precio')), '100');
    await tester.pumpAndSettle();
    expect(find.text('Sí da'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('precio')), '99999999');
    await tester.pumpAndSettle();
    expect(find.text('Todavía no'), findsOneWidget);
    await tap(tester, find.text('Crear una meta'));
    expect(find.text('Nueva meta'), findsOneWidget);
  });

  Future<void> saveIncome(WidgetTester tester) async {
    await openAccount(tester, 'Efectivo CUP');
    await tap(tester, find.widgetWithText(ActionTile, 'Ingreso'));
    await tester.enterText(find.byKey(const Key('amount')), '100');
    await tap(tester, find.text('Categoría'));
    await tap(tester, find.text('Salario'));
    await tap(tester, find.text('Guardar ingreso'));
  }

  testWidgets('el aviso para repartir se va solo si no se toca', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    await saveIncome(tester);
    expect(find.widgetWithText(SnackBarAction, 'Repartir'), findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(store.activePlan, isNull);
  });

  testWidgets('apagado en Ajustes, un cobro no ofrece repartir', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    await store.updateSettings((s) => s.offerPlan = false);
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    await saveIncome(tester);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('al marcar un cobro fijo el aviso trae Repartir', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await store.saveRecurring(
      Recurring(
        id: 'pay',
        name: 'Sueldo',
        isIncome: true,
        amount: 600000,
        accountId: 'cash',
        categoryId: 'salary',
        frequency: Frequency.monthly,
        nextDate: DateTime(2026, 12, 23),
      ),
    );
    await tester.pumpWidget(MiPlataApp(store: store));
    await tap(tester, nav('Más'));
    await tap(tester, find.text('Pagos fijos'));
    await tap(tester, find.text('Ya cobré'));

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Sueldo anotado: +6,000 CUP'), findsOneWidget);
    await tap(tester, find.widgetWithText(SnackBarAction, 'Repartir'));
    expect(find.text('Repartir 6,000 CUP'), findsOneWidget);
  });

  testWidgets('al anotar un cobro se puede repartir', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    await openAccount(tester, 'Efectivo CUP');
    await tap(tester, find.widgetWithText(ActionTile, 'Ingreso'));
    await tester.enterText(find.byKey(const Key('amount')), '60000');
    await tap(tester, find.text('Categoría'));
    await tap(tester, find.text('Salario'));
    await tap(tester, find.text('Guardar ingreso'));

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Ingreso anotado: +60,000 CUP'), findsOneWidget);
    await tap(tester, find.widgetWithText(SnackBarAction, 'Repartir'));
    expect(find.text('Repartir 60,000 CUP'), findsOneWidget);
    await tap(tester, find.text('Comida'));
    await tester.enterText(find.byType(TextField).last, '25000');
    await tap(tester, find.widgetWithText(FilledButton, 'Guardar'));
    await tap(tester, find.text('Confirmar reparto'));

    expect(store.activePlan!.total, 6000000);
    expect(store.activePlan!.parts.single.amount, 2500000);
    await back(tester);
    await reveal(tester, find.text('Reparto'));
    expect(find.text('quedan 25,000 de 25,000'), findsOneWidget);
  });

  testWidgets('Informes enseña cómo termina el mes', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    await tap(tester, nav('Informes'));
    await tap(tester, find.text('Proyección'));
    await reveal(tester, find.text('De dónde sale'));
    expect(find.text('Dinero hoy'), findsOneWidget);
  });

  testWidgets('una billetera tiene atajos, su mes y lo último', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    await openAccount(tester, 'Efectivo CUP');

    for (final action in ['Gasto', 'Ingreso', 'Pasar', 'Contar']) {
      expect(find.widgetWithText(ActionTile, action), findsOneWidget);
    }
    expect(find.text('Este mes'), findsOneWidget);
    await tap(tester, find.byTooltip('Mes anterior'));
    expect(find.text('Ese mes'), findsOneWidget);
    expect(find.text('Noviembre'), findsOneWidget);
    await tap(tester, find.byTooltip('Mes siguiente'));

    await tap(tester, find.widgetWithText(ActionTile, 'Ingreso'));
    expect(find.byKey(const Key('amount')), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    await tap(tester, find.text('Ver todos'));
    expect(find.byType(AccountHistoryScreen), findsOneWidget);
  });

  testWidgets('los avisos se ajustan y la vibración se puede quitar', (
    tester,
  ) async {
    usePhone(tester);
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      Device.channel,
      (call) async {
        calls.add('${call.method} ${call.arguments}');
        return call.method == 'allowed' ? false : null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        Device.channel,
        null,
      ),
    );
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tap(tester, nav('Más'));
    await tap(tester, find.text('Avisos y vibración'));
    expect(find.text('Las notificaciones están desactivadas.'), findsOneWidget);

    await tap(tester, find.text('Recordatorio para anotar gastos'));
    expect(store.settings.dailyReminder, isTrue);

    // Con la vibración puesta, cada acción manda la suya; sin ella, ninguna.
    Haptics.play(Haptic.delete);
    expect(calls, contains('vibrate delete'));

    await tester.scrollUntilVisible(find.text('Vibrar'), 200);
    expect(find.byType(ActionChip), findsNothing);
    await tap(tester, find.text('Vibrar'));
    expect(store.settings.vibration, isFalse);
    calls.clear();
    Haptics.play(Haptic.delete);
    expect(calls.where((c) => c.startsWith('vibrate')), isEmpty);
  });

  testWidgets('la guía de iPhone explica los pasos', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          theme: buildTheme(Brightness.dark),
          home: const InstallGuideScreen(firstRun: true),
        ),
      ),
    );
    expect(find.text('3. Añadir a pantalla de inicio'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Seguir en el navegador'), 200);
    await tap(tester, find.text('Seguir en el navegador'));
    expect(store.settings.installGuideSeen, isTrue);
  });

  testWidgets('varias tarjetas suman la transferencia CUP', (tester) async {
    usePhone(tester);
    final store = emptyStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tap(tester, find.text('Comenzar'));
    await reveal(tester, find.text('Añadir otra tarjeta'));
    await tap(tester, find.text('Añadir otra tarjeta'));

    Finder field(String label, int i) =>
        find.widgetWithText(TextField, label).at(i);
    const name = 'Nombre o banco (opcional)';
    // Los saldos: el efectivo y las dos tarjetas.
    await reveal(tester, field(name, 1));
    await tester.enterText(field(name, 0), 'BPA');
    await tester.enterText(field('Cuánto tienes', 1), '3000');
    await tester.enterText(field('Cuánto tienes', 2), '1500');
    await tester.pumpAndSettle();
    expect(find.text('Transferencia CUP: 4,500 CUP'), findsOneWidget);

    await reveal(tester, find.text('Saldo móvil'));
    await tap(tester, find.text('Saldo móvil'));
    await tap(tester, find.text('Continuar'));
    await tap(tester, find.text('Continuar'));
    await tap(tester, find.text('Ahora no'));

    expect(store.accounts.map((a) => a.name), [
      'Efectivo CUP',
      'BPA',
      'Tarjeta CUP 2',
      'Saldo móvil',
    ]);
    expect(store.groupedAccounts.map((g) => g.length), [1, 2, 1]);
    // El saldo va aparte, con su billete; las formas salen al elegir CUP.
    expect(pick('SALDO'), findsOneWidget);
    await tap(tester, pick('CUP'));
    await tap(tester, pick('Transferencia'));
    expect(
      find.text('Por transferencia (CUP)', skipOffstage: false),
      findsOneWidget,
    );
    await reveal(tester, find.text('Tarjeta CUP 2'));
    expect(find.text('BPA'), findsOneWidget);
    expect(find.text('4,500 CUP', skipOffstage: false), findsWidgets);
  });

  testWidgets('se puede pasar a modo claro y la barra de estado se lee', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    Brightness? statusIcons() => tester
        .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
        )
        .value
        .statusBarIconBrightness;

    expect(statusIcons(), Brightness.light);
    await store.updateSettings((v) => v.theme = 'light');
    await tester.pumpAndSettle();
    expect(statusIcons(), Brightness.dark);
  });

  testWidgets('el tema se puede elegir en la bienvenida', (tester) async {
    usePhone(tester);
    final store = emptyStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await reveal(tester, find.byTooltip('Claro'));
    await tap(tester, find.byTooltip('Claro'));
    expect(store.settings.theme, 'light');

    expect(store.settings.palette, 'billete');
    await tap(tester, find.byTooltip('Tinta'));
    expect(store.settings.palette, 'azul');
  });

  testWidgets('los temas caben en un teléfono angosto', (tester) async {
    usePhone(tester, size: const Size(320, 640));
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    await tap(tester, nav('Más'));
    await tap(tester, find.text('Ajustes'));
    await reveal(tester, find.text('Automático'));
    // Los tres modos en un solo renglón.
    final height = tester.getSize(find.text('Claro')).height;
    expect(tester.getSize(find.text('Automático')).height, height);
    await tap(tester, find.text('Tradición'));
    await tap(tester, find.byTooltip('Tradición'));
    expect(store.settings.palette, 'tradicion');
  });

  testWidgets('el icono pide el color del tema', (tester) async {
    final icons = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      Device.channel,
      (call) async {
        if (call.method == 'icon') icons.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        Device.channel,
        null,
      ),
    );
    usePhone(tester);
    final store = emptyStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    expect(icons.last, 'billete');

    await tap(tester, find.byTooltip('Tradición'));
    expect(icons.last, 'tradicion');
  });

  testWidgets('las cifras del mes se reparten el ancho', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    double x(String text) => tester.getCenter(find.text(text)).dx;

    expect(x('Gastos'), closeTo(180, 1.5));
    expect((x('Ingresos') + x('Por día')) / 2, closeTo(180, 1.5));

    // Con dos, quedan centradas y algo más separadas.
    final apart = x('Gastos') - x('Ingresos');
    await store.updateSettings((s) => s.showDaily = false);
    await tester.pumpAndSettle();
    expect((x('Ingresos') + x('Gastos')) / 2, closeTo(180, 1.5));
    expect(x('Gastos') - x('Ingresos'), greaterThan(apart + 30));
  });

  testWidgets('las cifras cuentan hasta su valor nuevo', (tester) async {
    usePhone(tester);
    final store = emptyStore();
    await store.saveAccount(account('a', 'Efectivo', 'CUP', initial: 100000));
    await store.updateSettings((s) => s.onboarded = true);
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    expect(find.text('1,000 CUP'), findsWidgets);

    await store.saveTx(tx(TxType.income, 900000, 'a', category: 'salary'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // A medio camino no muestra ni la cifra vieja ni la nueva.
    expect(find.text('1,000 CUP'), findsNothing);
    expect(find.text('10,000 CUP'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('10,000 CUP'), findsWidgets);
  });

  testWidgets('las cifras del mes se explican y se pueden ocultar', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    expect(find.textContaining('entre los'), findsNothing);

    for (final (label, help) in [
      ('Ingresos', 'Lo que te ha entrado'),
      ('Gastos', 'Lo que has gastado'),
      ('Por día', 'Lo que puedes gastar'),
    ]) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.longPress(find.text(label));
      await tester.pumpAndSettle();
      expect(find.textContaining(help), findsOneWidget);
      Tooltip.dismissAllToolTips();
      await tester.pumpAndSettle();
    }

    await tap(tester, nav('Más'));
    await tap(tester, find.text('Ajustes'));
    await tap(tester, find.text('Ingresos del mes'));
    await back(tester);
    await tap(tester, nav('Resumen'));
    expect(find.text('Ingresos'), findsNothing);
    expect(find.text('Por día'), findsOneWidget);

    await store.updateSettings((s) => s.showExpense = s.showDaily = false);
    await tester.pumpAndSettle();
    expect(find.text('Gastos'), findsNothing);
    expect(find.text('Por día'), findsNothing);
    expect(Settings.fromJson(store.settings.toJson()).showDaily, isFalse);
  });

  Recurring nautaDe(Store store) =>
      store.data.recurring.firstWhere((r) => r.id == 'r1');

  testWidgets('al pagar por transferencia pregunta el descuento', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tap(tester, nav('Más'));
    await tap(tester, find.text('Pagos fijos'));
    final before = store.balanceOf('card');

    await tap(tester, find.text('Ya pagué'));
    expect(find.text('¿Tuvo descuento?'), findsOneWidget);
    // La primera vez no se descuenta nada sin elegirlo.
    expect(find.text('Anotar 1,500 CUP'), findsOneWidget);
    await tap(tester, find.text('10 %'));
    await tap(tester, find.text('Anotar 1,350 CUP'));

    expect(store.balanceOf('card'), before - 135000);
    expect(nautaDe(store).discount, 10);
    expect(
      find.text('Internet Nauta Hogar anotado: 1,350 CUP'),
      findsOneWidget,
    );

    // El mes siguiente ya viene elegido.
    await tap(tester, find.text('Ya pagué'));
    expect(find.text('Anotar 1,350 CUP'), findsOneWidget);
  });

  testWidgets('a un pago fijo se le puede dejar puesto el descuento', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tap(tester, nav('Más'));
    await tap(tester, find.text('Pagos fijos'));
    final before = store.balanceOf('card');

    await tap(tester, find.text('Internet Nauta Hogar'));
    await tap(tester, find.text('10 %'));
    expect(find.text('1,350 CUP'), findsOneWidget);
    await tap(tester, find.text('Guardar'));

    expect(nautaDe(store).discount, 10);
    expect(nautaDe(store).amount, 150000);
    expect(store.balanceOf('card'), before, reason: 'aún no se pagó');
    expect(find.text('−1,350 CUP'), findsOneWidget);
    expect(find.text('−10 % de 1,500'), findsOneWidget);

    await back(tester);
    await tap(tester, nav('Resumen'));
    await reveal(tester, find.textContaining('1,350 CUP'));
    expect(find.textContaining('1,350 CUP'), findsOneWidget);

    await tap(tester, nav('Más'));
    await tap(tester, find.text('Pagos fijos'));
    await tap(tester, find.text('Ya pagué'));
    await tap(tester, find.text('Anotar 1,350 CUP'));
    expect(store.balanceOf('card'), before - 135000);
  });

  testWidgets('el descuento de un pago fijo se quita al pasarlo a efectivo', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    await store.saveRecurring(nautaDe(store)..discount = 10);
    await tester.pumpWidget(MiPlataApp(store: store));
    await tap(tester, nav('Más'));
    await tap(tester, find.text('Pagos fijos'));

    await tap(tester, find.text('Internet Nauta Hogar'));
    // Con «Otro» hace falta un porciento válido.
    await tap(tester, find.text('Otro'));
    await tester.enterText(find.byKey(const Key('percent')), '150');
    await tap(tester, find.text('Guardar'));
    expect(find.text('Entre 0 y 100'), findsOneWidget);
    expect(nautaDe(store).discount, 10);

    await tap(tester, find.text('Efectivo CUP'));
    expect(find.text('¿Tiene descuento?'), findsNothing);
    await tap(tester, find.text('Guardar'));
    expect(nautaDe(store).discount, 0);
    expect(find.text('−1,500 CUP'), findsOneWidget);
  });

  testWidgets('cerrar la pregunta no anota nada', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tap(tester, nav('Más'));
    await tap(tester, find.text('Pagos fijos'));
    final count = store.data.txs.length;
    final next = nautaDe(store).nextDate;

    await tap(tester, find.text('Ya pagué'));
    await back(tester);
    expect(store.data.txs.length, count);
    expect(nautaDe(store).nextDate, next);
  });

  testWidgets('en efectivo se anota sin preguntar', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    await store.saveRecurring(nautaDe(store)..accountId = 'cash');
    await tester.pumpWidget(MiPlataApp(store: store));
    await tap(tester, nav('Más'));
    await tap(tester, find.text('Pagos fijos'));
    final before = store.balanceOf('cash');

    await tap(tester, find.text('Ya pagué'));
    expect(find.text('¿Tuvo descuento?'), findsNothing);
    expect(store.balanceOf('cash'), before - 150000);
  });

  testWidgets('un gasto a mano con descuento se puede corregir', (
    tester,
  ) async {
    usePhone(tester);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    final before = store.balanceOf('card');

    await tap(tester, add);
    await tester.enterText(find.byKey(const Key('amount')), '360');
    await tap(tester, find.text('Categoría'));
    await tap(tester, find.text('Móvil y datos'));
    await tap(tester, find.text('Cuenta'));
    await tap(tester, find.text('Tarjeta CUP'));
    await tap(tester, find.text('10 %'));
    await tap(tester, find.text('Guardar 324 CUP'));
    // Los datos de ejemplo tienen un pago fijo parecido: este es aparte.
    await tap(tester, find.text('No, es otro'));

    Tx saved() => store.data.txs.firstWhere((t) => t.discount > 0);
    expect(saved().amount, 32400);
    expect(saved().discount, 3600);
    expect(store.balanceOf('card'), before - 32400);

    // Al editarlo se ve la factura y el porciento; guardar no lo cambia.
    await tap(tester, nav('Movimientos'));
    await reveal(tester, find.text('−10 % de 360'));
    await tap(tester, find.text('−10 % de 360'));
    expect(find.widgetWithText(TextField, '360'), findsOneWidget);
    await tap(tester, find.text('Guardar 324 CUP'));
    expect(saved().amount, 32400);

    // Con otro porciento, y luego sin ninguno.
    await tap(tester, find.text('−10 % de 360'));
    await tap(tester, find.text('Otro'));
    await tap(tester, find.text('Guardar gasto'));
    expect(find.text('Escribe el porciento del descuento'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('percent')), '2,5');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Guardar 351 CUP'));
    expect(saved().discount, 900);

    await tap(tester, find.text('−2.5 % de 360'));
    await tap(tester, find.text('No'));
    await tap(tester, find.text('Guardar gasto'));
    expect(store.data.txs.where((t) => t.discount > 0), isEmpty);
    expect(store.balanceOf('card'), before - 36000);
  });

  /// Una billetera con dinero, otra en cero y un pago fijo que toca hoy.
  Future<Store> twoWallets() async {
    final s = emptyStore();
    await s.updateSettings((v) => v.onboarded = true);
    await s.saveAccount(account('a', 'Con dinero', 'CUP', initial: 500000));
    await s.saveAccount(account('b', 'En cero', 'CUP'));
    await s.saveRecurring(
      Recurring(
        id: 'r',
        name: 'La luz',
        isIncome: false,
        amount: 10000,
        accountId: 'a',
        categoryId: 'power',
        frequency: Frequency.monthly,
        nextDate: dayOf(today),
      ),
    );
    return s;
  }

  testWidgets('a la billetera en cero se le puede pasar dinero', (
    tester,
  ) async {
    usePhone(tester);
    final store = await twoWallets();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    await tap(tester, find.text('En cero'));
    await tap(tester, find.widgetWithText(OutlinedButton, 'Transferir'));
    await tester.enterText(find.byKey(const Key('amount')), '100');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Guardar transferencia'));

    expect(store.balanceOf('a'), 490000);
    expect(store.balanceOf('b'), 10000);
  });

  for (final same in [true, false]) {
    testWidgets('anotar a mano un pago fijo: ¿es ese? $same', (tester) async {
      usePhone(tester);
      final store = await twoWallets();
      await tester.pumpWidget(MiPlataApp(store: store));
      await tester.pumpAndSettle();

      await tap(tester, add);
      await tester.enterText(find.byKey(const Key('amount')), '100');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Categoría'));
      await tap(tester, find.text(store.category('power')!.name));
      await tap(tester, find.text('Guardar gasto'));
      expect(find.text('¿Es el pago de La luz?'), findsOneWidget);
      await tap(tester, find.text(same ? 'Sí, es ese' : 'No, es otro'));

      expect(store.data.txs.single.recurringId, same ? 'r' : null);
      expect(
        store.data.recurring.single.nextDate,
        same ? DateTime(2027, 1, 23) : dayOf(today),
      );
    });
  }

  testWidgets('saltar un pago fijo se puede deshacer', (tester) async {
    usePhone(tester);
    final store = await twoWallets();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    await tap(tester, find.textContaining('Pendiente: La luz'));
    await tap(tester, find.text('Saltar'));
    expect(store.data.recurring.single.nextDate, DateTime(2027, 1, 23));
    await tap(tester, find.text('Deshacer'));
    expect(store.data.recurring.single.nextDate, dayOf(today));
    expect(store.data.txs, isEmpty);
  });
}

class _Launcher extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final opened = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return true;
  }
}
