import 'models.dart';
import 'store.dart';

/// Días de calendario entre dos fechas, sin que el horario de verano reste uno.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// El dinero con el que se puede comprar y lo que ya tiene destino.
class FreeMoney {
  const FreeMoney({
    required this.cash,
    required this.fixed,
    required this.parts,
    required this.savings,
    required this.days,
    required this.until,
    required this.payday,
  });

  final int cash;

  /// Pagos fijos que vencen antes de [until].
  final int fixed;

  /// Lo que queda por gastar de lo repartido a comida y demás.
  final int parts;

  /// Ahorro apartado que sigue en las billeteras.
  final int savings;

  /// Días que faltan para [until].
  final int days;
  final DateTime until;

  /// [until] es un cobro y no el fin de mes.
  final bool payday;

  int get free => cash - fixed - parts - savings;

  /// Lo libre por día si se gasta [spend] de una vez.
  int perDay([int spend = 0]) {
    final left = free - spend;
    return left <= 0 ? 0 : left ~/ days;
  }
}

/// Cómo termina el mes si se sigue al mismo ritmo.
class Projection {
  const Projection({
    required this.today,
    required this.history,
    required this.future,
    required this.payments,
    required this.cash,
    required this.incomes,
    required this.fixed,
    required this.rate,
    required this.observed,
  });

  final DateTime today;

  /// El dinero al acabar cada día, del 1 a hoy.
  final List<int> history;

  /// Lo que se espera desde mañana hasta fin de mes.
  final List<int> future;

  /// Días del mes en que toca un pago fijo.
  final Set<int> payments;

  final int cash;

  /// Cobros y pagos fijos que faltan este mes.
  final int incomes;
  final int fixed;

  /// Gasto de un día corriente, sacado de [observed] días anotados.
  final int rate;
  final int observed;

  int get days => future.length;
  int get lastDay => today.day + days;
  int get daily => rate * days;
  int get end => cash + incomes - fixed - daily;

  /// El primer día en que el dinero no alcanza.
  int? get runsOut {
    if (cash < 0) return today.day;
    for (var i = 0; i < future.length; i++) {
      if (future[i] < 0) return today.day + 1 + i;
    }
    return end < 0 ? today.day : null;
  }

  /// Lo que faltaría en el peor día.
  int get short {
    var lowest = end;
    for (final v in future) {
      if (v < lowest) lowest = v;
    }
    return lowest < 0 ? -lowest : 0;
  }

  /// Lo más que se puede gastar al día para llegar.
  int get maxDaily {
    final left = cash + incomes - fixed;
    return left <= 0 || days == 0 ? 0 : left ~/ days;
  }
}

extension Planning on Store {
  /// Las billeteras con las que se paga: en CUP y sin el saldo del móvil, que
  /// no sirve para comprar.
  List<Account> get cashAccounts => [
    for (final a in data.accounts)
      if (a.currency == 'CUP' && a.kind != AccountKind.mobile) a,
  ];

  bool isCash(String? id) => cashAccounts.any((a) => a.id == id);

  int get cash => totalOf(cashAccounts);

  /// Las fechas de [r] que faltan antes de [until]. Lo atrasado cuenta una sola
  /// vez, por muchas fechas que hayan pasado.
  List<DateTime> pendingDates(Recurring r, DateTime until) {
    final today = dayOf(now());
    final result = <DateTime>[];
    var date = dayOf(r.nextDate);
    if (date.isBefore(today)) {
      result.add(date);
      while (date.isBefore(today)) {
        date = r.following(date);
      }
    }
    while (date.isBefore(until) && result.length < 62) {
      result.add(date);
      date = r.following(date);
    }
    return result;
  }

  /// Los pagos fijos por hacer antes de [until], en orden.
  List<({Recurring item, DateTime date})> pendingPayments(DateTime until) => [
    for (final r in data.recurring)
      if (!r.isIncome && isCash(r.accountId))
        for (final date in pendingDates(r, until)) (item: r, date: date),
  ]..sort((a, b) => a.date.compareTo(b.date));

  /// Hasta cuándo tiene que durar el dinero: el próximo cobro o fin de mes.
  DateTime get horizon => nextPayday ?? DateTime(now().year, now().month + 1);

  Plan? get activePlan {
    final plan = data.plan;
    return plan == null || !dayOf(now()).isBefore(plan.until) ? null : plan;
  }

  /// Lo gastado desde que se hizo el reparto en una categoría, sin contar los
  /// pagos fijos, que van aparte.
  int spentSince(Plan plan, String categoryId) => data.txs.fold(
    0,
    (sum, t) =>
        t.type == TxType.expense &&
            t.categoryId == categoryId &&
            t.recurringId == null &&
            !t.date.isBefore(plan.date)
        ? sum + (cupValue(t) ?? 0)
        : sum,
  );

  int partLeft(Plan plan, PlanPart part) {
    final id = part.categoryId;
    if (id == null) return part.amount;
    final left = part.amount - spentSince(plan, id);
    return left < 0 ? 0 : left;
  }

  /// Pagos fijos del reparto ya anotados.
  int fixedPaid(Plan plan) => data.txs.fold(
    0,
    (sum, t) =>
        t.type == TxType.expense &&
            t.recurringId != null &&
            !t.date.isBefore(plan.date)
        ? sum + (cupValue(t) ?? 0)
        : sum,
  );

  /// Lo gastado de la parte libre: lo que no es pago fijo ni de otra parte.
  int freeSpent(Plan plan) {
    final taken = {for (final p in plan.parts) p.categoryId};
    var total = 0;
    for (final t in data.txs) {
      if (t.type != TxType.expense ||
          t.recurringId != null ||
          t.date.isBefore(plan.date)) {
        continue;
      }
      final value = cupValue(t) ?? 0;
      if (!taken.contains(t.categoryId)) {
        total += value;
      }
    }
    // Pasarse en una parte también sale de lo libre.
    for (final p in plan.parts) {
      final id = p.categoryId;
      if (id == null) continue;
      final over = spentSince(plan, id) - p.amount;
      if (over > 0) total += over;
    }
    return total;
  }

  /// El ahorro apartado: lo de las metas en CUP y lo del reparto sin meta.
  int get reservedSavings {
    final goals = data.goals
        .where((g) => g.currency == 'CUP' && g.saved > 0)
        .fold<int>(0, (sum, g) => sum + g.saved);
    final loose = activePlan?.parts
        .where((p) => p.isSavings && p.goalId == null)
        .fold<int>(0, (sum, p) => sum + p.amount);
    return goals + (loose ?? 0);
  }

  FreeMoney get freeMoney {
    final today = dayOf(now());
    final until = horizon;
    final plan = activePlan;
    return FreeMoney(
      cash: cash,
      fixed: pendingPayments(until).fold(0, (sum, p) => sum + p.item.expected),
      parts: plan == null
          ? 0
          : plan.parts
                .where((p) => !p.isSavings)
                .fold(0, (sum, p) => sum + partLeft(plan, p)),
      savings: reservedSavings,
      days: daysBetween(today, until),
      until: until,
      payday: nextPayday != null,
    );
  }

  /// Pesos que se pueden gastar cada día hasta el próximo cobro (o hasta fin de
  /// mes si no hay ingresos fijos), sin tocar los pagos fijos ni el ahorro.
  ({int perDay, int days, bool payday}) get dailyAllowance {
    final money = freeMoney;
    final left = money.cash - money.fixed - money.savings;
    return (
      perDay: left <= 0 ? 0 : left ~/ money.days,
      days: money.days,
      payday: money.payday,
    );
  }

  /// Lo que un movimiento suma o resta al dinero con el que se paga.
  int _cashChange(Tx t, Set<String> ids) {
    var change = 0;
    if (ids.contains(t.accountId)) {
      change += switch (t.type) {
        TxType.income || TxType.moneyIn => t.amount,
        TxType.expense || TxType.moneyOut || TxType.transfer => -t.amount,
      };
    }
    if (t.type == TxType.transfer && ids.contains(t.toAccountId)) {
      change += t.toAmount ?? t.amount;
    }
    return change;
  }

  Projection get projection {
    final today = dayOf(now());
    final ids = {for (final a in cashAccounts) a.id};
    final end = DateTime(today.year, today.month + 1);
    final lastDay = daysBetween(today, end) + today.day - 1;

    // El ritmo sale del gasto corriente de los últimos 30 días.
    final from = DateTime(today.year, today.month, today.day - 29);
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    bool isFixed(Tx t) =>
        t.recurringId != null ||
        data.recurring.any(
          (r) => r.name == t.note && r.categoryId == t.categoryId,
        );
    var spent = 0;
    DateTime? first;
    for (final t in data.txs) {
      if (t.date.isBefore(from) || !t.date.isBefore(tomorrow)) continue;
      // Lo que se lleva anotando marca cuántos días hay que promediar.
      if (first == null || t.date.isBefore(first)) first = t.date;
      if (t.type == TxType.expense &&
          ids.contains(t.accountId) &&
          !isFixed(t)) {
        spent += cupValue(t) ?? 0;
      }
    }
    final observed = first == null ? 0 : daysBetween(first, today) + 1;
    final rate = observed == 0 ? 0 : spent ~/ observed;

    // Lo que falta del mes, día a día. Lo atrasado se cuenta para mañana.
    final incomeOn = <int, int>{}, paymentOn = <int, int>{};
    var incomes = 0, fixed = 0;
    final payments = <int>{};
    for (final r in data.recurring) {
      if (!ids.contains(r.accountId)) continue;
      for (final date in pendingDates(r, end)) {
        // Un cobro atrasado no se da por seguro.
        if (r.isIncome && date.isBefore(today)) continue;
        final day = date.isAfter(today) ? date.day : today.day + 1;
        if (r.isIncome) {
          incomes += r.amount;
          incomeOn[day] = (incomeOn[day] ?? 0) + r.amount;
        } else {
          fixed += r.expected;
          paymentOn[day] = (paymentOn[day] ?? 0) + r.expected;
          if (day <= lastDay) payments.add(day);
        }
      }
    }

    final now_ = cash;
    final history = List<int>.filled(today.day, 0);
    var value = now_;
    final changes = <int, int>{};
    var later = 0;
    for (final t in data.txs) {
      if (t.date.isBefore(DateTime(today.year, today.month))) continue;
      if (!t.date.isBefore(tomorrow)) {
        later += _cashChange(t, ids);
      } else {
        changes[t.date.day] = (changes[t.date.day] ?? 0) + _cashChange(t, ids);
      }
    }
    value -= later;
    for (var day = today.day; day >= 1; day--) {
      history[day - 1] = value;
      value -= changes[day] ?? 0;
    }

    final future = <int>[];
    var next = now_;
    for (var day = today.day + 1; day <= lastDay; day++) {
      next += (incomeOn[day] ?? 0) - (paymentOn[day] ?? 0) - rate;
      future.add(next);
    }

    return Projection(
      today: today,
      history: history,
      future: future,
      payments: payments,
      cash: now_,
      incomes: incomes,
      fixed: fixed,
      rate: rate,
      observed: observed,
    );
  }
}
