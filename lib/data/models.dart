/// Modelos de datos. Todo el dinero se guarda como enteros en centavos.
library;

import 'rates_feed.dart';

int _idCounter = 0;

String newId() {
  _idCounter = (_idCounter + 1) % 1000;
  return '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-$_idCounter';
}

class Currency {
  const Currency(this.code, this.name);

  final String code;
  final String name;

  static const cup = Currency('CUP', 'Peso cubano');

  static const all = [
    cup,
    // Lo que hay en el móvil no vale lo mismo que el peso: tiene su tasa.
    Currency('Saldo', 'Saldo móvil'),
    Currency('USD', 'Dólar estadounidense'),
    Currency('EUR', 'Euro'),
    // En la calle no se cambia igual que el dólar en efectivo.
    Currency('Zelle', 'Dólar por Zelle'),
    Currency('Bizum', 'Euro por Bizum'),
    Currency('Clásica', 'Tarjeta Clásica'),
    Currency('MLC', 'Moneda libremente convertible'),
    Currency('USDT', 'Tether (cripto)'),
    Currency('CAD', 'Dólar canadiense'),
    Currency('MXN', 'Peso mexicano'),
  ];

  static Currency of(String code) =>
      all.firstWhere((c) => c.code == code, orElse: () => cup);
}

enum AccountKind {
  cash('Efectivo'),
  card('Tarjeta'),
  bank('Cuenta bancaria'),
  wallet('Billetera digital'),
  mobile('Saldo móvil');

  const AccountKind(this.label);
  final String label;

  /// Se paga por transferencia, que es donde hacen descuento.
  bool get takesDiscount => this == card || this == bank || this == wallet;

  /// Su dinero se mueve por transferencia.
  bool get isTransfer => this == card || this == bank;
}

enum TxType {
  income('Ingreso'),
  expense('Gasto'),
  transfer('Transferencia'),

  /// Dinero que entra o sale sin ser ingreso ni gasto (préstamos, ajustes).
  moneyIn('Entrada'),
  moneyOut('Salida');

  const TxType(this.label);
  final String label;
}

/// Origen de un movimiento generado por otra función de la app.
/// [move]: la mitad de una transferencia que se ve en una billetera compartida.
enum TxRef { debt, debtPayment, adjustment, move }

enum Frequency {
  daily('Cada día'),
  weekly('Cada semana'),
  biweekly('Cada 15 días'),
  monthly('Cada mes'),
  yearly('Cada año'),

  /// Cada tantos días, semanas o meses.
  custom('Personalizado');

  const Frequency(this.label);
  final String label;
}

enum RepeatUnit {
  days('día', 'días'),
  weeks('semana', 'semanas'),
  months('mes', 'meses');

  const RepeatUnit(this.one, this.many);
  final String one;
  final String many;
}

DateTime _date(Object? v) => DateTime.parse(v as String);
DateTime? _dateOrNull(Object? v) => v == null ? null : _date(v);
int _int(Object? v) => (v as num).toInt();
int? _intOrNull(Object? v) => v == null ? null : _int(v);
T _enum<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.firstWhere((e) => e.name == name, orElse: () => fallback);

/// Lo que quita un descuento del [percent] % sobre [amount] centavos.
int discountOf(int amount, double percent) => (amount * percent / 100).round();

/// El porciento que dio [discount] sobre [amount], sin los decimales que solo
/// vienen del redondeo.
double percentOf(int discount, int amount) {
  if (discount <= 0 || amount <= 0) return 0;
  final exact = discount * 100 / amount;
  for (var decimals = 0; decimals <= 2; decimals++) {
    final percent = double.parse(exact.toStringAsFixed(decimals));
    if (discountOf(amount, percent) == discount) return percent;
  }
  return exact;
}

class Account {
  Account({
    required this.id,
    required this.name,
    required this.currency,
    required this.kind,
    required this.color,
    this.initial = 0,
    this.archived = false,
    this.shareId,
    this.guest = false,
    this.code,
    List<String>? people,
  }) : people = people ?? [];

  factory Account.fromJson(Map<String, dynamic> j) => Account(
    id: j['id'] as String,
    name: j['name'] as String,
    currency: j['currency'] as String,
    kind: _enum(AccountKind.values, j['kind'], AccountKind.cash),
    color: _int(j['color']),
    initial: _int(j['initial'] ?? 0),
    archived: j['archived'] as bool? ?? false,
    shareId: j['shareId'] as String?,
    guest: j['guest'] as bool? ?? false,
    code: j['code'] as String?,
    people: [...?(j['people'] as List?)?.cast<String>()],
  );

  final String id;
  String name;
  String currency;
  AccountKind kind;
  int color;
  int initial;
  bool archived;

  /// El número de la billetera en el servidor, si está compartida; [guest] si
  /// es de otra persona, [code] el de invitación y [people] con quién.
  String? shareId;
  bool guest;
  String? code;
  List<String> people;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'currency': currency,
    'kind': kind.name,
    'color': color,
    'initial': initial,
    'archived': archived,
    'shareId': ?shareId,
    if (guest) 'guest': true,
    'code': ?code,
    if (people.isNotEmpty) 'people': people,
  };
}

class Category {
  Category({
    required this.id,
    required this.name,
    required this.isIncome,
    required this.icon,
    required this.color,
    this.hidden = false,
  });

  factory Category.fromJson(Map<String, dynamic> j) => Category(
    id: j['id'] as String,
    name: j['name'] as String,
    isIncome: j['isIncome'] as bool,
    icon: j['icon'] as String,
    color: _int(j['color']),
    hidden: j['hidden'] as bool? ?? false,
  );

  final String id;
  String name;
  bool isIncome;
  String icon;
  int color;

  /// Ya no se ofrece al anotar, pero su historial se conserva.
  bool hidden;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'isIncome': isIncome,
    'icon': icon,
    'color': color,
    if (hidden) 'hidden': true,
  };
}

class Tx {
  Tx({
    required this.id,
    required this.type,
    required this.amount,
    required this.accountId,
    required this.currency,
    required this.date,
    this.categoryId,
    this.toAccountId,
    this.toAmount,
    this.toCurrency,
    this.rate,
    this.note = '',
    this.ref,
    this.refId,
    this.recurringId,
    this.discount = 0,
    this.author,
  });

  factory Tx.fromJson(Map<String, dynamic> j) => Tx(
    id: j['id'] as String,
    type: TxType.values.byName(j['type'] as String),
    amount: _int(j['amount']),
    accountId: j['accountId'] as String,
    currency: j['currency'] as String,
    date: _date(j['date']),
    categoryId: j['categoryId'] as String?,
    toAccountId: j['toAccountId'] as String?,
    toAmount: _intOrNull(j['toAmount']),
    toCurrency: j['toCurrency'] as String?,
    rate: (j['rate'] as num?)?.toDouble(),
    note: j['note'] as String? ?? '',
    ref: j['ref'] == null
        ? null
        : _enum(TxRef.values, j['ref'], TxRef.adjustment),
    refId: j['refId'] as String?,
    recurringId: j['recurringId'] as String?,
    discount: _int(j['discount'] ?? 0),
    author: j['author'] as String?,
  );

  final String id;
  TxType type;
  int amount;
  String accountId;
  String currency;
  DateTime date;
  String? categoryId;
  String? toAccountId;
  int? toAmount;
  String? toCurrency;

  /// CUP por 1 unidad de [currency] el día del movimiento.
  double? rate;
  String note;
  TxRef? ref;
  String? refId;

  /// El pago fijo que lo anotó.
  String? recurringId;

  /// Lo que te descontaron al pagar, en centavos. [amount] es lo que salió de
  /// verdad.
  int discount;

  /// Quién lo anotó, si fue otra persona en una billetera compartida.
  String? author;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'amount': amount,
    'accountId': accountId,
    'currency': currency,
    'date': date.toIso8601String(),
    'categoryId': ?categoryId,
    'toAccountId': ?toAccountId,
    'toAmount': ?toAmount,
    'toCurrency': ?toCurrency,
    'rate': ?rate,
    if (note.isNotEmpty) 'note': note,
    'ref': ?ref?.name,
    'refId': ?refId,
    'recurringId': ?recurringId,
    if (discount > 0) 'discount': discount,
    'author': ?author,
  };
}

/// La sesión para compartir y hasta dónde se ha sincronizado.
class Cloud {
  Cloud({
    required this.userId,
    required this.name,
    required this.email,
    required this.refreshToken,
    Map<String, int>? cursors,
    Map<String, String>? sent,
  }) : cursors = cursors ?? {},
       sent = sent ?? {};

  factory Cloud.fromJson(Map<String, dynamic> j) => Cloud(
    userId: j['userId'] as String,
    name: j['name'] as String,
    email: j['email'] as String,
    refreshToken: j['refreshToken'] as String?,
    cursors: {
      for (final e in (j['cursors'] as Map<String, dynamic>? ?? {}).entries)
        e.key: _int(e.value),
    },
    sent: {...?(j['sent'] as Map<String, dynamic>?)?.cast<String, String>()},
  );

  final String userId;
  final String name;
  final String email;

  /// Null cuando la sesión caducó y hay que volver a entrar.
  String? refreshToken;

  /// Por billetera, el último cambio recibido.
  final Map<String, int> cursors;

  /// La huella de cada cosa tal como está en el servidor, para saber qué
  /// cambió aquí desde entonces.
  final Map<String, String> sent;

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'name': name,
    'email': email,
    'refreshToken': ?refreshToken,
    'cursors': cursors,
    'sent': sent,
  };
}

/// Aporte (positivo) o retiro (negativo) de una meta, o pago de una deuda.
class Entry {
  Entry({
    required this.id,
    required this.amount,
    required this.date,
    this.txId,
  });

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
    id: j['id'] as String,
    amount: _int(j['amount']),
    date: _date(j['date']),
    txId: j['txId'] as String?,
  );

  final String id;
  final int amount;
  final DateTime date;
  String? txId;

  Map<String, dynamic> toJson() => {
    'id': id,
    'amount': amount,
    'date': date.toIso8601String(),
    'txId': ?txId,
  };
}

List<Entry> _entries(Object? v) => [
  for (final e in (v as List? ?? const []))
    Entry.fromJson(e as Map<String, dynamic>),
];

class Goal {
  Goal({
    required this.id,
    required this.name,
    required this.currency,
    required this.target,
    required this.icon,
    required this.color,
    this.deadline,
    List<Entry>? entries,
  }) : entries = entries ?? [];

  factory Goal.fromJson(Map<String, dynamic> j) => Goal(
    id: j['id'] as String,
    name: j['name'] as String,
    currency: j['currency'] as String,
    target: _int(j['target']),
    icon: j['icon'] as String,
    color: _int(j['color']),
    deadline: _dateOrNull(j['deadline']),
    entries: _entries(j['entries']),
  );

  final String id;
  String name;
  String currency;
  int target;
  String icon;
  int color;
  DateTime? deadline;
  final List<Entry> entries;

  int get saved => entries.fold(0, (sum, e) => sum + e.amount);
  double get progress => target <= 0 ? 0 : (saved / target).clamp(0, 1);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'currency': currency,
    'target': target,
    'icon': icon,
    'color': color,
    'deadline': ?deadline?.toIso8601String(),
    'entries': [for (final e in entries) e.toJson()],
  };
}

class Debt {
  Debt({
    required this.id,
    required this.iOwe,
    required this.person,
    required this.currency,
    required this.amount,
    required this.date,
    this.due,
    this.note = '',
    List<Entry>? payments,
  }) : payments = payments ?? [];

  factory Debt.fromJson(Map<String, dynamic> j) => Debt(
    id: j['id'] as String,
    iOwe: j['iOwe'] as bool,
    person: j['person'] as String,
    currency: j['currency'] as String,
    amount: _int(j['amount']),
    date: _date(j['date']),
    due: _dateOrNull(j['due']),
    note: j['note'] as String? ?? '',
    payments: _entries(j['payments']),
  );

  final String id;

  /// true: yo debo. false: me deben.
  bool iOwe;
  String person;
  String currency;
  int amount;
  DateTime date;
  DateTime? due;
  String note;
  final List<Entry> payments;

  int get paid => payments.fold(0, (sum, e) => sum + e.amount);
  int get pending => (amount - paid).clamp(0, amount);
  bool get settled => pending == 0;

  Map<String, dynamic> toJson() => {
    'id': id,
    'iOwe': iOwe,
    'person': person,
    'currency': currency,
    'amount': amount,
    'date': date.toIso8601String(),
    'due': ?due?.toIso8601String(),
    'note': note,
    'payments': [for (final e in payments) e.toJson()],
  };
}

class Recurring {
  Recurring({
    required this.id,
    required this.name,
    required this.isIncome,
    required this.amount,
    required this.accountId,
    required this.categoryId,
    required this.frequency,
    required this.nextDate,
    int? anchorDay,
    this.every = 1,
    this.unit = RepeatUnit.days,
    this.discount = 0,
  }) : anchorDay = anchorDay ?? nextDate.day;

  factory Recurring.fromJson(Map<String, dynamic> j) => Recurring(
    id: j['id'] as String,
    name: j['name'] as String,
    isIncome: j['isIncome'] as bool,
    amount: _int(j['amount']),
    accountId: j['accountId'] as String,
    categoryId: j['categoryId'] as String,
    frequency: _enum(Frequency.values, j['frequency'], Frequency.monthly),
    nextDate: _date(j['nextDate']),
    anchorDay: _intOrNull(j['anchorDay']),
    every: (_intOrNull(j['every']) ?? 1).clamp(1, 999),
    unit: _enum(RepeatUnit.values, j['unit'], RepeatUnit.days),
    discount: (j['discount'] as num? ?? 0).toDouble(),
  );

  final String id;
  String name;
  bool isIncome;
  int amount;
  String accountId;
  String categoryId;
  Frequency frequency;
  DateTime nextDate;

  /// Día del mes original, para que un pago del 31 no se quede en el 28.
  int anchorDay;

  /// Solo con [Frequency.custom]: cada cuántas [unit].
  int every;
  RepeatUnit unit;

  /// El porciento de descuento: el que se le puso o el de la última vez que se
  /// pagó.
  double discount;

  /// Lo que se espera que salga (o entre): la factura menos ese descuento.
  int get expected => amount - discountOf(amount, discount);

  /// Cómo se repite, en palabras.
  String get repeatLabel => frequency != Frequency.custom
      ? frequency.label
      : every == 1
      ? 'Cada ${unit.one}'
      : 'Cada $every ${unit.many}';

  /// Se repite más seguido que una vez por semana.
  bool get isFrequent =>
      frequency == Frequency.daily ||
      frequency == Frequency.custom && unit == RepeatUnit.days && every < 7;

  /// La fecha que sigue a [from]; sin él, a la próxima.
  DateTime following([DateTime? from]) {
    final d = from ?? nextDate;
    DateTime sameDayIn(int year, int month) {
      final last = DateTime(year, month + 1, 0).day;
      return DateTime(year, month, anchorDay > last ? last : anchorDay);
    }

    DateTime after(int days) => DateTime(d.year, d.month, d.day + days);

    return switch (frequency) {
      Frequency.daily => after(1),
      Frequency.custom => switch (unit) {
        RepeatUnit.days => after(every),
        RepeatUnit.weeks => after(7 * every),
        RepeatUnit.months => sameDayIn(d.year, d.month + every),
      },
      Frequency.weekly => DateTime(d.year, d.month, d.day + 7),
      Frequency.biweekly => DateTime(d.year, d.month, d.day + 15),
      Frequency.monthly => sameDayIn(d.year, d.month + 1),
      Frequency.yearly => sameDayIn(d.year + 1, d.month),
    };
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'isIncome': isIncome,
    'amount': amount,
    'accountId': accountId,
    'categoryId': categoryId,
    'frequency': frequency.name,
    'nextDate': nextDate.toIso8601String(),
    'anchorDay': anchorDay,
    if (discount > 0) 'discount': discount,
    if (frequency == Frequency.custom) ...{'every': every, 'unit': unit.name},
  };
}

/// Una parte del reparto: comida u otra categoría, o ahorro.
class PlanPart {
  PlanPart({this.categoryId, this.goalId, required this.amount});

  factory PlanPart.fromJson(Map<String, dynamic> j) => PlanPart(
    categoryId: j['categoryId'] as String?,
    goalId: j['goalId'] as String?,
    amount: _int(j['amount']),
  );

  /// Sin categoría es ahorro.
  final String? categoryId;

  /// La meta a la que va el ahorro, si va a una.
  final String? goalId;

  /// En centavos de CUP.
  int amount;

  bool get isSavings => categoryId == null;

  Map<String, dynamic> toJson() => {
    'categoryId': ?categoryId,
    'goalId': ?goalId,
    'amount': amount,
  };
}

/// Cómo se repartió un cobro, hasta que llegue el siguiente.
class Plan {
  Plan({
    required this.date,
    required this.until,
    required this.total,
    required this.fixed,
    required this.parts,
  });

  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
    date: _date(j['date']),
    until: _date(j['until']),
    total: _int(j['total']),
    fixed: _int(j['fixed']),
    parts: _list(j['parts'], PlanPart.fromJson),
  );

  final DateTime date;

  /// Día en que deja de valer.
  final DateTime until;

  /// Lo repartido y lo separado para pagos fijos, en centavos de CUP.
  final int total;
  final int fixed;
  final List<PlanPart> parts;

  /// Lo que no tiene destino.
  int get free =>
      total - fixed - parts.fold<int>(0, (sum, p) => sum + p.amount);

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'until': until.toIso8601String(),
    'total': total,
    'fixed': fixed,
    'parts': [for (final p in parts) p.toJson()],
  };
}

/// Algo que se quiere comprar y todavía no alcanza.
class Wish {
  Wish({required this.id, required this.name, required this.date});

  factory Wish.fromJson(Map<String, dynamic> j) => Wish(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    date: _date(j['date']),
  );

  final String id;
  final String name;

  /// Cuándo avisar: el día del cobro.
  final DateTime date;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'date': date.toIso8601String(),
  };
}

class Rate {
  Rate(this.value, this.updated);

  factory Rate.fromJson(Map<String, dynamic> j) =>
      Rate((j['value'] as num).toDouble(), _date(j['updated']));

  /// CUP por 1 unidad.
  final double value;
  final DateTime updated;

  Map<String, dynamic> toJson() => {
    'value': value,
    'updated': updated.toIso8601String(),
  };
}

class Settings {
  Settings({
    this.name = '',
    this.theme = 'dark',
    this.palette = 'billete',
    this.pinHash,
    this.pinSalt,
    this.hideBalances = false,
    this.onboarded = false,
    this.displayCurrency = 'CUP',
    this.lastBackup,
    this.reminders = true,
    this.reminderHour = 9,
    this.dailyReminder = false,
    this.dailyHour = 20,
    this.phrases = true,
    this.phraseHour = 13,
    this.askedNotifications = false,
    this.vibration = true,
    this.installGuideSeen = false,
    this.showIncome = true,
    this.showExpense = true,
    this.showDaily = true,
    this.showOutlook = true,
    this.offerPlan = true,
    this.autoRates = true,
    this.ratesOpen = false,
    this.whereOpen = true,
    this.filterCurrency,
    this.filterKind,
    this.filterAccount,
    this.updateTag,
    this.updateChecked,
    this.updateSnooze,
  });

  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
    name: j['name'] as String? ?? '',
    theme: j['theme'] as String? ?? 'dark',
    palette: j['palette'] as String? ?? 'billete',
    pinHash: j['pinHash'] as String?,
    pinSalt: j['pinSalt'] as String?,
    hideBalances: j['hideBalances'] as bool? ?? false,
    onboarded: j['onboarded'] as bool? ?? false,
    displayCurrency: j['displayCurrency'] as String? ?? 'CUP',
    lastBackup: _dateOrNull(j['lastBackup']),
    reminders: j['reminders'] as bool? ?? true,
    reminderHour: _intOrNull(j['reminderHour']) ?? 9,
    dailyReminder: j['dailyReminder'] as bool? ?? false,
    dailyHour: _intOrNull(j['dailyHour']) ?? 20,
    phrases: j['phrases'] as bool? ?? true,
    phraseHour: _intOrNull(j['phraseHour']) ?? 13,
    askedNotifications: j['askedNotifications'] as bool? ?? false,
    vibration: j['vibration'] as bool? ?? true,
    installGuideSeen: j['installGuideSeen'] as bool? ?? false,
    showIncome: j['showIncome'] as bool? ?? true,
    showExpense: j['showExpense'] as bool? ?? true,
    showDaily: j['showDaily'] as bool? ?? true,
    showOutlook: j['showOutlook'] as bool? ?? true,
    offerPlan: j['offerPlan'] as bool? ?? true,
    autoRates: j['autoRates'] as bool? ?? true,
    ratesOpen: j['ratesOpen'] as bool? ?? false,
    whereOpen: j['whereOpen'] as bool? ?? true,
    filterCurrency: j['filterCurrency'] as String?,
    filterKind: j['filterKind'] as String?,
    filterAccount: j['filterAccount'] as String?,
    updateTag: j['updateTag'] as String?,
    updateChecked: _dateOrNull(j['updateChecked']),
    updateSnooze: _dateOrNull(j['updateSnooze']),
  );

  String name;
  String theme;

  /// El color de la app.
  String palette;
  String? pinHash;
  String? pinSalt;
  bool hideBalances;
  bool onboarded;
  String displayCurrency;
  DateTime? lastBackup;

  /// Avisos de pagos fijos, deudas, metas y respaldo.
  bool reminders;
  int reminderHour;

  /// Aviso diario para anotar los gastos.
  bool dailyReminder;
  int dailyHour;

  /// Una frase al día según cómo vaya el dinero.
  bool phrases;
  int phraseHour;

  /// Ya se ofreció activar las notificaciones.
  bool askedNotifications;

  bool vibration;

  /// Ya se mostró cómo instalar la web en un iPhone.
  bool installGuideSeen;

  /// Cifras del mes que se muestran en el Resumen.
  bool showIncome;
  bool showExpense;
  bool showDaily;

  /// La tarjeta con el cierre previsto del mes.
  bool showOutlook;

  /// El botón «Repartir» en el aviso al anotar un cobro.
  bool offerPlan;

  /// Traer las tasas de elTOQUE y ponerlas solas.
  bool autoRates;

  /// Las tasas del Resumen desplegadas.
  bool ratesOpen;

  /// La tarjeta «Dónde está» del Resumen desplegada.
  bool whereOpen;

  /// El filtro en que se quedó el Resumen; null, sin filtrar por eso.
  String? filterCurrency;
  String? filterKind;
  String? filterAccount;

  /// La última versión publicada que se vio, si era más nueva que la instalada;
  /// cuándo se preguntó, y hasta cuándo se dejó el aviso para después.
  String? updateTag;
  DateTime? updateChecked;
  DateTime? updateSnooze;

  bool get hasPin => pinHash != null;

  Map<String, dynamic> toJson() => {
    'name': name,
    'theme': theme,
    'palette': palette,
    'pinHash': ?pinHash,
    'pinSalt': ?pinSalt,
    'hideBalances': hideBalances,
    'onboarded': onboarded,
    'displayCurrency': displayCurrency,
    'lastBackup': ?lastBackup?.toIso8601String(),
    'reminders': reminders,
    'reminderHour': reminderHour,
    'dailyReminder': dailyReminder,
    'dailyHour': dailyHour,
    'phrases': phrases,
    'phraseHour': phraseHour,
    'askedNotifications': askedNotifications,
    'vibration': vibration,
    'installGuideSeen': installGuideSeen,
    'showIncome': showIncome,
    'showExpense': showExpense,
    'showDaily': showDaily,
    'showOutlook': showOutlook,
    'offerPlan': offerPlan,
    'autoRates': autoRates,
    'ratesOpen': ratesOpen,
    'whereOpen': whereOpen,
    'filterCurrency': ?filterCurrency,
    'filterKind': ?filterKind,
    'filterAccount': ?filterAccount,
    'updateTag': ?updateTag,
    'updateChecked': ?updateChecked?.toIso8601String(),
    'updateSnooze': ?updateSnooze?.toIso8601String(),
  };
}

List<T> _list<T>(Object? v, T Function(Map<String, dynamic>) from) => [
  for (final e in (v as List? ?? const [])) from(e as Map<String, dynamic>),
];

class AppData {
  AppData({
    Settings? settings,
    List<Account>? accounts,
    List<Category>? categories,
    List<Tx>? txs,
    Map<String, int>? budgets,
    List<Goal>? goals,
    List<Debt>? debts,
    List<Recurring>? recurring,
    Map<String, Rate>? rates,
    this.feed,
    this.cloud,
    this.plan,
    List<PlanPart>? planParts,
    List<Wish>? wishes,
  }) : planParts = planParts ?? [],
       wishes = wishes ?? [],
       settings = settings ?? Settings(),
       accounts = accounts ?? [],
       categories = categories ?? [],
       txs = txs ?? [],
       budgets = budgets ?? {},
       goals = goals ?? [],
       debts = debts ?? [],
       recurring = recurring ?? [],
       rates = rates ?? {};

  /// 2: Zelle pasa a ser una moneda con su propia tasa. 3: el saldo del móvil
  /// también.
  static const schema = 3;

  factory AppData.fromJson(Map<String, dynamic> j) {
    if (j['app'] != 'mi_plata') {
      throw const FormatException('No es un archivo de Mi Plata');
    }
    if (_int(j['schema']) > schema) {
      throw const FormatException(
        'El archivo es de una versión más nueva de Mi Plata',
      );
    }
    final data = AppData(
      settings: Settings.fromJson(j['settings'] as Map<String, dynamic>),
      accounts: _list(j['accounts'], Account.fromJson),
      categories: _list(j['categories'], Category.fromJson),
      txs: _list(j['txs'], Tx.fromJson),
      budgets: {
        for (final e in (j['budgets'] as Map<String, dynamic>? ?? {}).entries)
          e.key: _int(e.value),
      },
      goals: _list(j['goals'], Goal.fromJson),
      debts: _list(j['debts'], Debt.fromJson),
      recurring: _list(j['recurring'], Recurring.fromJson),
      rates: {
        for (final e in (j['rates'] as Map<String, dynamic>? ?? {}).entries)
          e.key: Rate.fromJson(e.value as Map<String, dynamic>),
      },
      feed: RateFeed.tryFromJson(j['feed']),
      cloud: j['cloud'] == null
          ? null
          : Cloud.fromJson(j['cloud'] as Map<String, dynamic>),
      plan: j['plan'] == null
          ? null
          : Plan.fromJson(j['plan'] as Map<String, dynamic>),
      planParts: _list(j['planParts'], PlanPart.fromJson),
      wishes: _list(j['wishes'], Wish.fromJson),
    );
    if (_int(j['schema']) < 2) data._separarZelle();
    if (_int(j['schema']) < 3) data._separarSaldo();
    return data;
  }

  /// Antes las billeteras de Zelle iban como dólares. Pasan a su moneda y
  /// parten de la tasa del dólar, para que el total no cambie de golpe.
  void _separarZelle() {
    final zelle = {
      for (final a in accounts)
        if (a.currency == 'USD' &&
            a.kind != AccountKind.cash &&
            a.name.toLowerCase().contains('zelle'))
          a.id,
    };
    if (zelle.isEmpty) return;
    for (final a in accounts) {
      if (zelle.contains(a.id)) a.currency = 'Zelle';
    }
    for (final t in txs) {
      if (zelle.contains(t.accountId)) t.currency = 'Zelle';
      if (t.toAccountId != null) {
        if (zelle.contains(t.toAccountId)) t.toCurrency = 'Zelle';
        t.toAmount ??= t.amount;
      }
    }
    final usd = rates['USD'];
    if (usd != null) {
      rates.putIfAbsent('Zelle', () => Rate(usd.value, usd.updated));
    }
  }

  /// Antes el saldo del móvil iba como CUP. Pasa a su moneda y, mientras no se
  /// le ponga otra tasa, vale lo mismo, para que el total no cambie.
  void _separarSaldo() {
    // Quien miraba solo el saldo lo sigue mirando.
    if (settings.filterKind == 'mobile') {
      settings
        ..filterKind = null
        ..filterCurrency = 'Saldo';
    }
    final saldo = {
      for (final a in accounts)
        if (a.kind == AccountKind.mobile && a.currency == 'CUP') a.id,
    };
    if (saldo.isEmpty) return;
    for (final a in accounts) {
      if (saldo.contains(a.id)) a.currency = 'Saldo';
    }
    for (final t in txs) {
      final from = saldo.contains(t.accountId);
      if (from) {
        // Valía un CUP el día que se anotó: los informes viejos no cambian.
        t
          ..currency = 'Saldo'
          ..rate = 1;
      }
      if (t.type == TxType.transfer &&
          (from || saldo.contains(t.toAccountId))) {
        final to = accounts.where((a) => a.id == t.toAccountId).firstOrNull;
        t
          ..toCurrency = to?.currency ?? t.toCurrency
          ..toAmount ??= t.amount;
      }
    }
  }

  Settings settings;
  final List<Account> accounts;
  final List<Category> categories;
  final List<Tx> txs;

  /// Límite mensual en centavos de CUP por categoría.
  final Map<String, int> budgets;
  final List<Goal> goals;
  final List<Debt> debts;
  final List<Recurring> recurring;
  final Map<String, Rate> rates;

  /// Lo último que se trajo de elTOQUE.
  RateFeed? feed;

  /// Null si no se ha entrado en ninguna cuenta.
  Cloud? cloud;

  /// El reparto en curso.
  Plan? plan;

  /// Las partes que se vuelven a proponer.
  List<PlanPart> planParts;
  final List<Wish> wishes;

  Map<String, dynamic> toJson() => {
    'app': 'mi_plata',
    'schema': schema,
    'settings': settings.toJson(),
    'accounts': [for (final e in accounts) e.toJson()],
    'categories': [for (final e in categories) e.toJson()],
    'txs': [for (final e in txs) e.toJson()],
    'budgets': budgets,
    'goals': [for (final e in goals) e.toJson()],
    'debts': [for (final e in debts) e.toJson()],
    'recurring': [for (final e in recurring) e.toJson()],
    'plan': ?plan?.toJson(),
    'planParts': [for (final p in planParts) p.toJson()],
    'wishes': [for (final w in wishes) w.toJson()],
    'rates': {for (final e in rates.entries) e.key: e.value.toJson()},
    'feed': ?feed?.toJson(),
    'cloud': ?cloud?.toJson(),
  };
}
