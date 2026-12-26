import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mi_plata/data/models.dart';
import 'package:mi_plata/data/planning.dart';
import 'package:mi_plata/data/rates_feed.dart';
import 'package:mi_plata/data/mood.dart';
import 'package:mi_plata/data/reminder.dart';
import 'package:mi_plata/data/reminders.dart';
import 'package:mi_plata/data/storage.dart';
import 'package:mi_plata/data/storage_io.dart';
import 'package:mi_plata/data/store.dart';
import 'package:mi_plata/data/updates.dart';
import 'package:mi_plata/util/format.dart';
import 'package:mi_plata/util/icons.dart';

import 'package:mi_plata/util/author.dart';

import 'support.dart';

void main() {
  test('la versión de «Acerca de» es la de pubspec.yaml', () {
    final version = RegExp(
      r'^version: ([0-9.]+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(appVersion, version);
  });

  group('números', () {
    test('formato', () {
      expect(number(0), '0');
      expect(number(123456789), '1,234,567.89');
      expect(number(-150005), '−1,500.05');
      expect(money(150000, 'CUP'), '1,500 CUP');
    });

    test('lectura con distintos separadores', () {
      expect(parseCents('1500'), 150000);
      expect(parseCents('1,500'), 150000);
      expect(parseCents('1.500'), 150000);
      expect(parseCents('1,500.50'), 150050);
      expect(parseCents('1.500,50'), 150050);
      expect(parseCents('12,5'), 1250);
      expect(parseCents('0.125'), 13);
      expect(parseCents('1.000.000'), 100000000);
      expect(parseCents(''), null);
      expect(parseCents('abc'), null);
      expect(parseCents('9999999999999999999'), null);
    });
  });

  group('saldos', () {
    late Store s;
    setUp(() async {
      s = emptyStore();
      await s.saveAccount(account('a', 'Efectivo', 'CUP', initial: 100000));
      await s.saveAccount(account('b', 'Tarjeta', 'CUP'));
      await s.saveAccount(account('u', 'Dólares', 'USD', initial: 10000));
      await s.setRate('USD', 900);
    });

    test('ingresos, gastos y cambio de moneda', () async {
      await s.saveTx(tx(TxType.income, 50000, 'a', category: 'salary'));
      await s.saveTx(tx(TxType.expense, 20000, 'a', category: 'food'));
      await s.saveTx(
        tx(
          TxType.transfer,
          1000,
          'u',
          currency: 'USD',
          to: 'a',
          received: 900000,
          toCurrency: 'CUP',
          rate: 900,
        ),
      );
      expect(s.balanceOf('a'), 1030000);
      expect(s.balanceOf('u'), 9000);
      expect(s.netWorth('CUP'), 1030000 + 9000 * 900);
      expect(s.netWorth('USD'), ((1030000 / 900) + 9000).round());
      final month = s.monthStats(today);
      expect(month.income, 50000);
      expect(month.expense, 20000, reason: 'cambiar moneda no es gasto');
    });

    test('la comisión de una transferencia cuenta como gasto', () async {
      await s.saveTx(
        tx(
          TxType.transfer,
          50000,
          'a',
          to: 'b',
          received: 45000,
          toCurrency: 'CUP',
        ),
      );
      expect(s.balanceOf('a'), 50000);
      expect(s.balanceOf('b'), 45000);
      expect(s.monthStats(today).expenseByCategory, {'fees': 5000});
    });

    test('los reportes usan la tasa del día del movimiento', () async {
      await s.saveTx(
        tx(
          TxType.expense,
          100,
          'u',
          currency: 'USD',
          category: 'food',
          rate: 500,
        ),
      );
      await s.setRate('USD', 1000);
      expect(s.monthStats(today).expense, 50000);
      expect(s.monthStats(today, currency: 'USD').expense, 100);
    });

    test('sin tasa no se inventa un valor', () async {
      await s.saveAccount(account('m', 'Clásica', 'Clásica', initial: 500));
      await s.saveTx(
        tx(TxType.expense, 100, 'm', currency: 'Clásica', category: 'food'),
      );
      expect(s.missingRates, ['Clásica']);
      expect(s.monthStats(today).unconverted, 1);
      expect(s.monthStats(today).expense, 0);
      expect(s.netWorth('Clásica'), null);
    });

    test('ajustar el saldo no es gasto', () async {
      await s.adjustBalance('a', 30000);
      expect(s.balanceOf('a'), 30000);
      expect(s.monthStats(today).expense, 0);
    });

    test('una billetera con historial solo se archiva en cero', () async {
      await s.saveTx(tx(TxType.expense, 1000, 'a', category: 'food'));
      expect(await s.removeAccount('a'), false);
      await s.adjustBalance('a', 0);
      expect(await s.removeAccount('a'), true);
      expect(s.account('a')!.archived, true);
      expect(await s.removeAccount('b'), true);
      expect(s.account('b'), null);
    });

    test('borrar una categoría pasa sus movimientos a Otros', () async {
      await s.saveTx(tx(TxType.expense, 1000, 'a', category: 'agro'));
      await s.setBudget('agro', 5000);
      await s.deleteCategory(s.category('agro')!);
      expect(s.data.txs.single.categoryId, 'other_expense');
      expect(s.data.budgets, isEmpty);
    });
  });

  test('deudas: préstamo, pago, borrar y deshacer', () async {
    final s = emptyStore();
    await s.saveAccount(account('a', 'Efectivo', 'CUP'));
    final debt = Debt(
      id: 'd',
      iOwe: true,
      person: 'Ana',
      currency: 'CUP',
      amount: 1000,
      date: today,
    );
    await s.addDebt(debt, accountId: 'a');
    expect(s.balanceOf('a'), 1000);
    await s.payDebt(debt, 5000, accountId: 'a');
    expect(debt.settled, true);
    expect(s.balanceOf('a'), 0);
    expect(s.monthStats(today).income, 0);
    expect(s.monthStats(today).expense, 0);

    final payment = s.data.txs.firstWhere((t) => t.ref == TxRef.debtPayment);
    await s.deleteTx(payment);
    expect(debt.pending, 1000);
    await s.restoreTx(payment);
    expect(debt.pending, 0);

    await s.deleteDebt(debt);
    expect(s.data.txs, isEmpty);
    expect(s.balanceOf('a'), 0);
  });

  test('pago fijo del día 31 no se corre al 28', () {
    var r = Recurring(
      id: 'r',
      name: 'x',
      isIncome: false,
      amount: 1,
      accountId: 'a',
      categoryId: 'power',
      frequency: Frequency.monthly,
      nextDate: DateTime(2027, 1, 31),
    );
    r.nextDate = r.following();
    expect(r.nextDate, DateTime(2027, 2, 28));
    r = Recurring.fromJson(r.toJson());
    expect(r.following(), DateTime(2027, 3, 31));
  });

  group('respaldo', () {
    test('ida y vuelta completa sin el PIN', () async {
      final s = await demoStore();
      await s.setPin('1234');
      expect(s.checkPin('1234'), true);
      expect(s.checkPin('0000'), false);

      final text = s.exportJson();
      expect(text, isNot(contains('pinHash')));
      final copy = emptyStore();
      await copy.setPin('9999');
      await copy.restore(Store.parseBackup(text));
      expect(copy.balances, s.balances);
      expect(copy.data.txs.length, s.data.txs.length);
      expect(copy.data.debts.first.pending, s.data.debts.first.pending);
      expect(copy.data.goals.first.saved, 26000);
      expect(copy.checkPin('9999'), true, reason: 'conserva su PIN');
    });

    test('rechaza archivos que no sirven', () {
      for (final bad in [
        '',
        'hola',
        '[]',
        '{}',
        '{"app":"otra","schema":1}',
        '{"app":"mi_plata","schema":99}',
        '{"app":"mi_plata","schema":1}',
      ]) {
        expect(
          () => Store.parseBackup(bad),
          throwsFormatException,
          reason: bad,
        );
      }
    });

    test('el CSV escapa comillas y fórmulas', () async {
      final s = emptyStore();
      await s.saveAccount(account('a', 'Efectivo', 'CUP'));
      await s.saveTx(
        tx(TxType.expense, 150050, 'a', category: 'food', note: '=1+1 "x"'),
      );
      final csv = s.exportCsv();
      expect(csv, startsWith('\uFEFF"Fecha"'));
      expect(csv, contains('"1500.50"'));
      expect(csv, contains('"\'=1+1 ""x"""'));
    });
  });

  test('almacenamiento del navegador con copia anterior', () async {
    final box = <String, String>{};
    KeyValueStorage storage() =>
        KeyValueStorage((k) => box[k], (k, v) => box[k] = v);
    final s = await Store.open(storage());
    await s.saveAccount(account('a', 'Efectivo', 'CUP'));
    await s.saveAccount(account('b', 'Tarjeta', 'CUP'));
    expect((await Store.open(storage())).account('b'), isNotNull);

    box[KeyValueStorage.mainKey] = '{"app":';
    expect((await Store.open(storage())).account('a'), isNotNull);

    box[KeyValueStorage.backupKey] = 'basura';
    await expectLater(
      Store.open(storage()),
      throwsA(isA<CorruptDataException>()),
    );
  });

  test('lo que se puede gastar por día hasta el cobro', () async {
    final s = Store(
      MemoryStorage(),
      AppData(),
      clock: () => DateTime(2026, 12, 23, 10),
    );
    await s.saveAccount(account('a', 'Efectivo', 'CUP'));
    await s.saveAccount(account('u', 'Dólares', 'USD'));
    await s.saveTx(tx(TxType.moneyIn, 1800000, 'a'));
    await s.saveTx(tx(TxType.moneyIn, 10000, 'u', currency: 'USD'));

    // Sin ingresos fijos: hasta fin de mes (del 23 al 1 son 9 días).
    expect(s.dailyAllowance, (perDay: 200000, days: 9, payday: false));

    await s.saveRecurring(
      Recurring(
        id: 'sal',
        name: 'Salario',
        isIncome: true,
        amount: 500000,
        accountId: 'a',
        categoryId: 'salary',
        frequency: Frequency.monthly,
        nextDate: DateTime(2026, 12, 5),
      ),
    );
    // El cobro de este mes ya pasó, así que cuenta el de enero.
    expect(s.nextPayday, DateTime(2027, 1, 5));
    expect(s.dailyAllowance, (perDay: 138461, days: 13, payday: true));
  });

  group('archivo', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('miplata'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('guarda y vuelve a cargar', () async {
      final s = await Store.open(FileStorage(dir));
      await s.saveAccount(account('a', 'Efectivo', 'CUP', initial: 5));
      final again = await Store.open(FileStorage(dir));
      expect(again.balanceOf('a'), 5);
    });

    test('si el archivo se daña usa la copia anterior', () async {
      final storage = FileStorage(dir);
      final s = await Store.open(storage);
      await s.saveAccount(account('a', 'Efectivo', 'CUP'));
      await s.saveAccount(account('b', 'Tarjeta', 'CUP'));
      File('${dir.path}/mi_plata.json').writeAsStringSync('{"app":');
      final again = await Store.open(FileStorage(dir));
      expect(again.account('a'), isNotNull);
    });

    test('si todo está dañado avisa y no sobrescribe', () async {
      final file = File('${dir.path}/mi_plata.json')
        ..writeAsStringSync('basura');
      await expectLater(
        Store.open(FileStorage(dir)),
        throwsA(isA<CorruptDataException>()),
      );
      expect(file.readAsStringSync(), 'basura');
    });

    test('muchas escrituras seguidas no se pisan', () async {
      final s = await Store.open(FileStorage(dir));
      await s.saveAccount(account('a', 'Efectivo', 'CUP'));
      await Future.wait([
        for (var i = 0; i < 30; i++)
          s.saveTx(tx(TxType.income, 100, 'a', category: 'salary')),
      ]);
      expect(s.saveError, null);
      final again = await Store.open(FileStorage(dir));
      expect(again.balanceOf('a'), 3000);
    });
  });

  group('avisos', () {
    setUpAll(() => initializeDateFormatting('es'));
    final now = DateTime(2026, 12, 23, 10);

    Future<Store> store({
      DateTime? next,
      void Function(Settings s)? settings,
    }) async {
      final s = Store(
        KeyValueStorage((_) => null, (_, _) async {}),
        AppData(),
        clock: () => now,
      );
      await s.saveAccount(account('a', 'Efectivo', 'CUP'));
      await s.saveRecurring(
        Recurring(
          id: 'r',
          name: 'Corriente',
          isIncome: false,
          amount: 50000,
          accountId: 'a',
          categoryId: 'electricity',
          frequency: Frequency.monthly,
          nextDate: next ?? DateTime(2026, 12, 31),
        ),
      );
      if (settings != null) await s.updateSettings(settings);
      return s;
    }

    test('avisa la víspera y el día, y sigue con los meses', () async {
      final plan = plannedReminders(await store());
      expect(plan.take(4).map((r) => r.when), [
        DateTime(2026, 12, 30, 9),
        DateTime(2026, 12, 31, 9),
        DateTime(2027, 1, 30, 9),
        DateTime(2027, 1, 31, 9),
      ]);
      expect(plan[0].title, 'Mañana: Corriente');
      expect(plan[1].title, 'Hoy toca: Corriente');
      expect(plan[1].body, '500 CUP');
      expect(plan.map((r) => r.id).toSet(), hasLength(plan.length));
    });

    test('un pago vencido se avisa a la próxima hora', () async {
      final plan = plannedReminders(await store(next: DateTime(2026, 12, 20)));
      expect(plan.first.title, 'Pago pendiente: Corriente');
      expect(plan.first.when, DateTime(2026, 12, 24, 9));
    });

    test('con PIN o saldos ocultos no salen cantidades', () async {
      final plan = plannedReminders(
        await store(settings: (s) => s.hideBalances = true),
      );
      expect(plan.first.body, isNot(contains('CUP')));
    });

    test('se apagan, y el diario se repite', () async {
      final plan = plannedReminders(
        await store(
          settings: (s) {
            s.reminders = false;
            s.dailyReminder = true;
          },
        ),
      );
      expect(plan.single.when, DateTime(2026, 12, 23, 20));
      expect(plan.single.everyDays, 1);
      final expanded = expandRepeats(plan, days: 3);
      expect(expanded.map((r) => r.when.day), [23, 24, 25]);
      expect(expanded.map((r) => r.id).toSet(), hasLength(3));
    });
  });

  group('pagos que se repiten', () {
    setUpAll(() => initializeDateFormatting('es'));

    Recurring item(Frequency f, {int every = 1, RepeatUnit? unit}) => Recurring(
      id: 'r',
      name: 'Pan',
      isIncome: false,
      amount: 100,
      accountId: 'a',
      categoryId: 'agro',
      frequency: f,
      nextDate: DateTime(2026, 1, 31),
      every: every,
      unit: unit ?? RepeatUnit.days,
    );

    test('cada día y personalizado', () {
      expect(item(Frequency.daily).following(), DateTime(2026, 2, 1));
      final days = item(Frequency.custom, every: 3);
      expect(days.following(), DateTime(2026, 2, 3));
      expect(days.repeatLabel, 'Cada 3 días');
      final weeks = item(Frequency.custom, every: 2, unit: RepeatUnit.weeks);
      expect(weeks.following(), DateTime(2026, 2, 14));
      final months = item(Frequency.custom, every: 2, unit: RepeatUnit.months);
      expect(months.following(), DateTime(2026, 3, 31));
      final again = Recurring.fromJson(months.toJson());
      expect((again.every, again.unit), (2, RepeatUnit.months));
      expect(again.repeatLabel, 'Cada 2 meses');
    });

    test('lo diario avisa cada día y lo atrasado una sola vez', () async {
      final s = Store(
        KeyValueStorage((_) => null, (_, _) async {}),
        AppData(),
        clock: () => DateTime(2026, 12, 23, 8),
      );
      await s.saveAccount(account('a', 'Efectivo', 'CUP'));
      await s.saveRecurring(
        item(Frequency.daily)..nextDate = DateTime(2026, 12, 3),
      );
      final plan = plannedReminders(s);
      expect(plan.where((r) => r.title.startsWith('Pago pendiente')).length, 1);
      expect(plan.where((r) => r.title.startsWith('Mañana')), isEmpty);
      expect(plan.where((r) => r.title == 'Hoy toca: Pan').length, 14);
    });
  });

  test('el mes de una billetera cuenta lo que entra, sale y se pasa', () async {
    final s = Store(
      KeyValueStorage((_) => null, (_, _) async {}),
      AppData(),
      clock: () => DateTime(2026, 12, 23, 10),
    );
    await s.saveAccount(account('a', 'Efectivo', 'CUP'));
    await s.saveAccount(account('b', 'Tarjeta', 'CUP'));
    var n = 0;
    Future<void> add(
      TxType type,
      int amount, {
      String from = 'a',
      String? to,
      TxRef? ref,
      DateTime? date,
    }) => s.saveTx(
      Tx(
        id: '${n++}',
        type: type,
        amount: amount,
        accountId: from,
        currency: 'CUP',
        toAccountId: to,
        ref: ref,
        date: date ?? DateTime(2026, 12, 2),
      ),
    );
    await add(TxType.income, 900);
    await add(TxType.expense, 200);
    await add(TxType.transfer, 100, to: 'b');
    await add(TxType.transfer, 40, from: 'b', to: 'a');
    await add(TxType.moneyIn, 5000, ref: TxRef.adjustment);
    await add(TxType.income, 7000, date: DateTime(2026, 11, 30));
    final flow = s.accountFlow('a', DateTime(2026, 12));
    expect((flow.inflow, flow.outflow), (940, 300));
  });

  group('estado del dinero', () {
    setUpAll(() => initializeDateFormatting('es'));

    test('la cara cambia en los límites', () {
      Mood mood(int cup) => Mood.of(cup * 100);
      expect(mood(100001), Mood.top);
      expect(mood(100000), Mood.great);
      expect(mood(50001), Mood.great);
      expect(mood(50000), Mood.happy);
      expect(mood(10001), Mood.happy);
      expect(mood(10000), Mood.neutral);
      expect(mood(0), Mood.neutral);
      expect(mood(-1), Mood.low);
      expect(mood(-3000), Mood.low);
      expect(mood(-3001), Mood.bad);
    });

    test('una frase al día, según el dinero, sin cantidades', () async {
      final s = Store(
        KeyValueStorage((_) => null, (_, _) async {}),
        AppData(),
        clock: () => DateTime(2026, 12, 23, 10),
      );
      await s.saveAccount(account('a', 'Efectivo', 'CUP'));
      // Antes de terminar la bienvenida no se programa nada.
      expect(plannedReminders(s), isEmpty);
      await s.updateSettings((x) => x.onboarded = true);
      final plan = plannedReminders(s);
      expect(plan, hasLength(14));
      expect(plan.first.when, DateTime(2026, 12, 23, 13));
      expect(plan.map((r) => r.channel).toSet(), {'frases'});
      expect(plan.map((r) => r.id).toSet(), hasLength(14));
      expect(plan[0].title, isNot(plan[1].title));
      for (final r in plan) {
        expect(Mood.neutral.phrases, contains((r.title, r.body)));
      }
      await s.updateSettings((x) => x.phrases = false);
      expect(plannedReminders(s), isEmpty);
    });
  });

  test('el saldo del móvil no entra en lo que puedes gastar por día', () async {
    final s = Store(
      KeyValueStorage((_) => null, (_, _) async {}),
      AppData(),
      clock: () => DateTime(2026, 12, 22),
    );
    await s.saveAccount(account('a', 'Efectivo', 'CUP', initial: 100000));
    await s.saveAccount(
      Account(
        id: 'm',
        name: 'Saldo móvil',
        currency: 'CUP',
        kind: AccountKind.mobile,
        color: 0,
        initial: 50000,
      ),
    );
    expect(s.balanceByCurrency['CUP'], 150000);
    expect(s.dailyAllowance.perDay, 10000);
  });

  group('Saldo', () {
    Account mobile(String currency) => account(
      'm',
      'Saldo móvil',
      currency,
      initial: 20000,
      kind: AccountKind.mobile,
    );

    test('vale lo que un CUP hasta que le pongas otra tasa', () async {
      final s = emptyStore();
      await s.saveAccount(mobile('Saldo'));
      expect(s.netWorth('CUP'), 20000);
      expect(s.missingRates, isEmpty);
      await s.setRate('Saldo', 0.8);
      expect(s.netWorth('CUP'), 16000);
    });

    test('lo que iba como CUP pasa a Saldo sin cambiar las cuentas', () async {
      final s = emptyStore();
      await s.saveAccount(
        account('c', 'Tarjeta', 'CUP', initial: 100000, kind: AccountKind.card),
      );
      await s.saveAccount(mobile('CUP'));
      await s.saveTx(
        tx(
          TxType.transfer,
          30000,
          'c',
          to: 'm',
          received: 30000,
          toCurrency: 'CUP',
        ),
      );
      await s.saveTx(tx(TxType.expense, 5000, 'm', category: 'food'));
      await s.updateSettings((v) => v.filterKind = 'mobile');
      final total = s.netWorth('CUP');
      final spent = s.monthStats(today).expense;

      final old =
          jsonDecode(jsonEncode(s.data.toJson())) as Map<String, dynamic>
            ..['schema'] = 2;
      final data = AppData.fromJson(old);
      final after = Store(MemoryStorage(), data, clock: () => today);

      expect(data.accounts.map((a) => a.currency), ['CUP', 'Saldo']);
      final expense = data.txs.singleWhere((t) => t.type == TxType.expense);
      expect((expense.currency, expense.rate), ('Saldo', 1));
      final recharge = data.txs.singleWhere((t) => t.type == TxType.transfer);
      expect(
        (recharge.currency, recharge.toCurrency, recharge.toAmount),
        ('CUP', 'Saldo', 30000),
      );
      expect(after.netWorth('CUP'), total);
      expect(after.monthStats(today).expense, spent);
      expect(
        (data.settings.filterCurrency, data.settings.filterKind),
        ('Saldo', null),
      );

      // Otra tasa después no toca los informes de lo ya gastado.
      await after.setRate('Saldo', 0.5);
      expect(after.monthStats(today).expense, spent);
    });
  });

  group('Zelle', () {
    test('tiene su propia tasa, aparte del dólar', () async {
      final s = emptyStore();
      await s.saveAccount(account('u', 'Dólares', 'USD', initial: 10000));
      await s.saveAccount(account('z', 'Zelle', 'Zelle', initial: 10000));
      await s.setRate('USD', 400);
      await s.setRate('Zelle', 380);
      expect(s.netWorth('CUP'), 4000000 + 3800000);
    });

    test('lo que se anotó como dólares pasa a Zelle una sola vez', () async {
      final s = emptyStore();
      await s.saveAccount(account('u', 'Dólares', 'USD', initial: 10000));
      await s.saveAccount(
        account('z', 'Mi Zelle', 'USD', initial: 5000)
          ..kind = AccountKind.wallet,
      );
      await s.setRate('USD', 400);
      await s.saveTx(tx(TxType.moneyIn, 2000, 'z', currency: 'USD'));

      Map<String, dynamic> saved(int schema) =>
          jsonDecode(jsonEncode(s.data.toJson())) as Map<String, dynamic>
            ..['schema'] = schema;

      final old = AppData.fromJson(saved(1));
      expect(old.accounts.map((a) => a.currency), ['USD', 'Zelle']);
      expect(old.txs.single.currency, 'Zelle');
      expect(old.rates['Zelle']!.value, 400);

      // Quien después vuelva a ponerla en dólares, se queda así.
      final now = AppData.fromJson(saved(AppData.schema));
      expect(now.accounts.map((a) => a.currency), ['USD', 'USD']);
    });
  });

  group('tasas de elTOQUE', () {
    RateFeed feed(DateTime taken, Map<String, Map<String, double>> days) =>
        RateFeed(takenAt: taken, days: days);
    final days = {
      '2026-12-22': {'USD': 980.0, 'EUR': 1050.0},
      '2026-12-23': {'USD': 985.0, 'EUR': 1040.0, 'MLC': 700.0},
    };

    test('lee la respuesta del Worker y compara con el día anterior', () {
      final read = RateFeed.fromJson({
        'actualizada': '2026-12-23T14:05:00.000Z',
        'historial': [
          {
            'dia': '2026-12-23',
            'tasas': {'USD': 985, 'USDT': 990.5},
          },
          {
            'dia': '2026-12-22',
            'tasas': {'USD': 980, 'USDT': 990.5},
          },
        ],
      });
      expect(read.rateOf('USD'), 985);
      expect(read.changeOf('USD'), 5);
      expect(read.changeOf('USDT'), 0);
      expect(read.changeOf('CAD'), null);
      // Sin el día de ayer no se inventa la comparación.
      final gap = feed(today, {
        '2026-12-20': {'USD': 900},
        '2026-12-23': {'USD': 985},
      });
      expect(gap.changeOf('USD'), null);
    });

    test('pone solas sus tasas sin tocar las demás', () async {
      final s = emptyStore();
      await s.setRate('USD', 400);
      await s.setRate('CAD', 600);
      await s.applyFeed(feed(today, days));
      expect(s.rateOf('USD'), 985);
      expect(s.rateOf('EUR'), 1040);
      expect(s.rateOf('CAD'), 600);
      expect(s.isAutoRate('USD'), true);
      expect(s.isAutoRate('CAD'), false);
      // Una más vieja que la guardada no la pisa.
      await s.applyFeed(
        feed(today.subtract(const Duration(days: 1)), {
          '2026-12-22': {'USD': 1},
        }),
      );
      expect(s.rateOf('USD'), 985);
    });

    test('apagado respeta las tuyas y al encender las cambia', () async {
      final s = emptyStore();
      await s.setRate('USD', 400);
      await s.setAutoRates(false);
      await s.applyFeed(feed(today, days));
      expect(s.rateOf('USD'), 400);
      expect(s.data.feed!.rateOf('USD'), 985);
      await s.setAutoRates(true);
      expect(s.rateOf('USD'), 985);
    });

    test('se guardan en el respaldo', () async {
      final s = emptyStore();
      await s.applyFeed(feed(today, days));
      await s.setAutoRates(false);
      await s.updateSettings((v) => v.ratesOpen = true);
      final back = Store.parseBackup(s.exportJson());
      expect(back.settings.autoRates, false);
      expect(back.settings.ratesOpen, true);
      expect(back.feed!.changeOf('EUR'), -10);
      expect(back.feed!.takenAt, today);
    });

    test('dice por qué no las trae', () async {
      Future<RatesException> failure(http.Client client) async {
        try {
          await fetchRates(client: client);
        } on RatesException catch (e) {
          return e;
        }
        throw StateError('debía fallar');
      }

      final noKey = await failure(
        MockClient((_) async => http.Response('{"error":"sin_clave"}', 503)),
      );
      expect(noKey.message, contains('todavía no tiene la clave'));
      final offline = await failure(
        MockClient((_) async => throw http.ClientException('sin red')),
      );
      expect(offline.message, contains('Revisa tu internet'));
    });
  });

  test('sin llegar al Worker, las tasas salen de la copia de GitHub', () async {
    final asked = <String>[];
    final feed = await fetchRates(
      client: MockClient((request) async {
        asked.add('${request.url}');
        if ('${request.url}' == ratesUrl) {
          throw http.ClientException('bloqueado');
        }
        return http.Response(
          '{"actualizada":"2026-12-23T12:00:00Z",'
          '"historial":[{"dia":"2026-12-23","tasas":{"USD":985}}]}',
          200,
        );
      }),
    );
    expect(feed.rateOf('USD'), 985);
    expect(asked, ratesSources);
  });

  test('si el Worker responde no se pide la copia', () async {
    var asked = 0;
    await fetchRates(
      client: MockClient((_) async {
        asked++;
        return http.Response(
          '{"actualizada":"2026-12-23T12:00:00Z",'
          '"historial":[{"dia":"2026-12-23","tasas":{"USD":985}}]}',
          200,
        );
      }),
    );
    expect(asked, 1);
  });

  test('solo avisa de versiones posteriores', () {
    expect(isNewer('v1.0.10', '1.0.9'), true);
    expect(isNewer('v1.1.0', '1.0.9'), true);
    expect(isNewer('v1.0.6', '1.0.6'), false);
    expect(isNewer('v1.0.0+1', '1.0.0'), false);
    expect(isNewer('v1.0.5', '1.0.6'), false);
  });

  // En Android 8+ el icono de @mipmap es un XML adaptable y <bitmap> no puede
  // leerlo: la app se cerraba al abrir.
  test('la pantalla de arranque no usa <bitmap>', () {
    for (final folder in ['drawable', 'drawable-v21']) {
      final xml = File('android/app/src/main/res/$folder/launch_background.xml')
          .readAsStringSync();
      final tags = xml.replaceAll(RegExp('<!--.*?-->', dotAll: true), '');
      expect(tags, isNot(contains('<bitmap')), reason: folder);
    }
  });

  group('categorías y selección', () {
    test('ocultar y ordenar se guarda, sin perder historial', () async {
      final s = await demoStore();
      final before = s.categoriesOf(income: false).map((c) => c.id).toList();
      final incomes = s.categoriesOf(income: true).map((c) => c.id).toList();

      await s.moveCategory(income: false, from: 2, to: 0);
      final after = s.categoriesOf(income: false).map((c) => c.id).toList();
      expect(after.first, before[2]);
      expect(after.toSet(), before.toSet());
      expect(s.categoriesOf(income: true).map((c) => c.id), incomes);

      final agro = s.category('agro')!;
      await s.toggleCategory(agro);
      expect(
        s.visibleCategories(income: false).map((c) => c.id),
        isNot(contains('agro')),
      );
      expect(
        s.visibleCategories(income: false, keep: 'agro').map((c) => c.id),
        contains('agro'),
      );
      expect(Category.fromJson(agro.toJson()).hidden, true);

      final other = s.category('other_expense')!;
      await s.toggleCategory(other);
      expect(other.hidden, false);
    });

    test('restablecer devuelve las de la app sin perder historial', () async {
      final s = await demoStore();
      final original = s.categoriesOf(income: false).map((c) => c.id).toList();
      await s.saveCategory(
        Category(
          id: 'mia',
          name: 'Panadería',
          isIncome: false,
          icon: 'bread',
          color: 0,
        ),
      );
      final tx = s.data.txs.firstWhere((t) => t.type == TxType.expense);
      tx.categoryId = 'mia';
      await s.moveCategory(income: false, from: 3, to: 0);
      await s.toggleCategory(s.category('bodega')!);
      s.category('agro')!.name = 'Otro nombre';
      await s.deleteCategory(s.category('mipyme')!);

      await s.resetCategories();

      expect(s.visibleCategories(income: false).map((c) => c.id), original);
      expect(s.category('agro')!.name, 'Agro');
      expect(s.category('mia')!.hidden, true);
      expect(tx.categoryId, 'mia');
    });

    test('borrar varios movimientos y deshacer', () async {
      final s = await demoStore();
      final all = [...s.data.txs];
      int total() =>
          s.data.accounts.fold(0, (sum, a) => sum + s.balanceOf(a.id));
      final before = total();
      await s.deleteTxs(all.take(3).toList());
      expect(s.data.txs.length, all.length - 3);
      await s.restoreTxs(all.take(3).toList());
      expect(s.data.txs.length, all.length);
      expect(total(), before);
    });

    test('cada icono para elegir está en un solo grupo', () {
      final grouped = [for (final g in iconGroups.values) ...g];
      expect(grouped.length, grouped.toSet().length);
      expect(grouped.toSet(), categoryIcons.keys.toSet());
    });
  });

  group('descuento al pagar', () {
    Recurring nauta() => Recurring(
      id: 'n',
      name: 'Nauta Hogar',
      isIncome: false,
      amount: 138000,
      accountId: 'card',
      categoryId: 'phone',
      frequency: Frequency.monthly,
      nextDate: today,
    );

    Future<Store> withCard() async {
      final s = emptyStore();
      await s.saveAccount(
        account(
          'card',
          'Tarjeta',
          'CUP',
          initial: 1200000,
          kind: AccountKind.card,
        ),
      );
      return s;
    }

    test('el porciento se recupera del dinero sin decimales sobrantes', () {
      expect(discountOf(138000, 10), 13800);
      expect(percentOf(13800, 138000), 10);
      // 99.99 al 10 % redondea el descuento, no el porciento.
      expect(discountOf(9999, 10), 1000);
      expect(percentOf(1000, 9999), 10);
      expect(percentOf(250, 10000), 2.5);
      expect(percentOf(0, 10000), 0);
    });

    test('solo sale lo pagado y el porciento se recuerda', () async {
      final s = await withCard();
      final r = nauta();
      await s.saveRecurring(r);
      await s.registerRecurring(r, discount: 10);

      final paid = s.data.txs.single;
      expect(paid.amount, 124200);
      expect(paid.discount, 13800);
      expect(s.balanceOf('card'), 1200000 - 124200);
      expect(r.discount, 10);
      expect(r.amount, 138000, reason: 'la factura no cambia');
      expect(r.expected, 124200);
      expect(Tx.fromJson(paid.toJson()).discount, 13800);
      expect(Recurring.fromJson(r.toJson()).discount, 10);
    });

    test('una factura distinta ese mes no cambia la de siempre', () async {
      final s = await withCard();
      final r = nauta();
      await s.saveRecurring(r);
      await s.registerRecurring(r, amount: 10000, discount: 10);
      expect(s.data.txs.single.amount, 9000);
      expect(r.amount, 138000);
    });

    test('lo pendiente se calcula con el descuento', () async {
      final s = await withCard();
      await s.saveRecurring(nauta()..discount = 10);
      expect(s.freeMoney.fixed, 124200);
    });

    test('lo de antes se lee sin descuento', () {
      final r = Recurring.fromJson(nauta().toJson());
      expect(r.discount, 0);
      expect(r.expected, 138000);
      expect(Tx.fromJson(tx(TxType.expense, 100, 'card').toJson()).discount, 0);
    });
  });
}
