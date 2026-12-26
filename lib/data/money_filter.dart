/// Qué dinero se mira en el Resumen: todo, una moneda, una forma de tenerlo o
/// una sola billetera.
library;

import 'models.dart';

/// Las formas de tener el dinero. Tarjetas y cuentas bancarias son una sola:
/// la transferencia.
enum MoneyKind {
  cash('Efectivo'),
  transfer('Transferencia'),
  wallet('Billetera'),
  mobile('Saldo');

  const MoneyKind(this.label);
  final String label;

  static MoneyKind of(AccountKind kind) => switch (kind) {
    AccountKind.cash => cash,
    AccountKind.card || AccountKind.bank => transfer,
    AccountKind.wallet => wallet,
    AccountKind.mobile => mobile,
  };
}

class MoneyFilter {
  const MoneyFilter({this.currency, this.kind, this.accountId});

  static const all = MoneyFilter();

  /// Null en cada uno: sin filtrar por eso.
  final String? currency;
  final MoneyKind? kind;
  final String? accountId;

  bool get isAll => currency == null && kind == null && accountId == null;

  bool matches(Account a) =>
      (currency == null || a.currency == currency) &&
      (kind == null || MoneyKind.of(a.kind) == kind) &&
      (accountId == null || a.id == accountId);

  /// El mismo filtro, soltando lo que ya no tiene ninguna billetera detrás
  /// porque se borró o cambió de moneda o de tipo.
  MoneyFilter within(List<Account> accounts) {
    for (final filter in [
      this,
      MoneyFilter(currency: currency, kind: kind),
      MoneyFilter(currency: currency),
    ]) {
      if (accounts.any(filter.matches)) return filter;
    }
    return all;
  }

  /// Las monedas en las que hay billeteras, en el orden de siempre.
  static List<String> currenciesOf(List<Account> accounts) => [
    for (final c in Currency.all)
      if (accounts.any((a) => a.currency == c.code)) c.code,
  ];

  /// Las formas en las que se tiene una moneda.
  static List<MoneyKind> kindsOf(List<Account> accounts, String currency) => [
    for (final kind in MoneyKind.values)
      if (accounts.any(
        (a) => a.currency == currency && MoneyKind.of(a.kind) == kind,
      ))
        kind,
  ];

  @override
  bool operator ==(Object other) =>
      other is MoneyFilter &&
      other.currency == currency &&
      other.kind == kind &&
      other.accountId == accountId;

  @override
  int get hashCode => Object.hash(currency, kind, accountId);

  @override
  String toString() => '$currency/${kind?.name}/$accountId';
}
