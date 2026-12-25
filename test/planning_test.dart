import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mi_plata/data/models.dart';
import 'package:mi_plata/data/planning.dart';
import 'package:mi_plata/data/reminders.dart';
import 'package:mi_plata/data/storage.dart';
import 'package:mi_plata/data/store.dart';

import 'support.dart';

/// Hoy es 23 de diciembre: hay 42,600 en pesos, 9,000 de pagos antes del
/// cobro del 1 de enero y se gastan 1,900 al día.
Future<Store> month() async {
  final s = emptyStore();
  await s.setRate('USD', 900);
  await s.saveAccount(account('a', 'Efectivo', 'CUP', initial: 8060000));
  await s.saveAccount(account('u', 'Dólares', 'USD', initial: 20000));
  Recurring fixed(String id, String name, int amount, DateTime date) =>
      Recurring(
        id: id,
        name: name,
        isIncome: name == 'Salario',
        amount: amount,
        accountId: 'a',
        categoryId: name == 'Salario' ? 'salary' : 'home',
        frequency: Frequency.monthly,
        nextDate: date,
      );
  await s.saveRecurring(fixed('s', 'Salario', 6000000, DateTime(2027, 1, 1)));
  await s.saveRecurring(fixed('r', 'Alquiler', 900000, DateTime(2026, 12, 25)));
  // 38,000 entre el 9 y el 23: quince días, 2,533 al día.
  await s.saveTx(
    tx(
      TxType.expense,
      3800000,
      'a',
      category: 'agro',
      date: DateTime(2026, 12, 9),
    ),
  );
  return s;
}

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  test('lo libre descuenta los pagos fijos y el ahorro', () async {
    final s = await month();
    var money = s.freeMoney;
    expect((money.cash, money.fixed, money.free), (4260000, 900000, 3360000));
    expect((money.days, money.payday), (9, true));
    expect(money.perDay(), 3360000 ~/ 9);
    expect(money.perDay(1200000), 2160000 ~/ 9);
    expect(money.perDay(4000000), 0);

    final goal = Goal(
      id: 'g',
      name: 'Baño',
      currency: 'CUP',
      target: 5000000,
      icon: 'home',
      color: 0,
    );
    await s.saveGoal(goal);
    await s.addToGoal(goal, 500000);
    money = s.freeMoney;
    expect((money.savings, money.free), (500000, 2860000));
    expect(s.dailyAllowance.perDay, 2860000 ~/ 9);
  });

  test('el reparto aparta la comida y mueve la meta', () async {
    final s = await month();
    final goal = Goal(
      id: 'g',
      name: 'Baño',
      currency: 'CUP',
      target: 5000000,
      icon: 'home',
      color: 0,
    );
    await s.saveGoal(goal);
    Plan plan(int food, int saving) => Plan(
      date: today,
      until: DateTime(2027, 1, 1),
      total: 6000000,
      fixed: 900000,
      parts: [
        PlanPart(categoryId: 'food', amount: food),
        PlanPart(goalId: 'g', amount: saving),
      ],
    );
    await s.savePlan(plan(2500000, 1000000), remember: true);
    expect(goal.saved, 1000000);
    expect(s.activePlan!.free, 1600000);
    // 42,600 menos alquiler, comida y ahorro: quedan libres 0 o menos.
    expect(s.freeMoney.free, 4260000 - 900000 - 2500000 - 1000000);
    // La comida sigue siendo gasto del día a día.
    expect(s.dailyAllowance.perDay, (4260000 - 900000 - 1000000) ~/ 9);

    await s.saveTx(tx(TxType.expense, 1250000, 'a', category: 'food'));
    expect(s.partLeft(s.activePlan!, s.activePlan!.parts.first), 1250000);
    expect(s.freeMoney.parts, 1250000);
    await s.saveTx(tx(TxType.expense, 300000, 'a', category: 'transport'));
    expect(s.freeSpent(s.activePlan!), 300000);

    // Cambiarlo ajusta la meta por la diferencia, no la suma otra vez.
    await s.savePlan(plan(2500000, 400000), remember: false);
    expect(goal.saved, 400000);
    expect(s.data.planParts, isEmpty);

    await s.removePlan();
    expect(s.activePlan, isNull);
    expect(goal.saved, 400000);
  });

  test('anotar un pago fijo lo marca como pagado en el reparto', () async {
    final s = await month();
    await s.savePlan(
      Plan(
        date: today,
        until: DateTime(2027, 1, 1),
        total: 6000000,
        fixed: 900000,
        parts: [],
      ),
      remember: false,
    );
    await s.registerRecurring(s.data.recurring.firstWhere((r) => r.id == 'r'));
    expect(s.fixedPaid(s.activePlan!), 900000);
    expect(s.freeSpent(s.activePlan!), 0);
    expect(s.freeMoney.fixed, 0);
  });

  test('el reparto deja de valer al llegar el cobro', () async {
    var now = today;
    final s = Store(MemoryStorage(), AppData(), clock: () => now);
    await s.savePlan(
      Plan(
        date: now,
        until: DateTime(2027, 1, 1),
        total: 1,
        fixed: 0,
        parts: [],
      ),
      remember: false,
    );
    expect(s.activePlan, isNotNull);
    now = DateTime(2027, 1, 1, 8);
    expect(s.activePlan, isNull);
  });

  test('la proyección dice con cuánto se termina el mes', () async {
    final s = await month();
    final p = s.projection;
    expect((p.cash, p.fixed, p.incomes), (4260000, 900000, 0));
    expect((p.observed, p.rate), (15, 3800000 ~/ 15));
    expect(p.days, 8);
    expect(p.end, 4260000 - 900000 - p.rate * 8);
    expect(p.future.last, p.end);
    expect(p.history.length, 23);
    expect(p.history.last, 4260000);
    expect(p.history.first, 8060000);
    expect(p.payments, {25});
    expect(p.runsOut, isNull);
  });

  test('y avisa del día en que se acaba', () async {
    final s = await month();
    await s.saveTx(tx(TxType.moneyOut, 3000000, 'a'));
    final p = s.projection;
    expect(p.runsOut, isNotNull);
    expect(p.short, -p.end);
    expect(p.maxDaily, (1260000 - 900000) ~/ 8);
  });

  test('avisa el día del cobro de lo que se quería comprar', () async {
    final s = await month();
    await s.updateSettings((v) => v.onboarded = true);
    await s.addWish(
      Wish(id: 'w', name: 'Ventilador', date: DateTime(2027, 1, 1)),
    );
    final wish = plannedReminders(s).firstWhere((r) => r.key == 'w:w');
    expect(wish.title, '¿Ya da para «Ventilador»?');
    expect(wish.when, DateTime(2027, 1, 1, 9));
  });

  test('todo se conserva en el respaldo', () async {
    final s = await month();
    await s.savePlan(
      Plan(
        date: today,
        until: DateTime(2027, 1, 1),
        total: 6000000,
        fixed: 900000,
        parts: [PlanPart(categoryId: 'food', amount: 100)],
      ),
      remember: true,
    );
    await s.addWish(Wish(id: 'w', name: 'Algo', date: DateTime(2027, 1, 1)));
    await s.registerRecurring(s.data.recurring.firstWhere((r) => r.id == 'r'));
    final back = Store.parseBackup(s.exportJson());
    expect(back.plan!.parts.single.amount, 100);
    expect(back.planParts.single.categoryId, 'food');
    expect(back.wishes.single.name, 'Algo');
    expect(back.txs.where((t) => t.recurringId == 'r'), hasLength(1));
  });
}
