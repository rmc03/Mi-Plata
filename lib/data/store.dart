import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import 'models.dart';
import 'rates_feed.dart';
import 'seed.dart';
import 'storage.dart';

/// Totales de un período. Si no se filtra por moneda, los importes están en
/// centavos de CUP.
class Stats {
  int income = 0;
  int expense = 0;

  /// Movimientos sin tasa de cambio, que no entran en los totales en CUP.
  int unconverted = 0;
  final Map<String, int> incomeByCategory = {};
  final Map<String, int> expenseByCategory = {};

  int get balance => income - expense;

  void _add(bool isIncome, String categoryId, int value) {
    final map = isIncome ? incomeByCategory : expenseByCategory;
    map[categoryId] = (map[categoryId] ?? 0) + value;
    if (isIncome) {
      income += value;
    } else {
      expense += value;
    }
  }
}

DateTime monthStart(DateTime d) => DateTime(d.year, d.month);
DateTime addMonths(DateTime d, int n) => DateTime(d.year, d.month + n);
DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
bool sameMonth(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month;

class Store extends ChangeNotifier {
  Store(this._storage, this.data, {DateTime Function()? clock})
    : now = clock ?? DateTime.now {
    if (data.categories.isEmpty) data.categories.addAll(defaultCategories());
    _sort();
  }

  static Future<Store> open(Storage storage) async =>
      Store(storage, await storage.load());

  final Storage _storage;
  AppData data;
  final DateTime Function() now;

  /// Último error al guardar, o null si todo está guardado.
  String? saveError;

  Map<String, int>? _balances;

  void _sort() => data.txs.sort((a, b) => b.date.compareTo(a.date));

  Future<void> _commit() async {
    _balances = null;
    _sort();
    notifyListeners();
    try {
      await _storage.save(data);
      if (saveError != null) {
        saveError = null;
        notifyListeners();
      }
    } catch (e) {
      saveError = '$e';
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------- consultas

  Settings get settings => data.settings;

  /// Las archivadas reaparecen si un cambio en su historial les deja saldo.
  List<Account> get accounts =>
      data.accounts.where((a) => !a.archived || balanceOf(a.id) != 0).toList();

  /// Las billeteras en orden. Las tarjetas y cuentas de una misma moneda van
  /// en un grupo, porque entre todas son la transferencia en esa moneda.
  List<List<Account>> get groupedAccounts {
    final result = <List<Account>>[];
    final transfers = <String, List<Account>>{};
    for (final a in accounts) {
      final group = a.kind.isTransfer ? transfers[a.currency] : null;
      if (group != null) {
        group.add(a);
      } else {
        result.add([a]);
        if (a.kind.isTransfer) transfers[a.currency] = result.last;
      }
    }
    return result;
  }

  int totalOf(List<Account> group) =>
      group.fold(0, (sum, a) => sum + balanceOf(a.id));

  Account? account(String? id) =>
      data.accounts.where((a) => a.id == id).firstOrNull;

  Category? category(String? id) =>
      data.categories.where((c) => c.id == id).firstOrNull;

  List<Category> categoriesOf({required bool income}) =>
      data.categories.where((c) => c.isIncome == income).toList();

  /// Las que se ofrecen al anotar, en el orden elegido. [keep] se incluye
  /// aunque esté oculta, para no perderla al editar algo que ya la usa.
  List<Category> visibleCategories({required bool income, String? keep}) => [
    for (final c in categoriesOf(income: income))
      if (!c.hidden || c.id == keep) c,
  ];

  /// "Otros" no se puede ocultar: siempre queda dónde anotar.
  static bool canHide(Category c) =>
      c.id != otherIncomeId && c.id != otherExpenseId;

  Future<void> toggleCategory(Category category) {
    if (!canHide(category)) return Future.value();
    category.hidden = !category.hidden;
    return _commit();
  }

  /// Vuelve a las de la app: nombres, iconos, orden y ninguna oculta. Las
  /// creadas a mano quedan ocultas al final, sin perder su historial.
  Future<void> resetCategories() {
    final defaults = defaultCategories();
    final ids = {for (final c in defaults) c.id};
    final own = [
      for (final c in data.categories)
        if (!ids.contains(c.id)) c..hidden = true,
    ];
    data.categories
      ..clear()
      ..addAll(defaults)
      ..addAll(own);
    return _commit();
  }

  /// Mueve una categoría dentro de las de su tipo. [to] es la posición final.
  Future<void> moveCategory({
    required bool income,
    required int from,
    required int to,
  }) {
    final list = categoriesOf(income: income);
    list.insert(to, list.removeAt(from));
    var next = 0;
    for (var i = 0; i < data.categories.length; i++) {
      if (data.categories[i].isIncome == income) {
        data.categories[i] = list[next++];
      }
    }
    return _commit();
  }

  Map<String, int> get balances {
    if (_balances != null) return _balances!;
    final result = {for (final a in data.accounts) a.id: a.initial};
    void add(String? id, int value) {
      if (id != null && result.containsKey(id)) {
        result[id] = result[id]! + value;
      }
    }

    for (final t in data.txs) {
      switch (t.type) {
        case TxType.income || TxType.moneyIn:
          add(t.accountId, t.amount);
        case TxType.expense || TxType.moneyOut:
          add(t.accountId, -t.amount);
        case TxType.transfer:
          add(t.accountId, -t.amount);
          add(t.toAccountId, t.toAmount ?? t.amount);
      }
    }
    return _balances = result;
  }

  int balanceOf(String accountId) => balances[accountId] ?? 0;

  /// Lo que entró y salió de una billetera en un mes, contando lo que se pasó
  /// entre billeteras. Los ajustes no cuentan.
  ({int inflow, int outflow}) accountFlow(String accountId, DateTime month) {
    var inflow = 0, outflow = 0;
    for (final t in data.txs) {
      if (t.ref == TxRef.adjustment ||
          t.date.year != month.year ||
          t.date.month != month.month) {
        continue;
      }
      if (t.accountId == accountId) {
        switch (t.type) {
          case TxType.income || TxType.moneyIn:
            inflow += t.amount;
          case TxType.expense || TxType.moneyOut || TxType.transfer:
            outflow += t.amount;
        }
      }
      if (t.type == TxType.transfer && t.toAccountId == accountId) {
        inflow += t.toAmount ?? t.amount;
      }
    }
    return (inflow: inflow, outflow: outflow);
  }

  /// Saldo sumado de todas las billeteras de cada moneda.
  Map<String, int> get balanceByCurrency {
    final result = <String, int>{};
    for (final a in data.accounts) {
      result[a.currency] = (result[a.currency] ?? 0) + balanceOf(a.id);
    }
    return result;
  }

  /// CUP por 1 unidad. El saldo del móvil, mientras no se le ponga tasa, vale
  /// lo mismo que el CUP.
  double? rateOf(String currency) => switch (currency) {
    'CUP' => 1,
    'Saldo' => data.rates[currency]?.value ?? 1,
    _ => data.rates[currency]?.value,
  };

  /// Monedas con saldo que no tienen tasa definida.
  List<String> get missingRates {
    final used = <String>{
      for (final a in accounts) a.currency,
      for (final e in balanceByCurrency.entries)
        if (e.value != 0) e.key,
    };
    return used.where((c) => rateOf(c) == null).toList();
  }

  /// Convierte con las tasas actuales. Devuelve null si falta alguna.
  int? convert(int amount, String from, String to) {
    if (from == to) return amount;
    final a = rateOf(from), b = rateOf(to);
    if (a == null || b == null) return null;
    return (amount * a / b).round();
  }

  /// Patrimonio en la moneda pedida (solo lo que tiene tasa).
  int? netWorth(String currency) {
    if (rateOf(currency) == null) return null;
    var total = 0;
    for (final e in balanceByCurrency.entries) {
      total += convert(e.value, e.key, currency) ?? 0;
    }
    return total;
  }

  /// Próxima fecha de cobro según los ingresos fijos, o null si no hay.
  DateTime? get nextPayday {
    final today = dayOf(now());
    DateTime? best;
    // Lo que se cobra casi a diario no marca un plazo: se cuenta hasta fin de
    // mes.
    for (final r in data.recurring.where((r) => r.isIncome && !r.isFrequent)) {
      var copy = Recurring(
        id: r.id,
        name: r.name,
        isIncome: true,
        amount: r.amount,
        accountId: r.accountId,
        categoryId: r.categoryId,
        frequency: r.frequency,
        nextDate: r.nextDate,
        anchorDay: r.anchorDay,
        every: r.every,
        unit: r.unit,
      );
      while (!dayOf(copy.nextDate).isAfter(today)) {
        copy.nextDate = copy.following();
      }
      final date = dayOf(copy.nextDate);
      if (best == null || date.isBefore(best)) best = date;
    }
    return best;
  }

  /// Cuánto vale en CUP el saldo de cada moneda, solo lo positivo y con tasa.
  Map<String, int> get composition => {
    for (final e in balanceByCurrency.entries)
      if ((convert(e.value, e.key, 'CUP') ?? 0) > 0)
        e.key: convert(e.value, e.key, 'CUP')!,
  };

  double? rateForTx(Tx t) =>
      t.currency == 'CUP' ? 1 : t.rate ?? rateOf(t.currency);

  int? cupValue(Tx t) {
    final rate = rateForTx(t);
    return rate == null ? null : (t.amount * rate).round();
  }

  /// Ingresos y gastos entre [from] (incluido) y [to] (excluido). Con
  /// [accounts], solo lo que salió o entró por esas billeteras.
  Stats stats(
    DateTime from,
    DateTime to, {
    String? currency,
    Set<String>? accounts,
  }) {
    final s = Stats();
    for (final t in data.txs) {
      if (t.date.isBefore(from) || !t.date.isBefore(to)) continue;
      if (currency != null && t.currency != currency) continue;
      if (accounts != null && !accounts.contains(t.accountId)) continue;

      var amount = t.amount;
      late final bool isIncome;
      late final String categoryId;
      switch (t.type) {
        case TxType.income:
          isIncome = true;
          categoryId = t.categoryId ?? otherIncomeId;
        case TxType.expense:
          isIncome = false;
          categoryId = t.categoryId ?? otherExpenseId;
        case TxType.transfer:
          // Entre billeteras de la misma moneda, lo que no llega es comisión.
          final received = t.toAmount ?? t.amount;
          final sameCurrency =
              t.toCurrency == null || t.toCurrency == t.currency;
          if (!sameCurrency || received == t.amount) continue;
          isIncome = received > t.amount;
          categoryId = isIncome ? otherIncomeId : feesId;
          amount = (received - t.amount).abs();
        case TxType.moneyIn || TxType.moneyOut:
          continue;
      }

      if (currency == null) {
        final rate = rateForTx(t);
        if (rate == null) {
          s.unconverted++;
          continue;
        }
        amount = (amount * rate).round();
      }
      s._add(isIncome, categoryId, amount);
    }
    return s;
  }

  Stats monthStats(DateTime month, {String? currency, Set<String>? accounts}) =>
      stats(
        monthStart(month),
        addMonths(month, 1),
        currency: currency,
        accounts: accounts,
      );

  /// Gastado este mes en una categoría, en centavos de CUP.
  int spentOn(String categoryId, DateTime month) =>
      monthStats(month).expenseByCategory[categoryId] ?? 0;

  List<Recurring> get sortedRecurring =>
      [...data.recurring]..sort((a, b) => a.nextDate.compareTo(b.nextDate));

  /// Pagos fijos vencidos o que vencen en los próximos [days] días.
  List<Recurring> dueRecurring({int days = 7}) {
    // Por calendario y no por horas, para que no falle con el horario de verano.
    final today = now();
    final limit = DateTime(today.year, today.month, today.day + days + 1);
    return sortedRecurring.where((r) => r.nextDate.isBefore(limit)).toList();
  }

  /// El pago o cobro fijo que parece ser este movimiento anotado a mano: la
  /// misma billetera y categoría, y ya toca o falta poco.
  Recurring? pendingFor(Tx tx) {
    if (tx.type != TxType.expense && tx.type != TxType.income) return null;
    for (final r in sortedRecurring) {
      // Lo casi diario no se adelanta: el de mañana es otro.
      final early = r.isFrequent ? 0 : 3;
      final limit = DateTime(tx.date.year, tx.date.month, tx.date.day + early);
      if (r.isIncome == (tx.type == TxType.income) &&
          r.accountId == tx.accountId &&
          r.categoryId == tx.categoryId &&
          !dayOf(r.nextDate).isAfter(limit)) {
        return r;
      }
    }
    return null;
  }

  // -------------------------------------------------------------- movimientos

  /// Lo que anotó otra persona en una billetera compartida solo lo cambia ella.
  bool isLocked(Tx t) =>
      t.author != null && account(t.accountId)?.shareId != null;

  /// Guarda los cambios que se hicieron directamente sobre [data] al
  /// sincronizar.
  Future<void> commitSync() => _commit();

  Future<void> saveTx(Tx tx) {
    data.txs.removeWhere((t) => t.id == tx.id);
    data.txs.add(tx);
    return _commit();
  }

  Future<void> deleteTx(Tx tx) => deleteTxs([tx]);

  /// Borra varios movimientos de una vez.
  Future<void> deleteTxs(List<Tx> txs) {
    final ids = {
      for (final t in txs)
        if (!isLocked(t)) t.id,
    };
    data.txs.removeWhere((t) => ids.contains(t.id));
    for (final d in data.debts) {
      d.payments.removeWhere((p) => ids.contains(p.txId));
    }
    return _commit();
  }

  /// Deshace [deleteTx].
  Future<void> restoreTx(Tx tx) => restoreTxs([tx]);

  Future<void> restoreTxs(List<Tx> txs) {
    for (final tx in txs) {
      if (tx.ref == TxRef.debtPayment) {
        final debt = data.debts.where((d) => d.id == tx.refId).firstOrNull;
        debt?.payments.add(
          Entry(id: newId(), amount: tx.amount, date: tx.date, txId: tx.id),
        );
      }
      data.txs.removeWhere((t) => t.id == tx.id);
      data.txs.add(tx);
    }
    return _commit();
  }

  // --------------------------------------------------------------- billeteras

  Future<void> saveAccount(Account account) {
    final i = data.accounts.indexWhere((a) => a.id == account.id);
    if (i < 0) {
      data.accounts.add(account);
    } else {
      data.accounts[i] = account;
    }
    return _commit();
  }

  bool accountHasHistory(String id) =>
      data.txs.any((t) => t.accountId == id || t.toAccountId == id);

  /// Borra la billetera si nunca se usó; si tiene historial la archiva, lo que
  /// solo se permite con saldo en cero. Devuelve false si no se pudo.
  Future<bool> removeAccount(String id) async {
    // Primero hay que dejar de compartirla.
    if (account(id)?.shareId != null) return false;
    if (accountHasHistory(id)) {
      if (balanceOf(id) != 0) return false;
      account(id)!.archived = true;
    } else {
      data.accounts.removeWhere((a) => a.id == id);
    }
    data.recurring.removeWhere((r) => r.accountId == id);
    await _commit();
    return true;
  }

  /// Iguala el saldo de la billetera al dinero real que hay.
  Future<void> adjustBalance(String accountId, int realBalance) async {
    final a = account(accountId);
    if (a == null) return;
    final diff = realBalance - balanceOf(accountId);
    if (diff == 0) return;
    await saveTx(
      Tx(
        id: newId(),
        type: diff > 0 ? TxType.moneyIn : TxType.moneyOut,
        amount: diff.abs(),
        accountId: accountId,
        currency: a.currency,
        rate: rateOf(a.currency),
        date: now(),
        note: 'Ajuste de dinero',
        ref: TxRef.adjustment,
      ),
    );
  }

  // --------------------------------------------------------------- categorías

  Future<void> saveCategory(Category category) {
    final i = data.categories.indexWhere((c) => c.id == category.id);
    if (i < 0) {
      data.categories.add(category);
    } else {
      data.categories[i] = category;
    }
    return _commit();
  }

  Future<void> deleteCategory(Category category) {
    if (protectedCategories.contains(category.id)) return Future.value();
    final fallback = category.isIncome ? otherIncomeId : otherExpenseId;
    for (final t in data.txs) {
      if (t.categoryId == category.id) t.categoryId = fallback;
    }
    for (final r in data.recurring) {
      if (r.categoryId == category.id) r.categoryId = fallback;
    }
    data.budgets.remove(category.id);
    data.plan?.parts.removeWhere((p) => p.categoryId == category.id);
    data.planParts.removeWhere((p) => p.categoryId == category.id);
    data.categories.removeWhere((c) => c.id == category.id);
    return _commit();
  }

  // ------------------------------------------------------ presupuestos, metas

  Future<void> setBudget(String categoryId, int? limit) {
    if (limit == null || limit <= 0) {
      data.budgets.remove(categoryId);
    } else {
      data.budgets[categoryId] = limit;
    }
    return _commit();
  }

  Future<void> saveGoal(Goal goal) {
    final i = data.goals.indexWhere((g) => g.id == goal.id);
    if (i < 0) {
      data.goals.add(goal);
    } else {
      data.goals[i] = goal;
    }
    return _commit();
  }

  Future<void> addToGoal(Goal goal, int amount) {
    goal.entries.add(Entry(id: newId(), amount: amount, date: now()));
    return _commit();
  }

  Future<void> deleteGoal(Goal goal) {
    data.goals.removeWhere((g) => g.id == goal.id);
    return _commit();
  }

  // ------------------------------------------------------------------- deudas

  /// Si se indica [accountId] el dinero del préstamo entra (yo debo) o sale
  /// (me deben) de esa billetera.
  Future<void> addDebt(Debt debt, {String? accountId}) {
    data.debts.add(debt);
    final a = account(accountId);
    if (a != null) {
      data.txs.add(
        Tx(
          id: newId(),
          type: debt.iOwe ? TxType.moneyIn : TxType.moneyOut,
          amount: debt.amount,
          accountId: a.id,
          currency: a.currency,
          rate: rateOf(a.currency),
          date: debt.date,
          note: debt.iOwe
              ? 'Préstamo de ${debt.person}'
              : 'Préstamo a ${debt.person}',
          ref: TxRef.debt,
          refId: debt.id,
        ),
      );
    }
    return _commit();
  }

  Future<void> payDebt(Debt debt, int amount, {String? accountId}) {
    final value = min(amount, debt.pending);
    if (value <= 0) return Future.value();
    final entry = Entry(id: newId(), amount: value, date: now());
    final a = account(accountId);
    if (a != null) {
      final tx = Tx(
        id: newId(),
        type: debt.iOwe ? TxType.moneyOut : TxType.moneyIn,
        amount: value,
        accountId: a.id,
        currency: a.currency,
        rate: rateOf(a.currency),
        date: entry.date,
        note: debt.iOwe ? 'Pago a ${debt.person}' : 'Cobro de ${debt.person}',
        ref: TxRef.debtPayment,
        refId: debt.id,
      );
      entry.txId = tx.id;
      data.txs.add(tx);
    }
    debt.payments.add(entry);
    return _commit();
  }

  /// Borra la deuda y los movimientos que generó.
  Future<void> deleteDebt(Debt debt) {
    data.debts.removeWhere((d) => d.id == debt.id);
    data.txs.removeWhere(
      (t) =>
          t.refId == debt.id &&
          (t.ref == TxRef.debt || t.ref == TxRef.debtPayment),
    );
    return _commit();
  }

  // -------------------------------------------------------------- pagos fijos

  Future<void> saveRecurring(Recurring r) {
    final i = data.recurring.indexWhere((e) => e.id == r.id);
    if (i < 0) {
      data.recurring.add(r);
    } else {
      data.recurring[i] = r;
    }
    return _commit();
  }

  Future<void> deleteRecurring(Recurring r) {
    data.recurring.removeWhere((e) => e.id == r.id);
    return _commit();
  }

  /// Anota el pago de hoy y pasa a la próxima fecha. [amount] es la factura de
  /// esta vez si no es la de siempre; [discount], el porciento que te quitaron,
  /// que se recuerda para la próxima. Sin él no se pregunta ni se descuenta.
  Future<void> registerRecurring(Recurring r, {int? amount, double? discount}) {
    final a = account(r.accountId);
    if (a == null) return Future.value();
    final bill = amount ?? r.amount;
    final off = discountOf(bill, discount ?? 0);
    if (discount != null) r.discount = discount;
    data.txs.add(
      Tx(
        id: newId(),
        type: r.isIncome ? TxType.income : TxType.expense,
        amount: bill - off,
        discount: off,
        accountId: a.id,
        currency: a.currency,
        rate: rateOf(a.currency),
        categoryId: r.categoryId,
        date: now(),
        note: r.name,
        recurringId: r.id,
      ),
    );
    r.nextDate = r.following();
    return _commit();
  }

  Future<void> skipRecurring(Recurring r) {
    r.nextDate = r.following();
    return _commit();
  }

  // ------------------------------------------------------------------ reparto

  /// Guarda el reparto y pone en las metas lo que cambió respecto a él mismo.
  /// [remember] deja sus partes para proponerlas la próxima vez.
  Future<void> savePlan(Plan plan, {required bool remember}) {
    final old = data.plan?.date == plan.date ? data.plan : null;
    Map<String, int> toGoals(Plan? p) {
      final result = <String, int>{};
      for (final part in p?.parts ?? const <PlanPart>[]) {
        final id = part.goalId;
        if (id != null) result[id] = (result[id] ?? 0) + part.amount;
      }
      return result;
    }

    final before = toGoals(old), after = toGoals(plan);
    for (final goal in data.goals) {
      var change = (after[goal.id] ?? 0) - (before[goal.id] ?? 0);
      if (change < -goal.saved) change = -goal.saved;
      if (change != 0) {
        goal.entries.add(Entry(id: newId(), amount: change, date: now()));
      }
    }
    data.plan = plan;
    data.planParts = remember
        ? [for (final p in plan.parts) PlanPart.fromJson(p.toJson())]
        : [];
    return _commit();
  }

  /// Deja de seguir el reparto. Lo que ya fue a una meta se queda en ella.
  Future<void> removePlan() {
    data.plan = null;
    return _commit();
  }

  Future<void> addWish(Wish wish) {
    data.wishes
      ..removeWhere((w) => w.date.isBefore(dayOf(now())))
      ..add(wish);
    return _commit();
  }

  // -------------------------------------------------------- tasas y ajustes

  Future<void> setRate(String currency, double value) {
    if (currency == 'CUP' || value <= 0) return Future.value();
    data.rates[currency] = Rate(value, now());
    return _commit();
  }

  Future<void> updateSettings(void Function(Settings s) change) {
    change(data.settings);
    return _commit();
  }

  /// Guarda lo traído de elTOQUE y, si así se quiere, pone sus tasas. Los
  /// movimientos ya anotados conservan la de su día.
  Future<void> applyFeed(RateFeed feed) {
    final old = data.feed;
    if (old != null && feed.takenAt.isBefore(old.takenAt)) {
      return Future.value();
    }
    data.feed = feed;
    if (data.settings.autoRates) _useFeed();
    return _commit();
  }

  Future<void> setAutoRates(bool value) {
    data.settings.autoRates = value;
    if (value) _useFeed();
    return _commit();
  }

  /// La pone elTOQUE: no se escribe a mano.
  bool isAutoRate(String currency) =>
      settings.autoRates && data.feed?.rateOf(currency) != null;

  void _useFeed() {
    final feed = data.feed;
    if (feed == null) return;
    for (final c in Currency.all.skip(1)) {
      final value = feed.rateOf(c.code);
      if (value != null) data.rates[c.code] = Rate(value, feed.takenAt);
    }
  }

  static String _hash(String pin, String salt) {
    var bytes = utf8.encode('$salt:$pin');
    for (var i = 0; i < 5000; i++) {
      bytes = Uint8List.fromList(sha256.convert(bytes).bytes);
    }
    return base64Encode(bytes);
  }

  Future<void> setPin(String? pin) {
    return updateSettings((s) {
      if (pin == null) {
        s.pinHash = null;
        s.pinSalt = null;
      } else {
        final random = Random.secure();
        s.pinSalt = base64Encode(List.generate(16, (_) => random.nextInt(256)));
        s.pinHash = _hash(pin, s.pinSalt!);
      }
    });
  }

  bool checkPin(String pin) =>
      settings.pinHash == null ||
      _hash(pin, settings.pinSalt!) == settings.pinHash;

  // ----------------------------------------------------------------- respaldo

  /// Copia completa en texto, sin el PIN.
  String exportJson() {
    final json = data.toJson();
    json['settings'] = data.settings.toJson()
      ..remove('pinHash')
      ..remove('pinSalt');
    // La sesión no va en el respaldo.
    json.remove('cloud');
    return const JsonEncoder.withIndent(' ').convert(json);
  }

  /// Lee un respaldo sin aplicarlo. Lanza [FormatException] si no sirve.
  static AppData parseBackup(String text) {
    try {
      final clean = text.startsWith('\uFEFF') ? text.substring(1) : text;
      return AppData.fromJson(jsonDecode(clean) as Map<String, dynamic>);
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('El archivo está dañado o incompleto');
    }
  }

  /// Sustituye todos los datos, conservando el PIN actual.
  Future<void> restore(AppData backup) {
    backup.settings.pinHash = data.settings.pinHash;
    backup.settings.pinSalt = data.settings.pinSalt;
    backup.settings.onboarded = true;
    // La sesión sigue; lo compartido se vuelve a comparar desde el principio.
    backup.cloud = data.cloud;
    backup.cloud?.cursors.clear();
    backup.cloud?.sent.clear();
    if (backup.categories.isEmpty) {
      backup.categories.addAll(defaultCategories());
    }
    data = backup;
    return _commit();
  }

  Future<void> wipe() {
    data = AppData(categories: defaultCategories());
    return _commit();
  }

  String exportCsv() {
    String cell(Object? value) {
      var text = value?.toString() ?? '';
      // Evita que la hoja de cálculo interprete el texto como fórmula.
      if (text.startsWith(RegExp(r'[=+\-@]'))) text = "'$text";
      return '"${text.replaceAll('"', '""')}"';
    }

    String money(int? cents) =>
        cents == null ? '' : (cents / 100).toStringAsFixed(2);

    final rows = <String>[
      [
        'Fecha',
        'Tipo',
        'Categoría',
        'Billetera',
        'Monto',
        'Moneda',
        'Tasa CUP',
        'Monto en CUP',
        'Destino',
        'Monto recibido',
        'Nota',
      ].map(cell).join(','),
      for (final t in data.txs)
        [
          t.date.toIso8601String().substring(0, 10),
          t.type.label,
          category(t.categoryId)?.name,
          account(t.accountId)?.name,
          money(t.amount),
          t.currency,
          rateForTx(t),
          money(cupValue(t)),
          account(t.toAccountId)?.name,
          money(t.toAmount),
          t.note,
        ].map(cell).join(','),
    ];
    // La marca inicial hace que Excel reconozca los acentos.
    return '\uFEFF${rows.join('\r\n')}\r\n';
  }
}
