import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mi_plata/data/models.dart';
import 'package:mi_plata/data/storage.dart';
import 'package:mi_plata/data/store.dart';

final today = DateTime(2026, 12, 23, 10);

Store emptyStore() => Store(MemoryStorage(), AppData(), clock: () => today);

Account account(
  String id,
  String name,
  String currency, {
  int initial = 0,
  AccountKind kind = AccountKind.cash,
  int color = 0xFF0F9D76,
}) => Account(
  id: id,
  name: name,
  currency: currency,
  kind: kind,
  color: color,
  initial: initial,
);

Tx tx(
  TxType type,
  int amount,
  String accountId, {
  String currency = 'CUP',
  String? category,
  DateTime? date,
  String? to,
  int? received,
  String? toCurrency,
  double? rate,
  String note = '',
}) => Tx(
  id: newId(),
  type: type,
  amount: amount,
  accountId: accountId,
  currency: currency,
  categoryId: category,
  date: date ?? today,
  toAccountId: to,
  toAmount: received,
  toCurrency: toCurrency,
  rate: rate,
  note: note,
);

/// Datos de ejemplo para recorrer la app.
Future<Store> demoStore() async {
  final s = emptyStore();
  await s.updateSettings((v) {
    v.onboarded = true;
    v.name = 'Dani';
  });
  await s.setRate('USD', 968);
  await s.setRate('EUR', 1010);
  await s.setRate('Clásica', 900);
  await s.saveAccount(
    account('cash', 'Efectivo CUP', 'CUP', initial: 14525000),
  );
  await s.saveAccount(
    account(
      'card',
      'Tarjeta CUP',
      'CUP',
      initial: 8000000,
      kind: AccountKind.card,
      color: 0xFF2E7DD1,
    ),
  );
  await s.saveAccount(
    account('usd', 'Efectivo USD', 'USD', initial: 12000, color: 0xFF6B9E2F),
  );
  await s.saveAccount(
    account(
      'clasica',
      'Tarjeta Clásica',
      'Clásica',
      initial: 4550,
      kind: AccountKind.card,
      color: 0xFF7C5CD6,
    ),
  );

  for (var m = 5; m >= 1; m--) {
    final day = DateTime(2026, 12 - m, 5);
    await s.saveTx(
      tx(
        TxType.income,
        3000000 + m * 100000,
        'card',
        category: 'salary',
        date: day,
      ),
    );
    await s.saveTx(
      tx(
        TxType.expense,
        1800000 + m * 250000,
        'cash',
        category: 'food',
        date: day,
      ),
    );
  }
  Future<void> add(
    TxType type,
    int amount,
    String accountId,
    String category,
    int daysAgo, {
    String note = '',
  }) => s.saveTx(
    tx(
      type,
      amount * 100,
      accountId,
      category: category,
      date: today.subtract(Duration(days: daysAgo)),
      note: note,
    ),
  );
  await add(TxType.income, 38000, 'card', 'salary', 18);
  await add(TxType.income, 25000, 'cash', 'business', 6, note: 'Encargo');
  await add(TxType.expense, 12500, 'cash', 'agro', 0, note: 'Viandas y frijol');
  await add(TxType.expense, 9800, 'card', 'mipyme', 0, note: 'Pollo y aceite');
  await add(TxType.expense, 600, 'cash', 'transport', 1);
  await add(TxType.expense, 1450, 'card', 'power', 2);
  await add(TxType.expense, 360, 'card', 'phone', 3, note: 'Plan de datos');
  await add(TxType.expense, 7000, 'cash', 'health', 8, note: 'Medicinas');
  await add(TxType.expense, 4200, 'cash', 'hygiene', 10);
  await add(TxType.expense, 1800, 'cash', 'bodega', 12);
  await add(TxType.expense, 6500, 'cash', 'leisure', 14);
  await s.saveTx(
    tx(
      TxType.transfer,
      2000,
      'usd',
      currency: 'USD',
      to: 'cash',
      received: 1936000,
      toCurrency: 'CUP',
      rate: 968,
      date: today.subtract(const Duration(days: 4)),
    ),
  );
  await s.saveTx(
    tx(
      TxType.income,
      5000,
      'usd',
      currency: 'USD',
      category: 'remittance',
      rate: 960,
      date: today.subtract(const Duration(days: 5)),
      note: 'Mi hermano',
    ),
  );

  await s.setBudget('agro', 2000000);
  await s.setBudget('mipyme', 900000);
  await s.setBudget('transport', 300000);
  await s.saveGoal(
    Goal(
      id: 'g',
      name: 'Panel solar y batería',
      currency: 'USD',
      target: 80000,
      icon: 'power',
      color: 0xFFE09B1A,
      deadline: DateTime(2027, 8, 1),
    ),
  );
  await s.addToGoal(s.data.goals.first, 26000);
  await s.addDebt(
    Debt(
      id: 'd1',
      iOwe: true,
      person: 'Yusniel',
      currency: 'CUP',
      amount: 1500000,
      date: DateTime(2026, 12, 1),
      due: DateTime(2027, 1, 15),
    ),
    accountId: 'cash',
  );
  await s.payDebt(s.data.debts.first, 500000, accountId: 'cash');
  await s.addDebt(
    Debt(
      id: 'd2',
      iOwe: false,
      person: 'Maylín',
      currency: 'USD',
      amount: 3000,
      date: DateTime(2026, 11, 20),
    ),
  );
  await s.saveRecurring(
    Recurring(
      id: 'r1',
      name: 'Internet Nauta Hogar',
      isIncome: false,
      amount: 150000,
      accountId: 'card',
      categoryId: 'phone',
      frequency: Frequency.monthly,
      nextDate: DateTime(2026, 12, 25),
    ),
  );
  return s;
}

/// Carga las fuentes reales para que las medidas de texto sean las del
/// teléfono.
Future<void> setUpFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  Future<ByteData> read(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());

  final manrope = FontLoader('Manrope');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    manrope.addFont(read('assets/fonts/Manrope-$w.ttf'));
  }
  await manrope.load();
  final lucide = FontLoader('Lucide')
    ..addFont(read('assets/fonts/Lucide-Light.ttf'));
  await lucide.load();

  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        read(
          '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ),
      );
    await icons.load();
  }
}

/// Teléfono pequeño y común (360×690 puntos).
void usePhone(WidgetTester tester, {Size size = const Size(360, 690)}) {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}
