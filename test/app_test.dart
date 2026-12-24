import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mi_plata/app.dart';
import 'package:mi_plata/data/device.dart';
import 'package:mi_plata/screens/install_guide.dart';
import 'package:mi_plata/theme.dart';
import 'package:mi_plata/util/author.dart';
import 'package:provider/provider.dart';
import 'package:mi_plata/data/models.dart';
import 'package:mi_plata/widgets/common.dart';
import 'package:mi_plata/widgets/nav_bar.dart';
import 'package:mi_plata/util/haptics.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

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

Finder nav(String label) =>
    find.descendant(of: find.byType(AppNavBar), matching: find.text(label));

Finder get add => find.byTooltip('Anotar movimiento');

void main() {
  setUpAll(setUpFonts);
  // Un toque que no llega a su destino es un fallo.
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('primer uso, anotar un gasto y ver el saldo', (tester) async {
    usePhone(tester);
    final store = emptyStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    await tap(tester, find.text('Comenzar'));
    await tester.enterText(find.byType(TextField).at(1), '5000');
    await tap(tester, find.text('Continuar'));
    await tester.enterText(find.byType(TextField).first, '968');
    await tap(tester, find.text('Listo'));

    expect(store.settings.onboarded, true);
    expect(store.accounts.length, 2);
    expect(store.rateOf('USD'), 968);
    expect(find.text('5,000 CUP'), findsWidgets);

    await tap(tester, add);
    for (final key in ['3', '×', '2', '5', '0']) {
      await tap(tester, find.widgetWithText(InkWell, key));
    }
    expect(find.text('750 CUP'), findsOneWidget);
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

  testWidgets('cambiar dólares a pesos', (tester) async {
    usePhone(tester);
    final store = await demoStore();
    final usd = store.balanceOf('usd'), cash = store.balanceOf('cash');
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    await tap(tester, find.text('Cambiar'));
    await tap(tester, find.widgetWithText(InkWell, '1'));
    await tap(tester, find.widgetWithText(InkWell, '0'));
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
      await store.updateSettings((s) => s.theme = theme);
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
      for (final tab in ['Movimientos', 'Informes']) {
        await tap(tester, nav(tab));
        await scrollAll();
      }
      await tap(tester, nav('Más'));
      for (final entry in [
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
      await open('Pagos fijos', [fab, find.text('Internet Nauta Hogar')]);
      await open('Billeteras', [fab, find.text('Efectivo CUP')]);
      await open('Categorías', [fab, find.text('Comida')]);
    });
  }

  testWidgets('con letra grande no se desborda nada', (tester) async {
    usePhone(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();

    await tap(tester, find.text('Cambiar'));
    await back(tester);
    await tap(tester, add);
    await back(tester);
    for (final tab in ['Movimientos', 'Informes', 'Más']) {
      await tap(tester, nav(tab));
    }
    for (final entry in [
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
    await tap(tester, find.byKey(const Key('amount')));
    await tap(tester, find.widgetWithText(InkWell, '0'));
    await tap(tester, find.textContaining('Guardar'));

    final edited = store.data.txs.firstWhere((t) => t.note == 'sacar efectivo');
    expect(edited.amount, 1000000);
    expect(edited.toAmount, 1000000);
  });

  testWidgets('en una ventana ancha se escribe con el teclado', (tester) async {
    usePhone(tester, size: const Size(1280, 800));
    final store = await demoStore();
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AppNavBar)).width, 560);

    await tap(tester, add);
    for (final (key, char) in [
      (LogicalKeyboardKey.digit4, '4'),
      (LogicalKeyboardKey.digit5, '5'),
      (LogicalKeyboardKey.digit0, '0'),
    ]) {
      await tester.sendKeyEvent(key, character: char);
    }
    await tester.pumpAndSettle();
    expect(find.text('450 CUP'), findsOneWidget);
    await tap(tester, find.text('Categoría'));
    await tap(tester, find.text('Agro'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(store.data.txs.any((t) => t.amount == 45000), true);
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

  testWidgets('Acerca de muestra el autor', (tester) async {
    usePhone(tester);
    await tester.pumpWidget(MiPlataApp(store: await demoStore()));
    await tap(tester, nav('Más'));
    await tap(tester, find.text('Acerca de'));
    expect(find.text('rmc03'), findsOneWidget);
    expect(find.text('github.com/rmc03'), findsOneWidget);
    expect(find.text('Versión 1.0.2'), findsOneWidget);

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

    await tap(tester, find.text('Recordarme anotar mis gastos'));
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
    await tap(tester, find.text('Listo'));

    expect(store.accounts.map((a) => a.name), [
      'Efectivo CUP',
      'BPA',
      'Tarjeta CUP 2',
      'Saldo móvil',
    ]);
    expect(store.groupedAccounts.map((g) => g.length), [1, 2, 1]);
    await reveal(tester, find.text('Transferencia CUP'));
    expect(find.text('2 tarjetas'), findsOneWidget);
    expect(find.text('4,500 CUP'), findsWidgets);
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
    await reveal(tester, find.text('Claro'));
    await tap(tester, find.text('Claro'));
    expect(store.settings.theme, 'light');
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
