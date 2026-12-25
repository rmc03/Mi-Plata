import 'package:flutter/widgets.dart';

import '../util/format.dart';
import 'device.dart';
import 'mood.dart';
import 'reminder.dart';
import 'store.dart';

/// Hasta dónde se programa, por si la app tarda en volver a abrirse.
const _horizonDays = 90;

/// Fechas que se programan de un pago que se repite casi a diario.
const _frequentDates = 14;

/// Frases que se dejan programadas, una por día.
const _phraseDays = 14;

/// Android limita las alarmas por app; con estas sobra.
const _maxReminders = 60;

/// Los avisos que tocan según los datos, del más cercano al más lejano.
List<Reminder> plannedReminders(Store store) {
  final settings = store.settings;
  final now = store.now();
  final today = dayOf(now);
  final horizon = DateTime(today.year, today.month, today.day + _horizonDays);
  // Con PIN o saldos ocultos, los avisos no dicen cantidades.
  final private = settings.hasPin || settings.hideBalances;

  DateTime at(DateTime day, int hour) =>
      DateTime(day.year, day.month, day.day, hour);
  DateTime before(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day - days);
  DateTime nextAt(int hour) {
    final candidate = at(today, hour);
    return candidate.isAfter(now)
        ? candidate
        : DateTime(today.year, today.month, today.day + 1, hour);
  }

  String amount(int cents, String currency) =>
      private ? 'Abre Mi Plata para ver el detalle.' : money(cents, currency);

  final list = <Reminder>[];

  if (settings.reminders) {
    final hour = settings.reminderHour;

    /// El aviso de la víspera y el del día; si ya venció, uno más.
    void due(
      String key,
      String channel,
      DateTime date, {
      String? eve,
      required String day,
      required String late,
      required String body,
    }) {
      if (eve != null) {
        list.add(
          Reminder(
            '$key:v:$date',
            at(before(date, 1), hour),
            channel,
            eve,
            body,
          ),
        );
      }
      list.add(Reminder('$key:d:$date', at(date, hour), channel, day, body));
      if (date.isBefore(today)) {
        list.add(
          Reminder(
            '$key:t:$date',
            nextAt(hour),
            channel,
            late,
            'Era para el ${shortDate(date)}. $body',
          ),
        );
      }
    }

    for (final r in store.data.recurring) {
      final account = store.account(r.accountId);
      if (account == null) continue;
      var date = dayOf(r.nextDate);
      final late = r.isIncome
          ? 'Sin anotar el cobro: ${r.name}'
          : 'Pago pendiente: ${r.name}';
      final body = amount(r.expected, account.currency);
      // Lo atrasado se avisa una sola vez, por muchas fechas que hayan pasado.
      if (date.isBefore(today)) {
        list.add(
          Reminder(
            'r:${r.id}:t:$date',
            nextAt(hour),
            'pagos',
            late,
            'Era para el ${shortDate(date)}. $body',
          ),
        );
        while (date.isBefore(today)) {
          date = r.following(date);
        }
      }
      // Si se repite casi a diario, avisar además la víspera sería demasiado.
      final count = r.isFrequent ? _frequentDates : 3;
      for (var i = 0; i < count && date.isBefore(horizon); i++) {
        due(
          'r:${r.id}',
          'pagos',
          date,
          eve: r.isFrequent
              ? null
              : r.isIncome
              ? 'Mañana cobras: ${r.name}'
              : 'Mañana: ${r.name}',
          day: r.isIncome ? 'Hoy cobras: ${r.name}' : 'Hoy toca: ${r.name}',
          late: late,
          body: body,
        );
        date = r.following(date);
      }
    }

    for (final d in store.data.debts) {
      final date = d.due;
      if (date == null || d.settled) continue;
      due(
        'd:${d.id}',
        'deudas',
        dayOf(date),
        eve: d.iOwe
            ? 'Mañana vence tu deuda con ${d.person}'
            : '${d.person} debe pagarte mañana',
        day: d.iOwe
            ? 'Hoy vence tu deuda con ${d.person}'
            : '${d.person} debe pagarte hoy',
        late: d.iOwe
            ? 'Deuda vencida con ${d.person}'
            : '${d.person} no te ha pagado',
        body: amount(d.pending, d.currency),
      );
    }

    for (final g in store.data.goals) {
      final deadline = g.deadline;
      if (deadline == null || g.saved >= g.target) continue;
      final body = private
          ? 'Abre Mi Plata para ver el detalle.'
          : 'Te faltan ${money(g.target - g.saved, g.currency)}.';
      for (final (days, moment) in [(7, 'en una semana'), (0, 'hoy')]) {
        list.add(
          Reminder(
            'g:${g.id}:$days:$deadline',
            at(before(deadline, days), hour),
            'deudas',
            'Tu meta «${g.name}» vence $moment',
            body,
          ),
        );
      }
    }

    for (final w in store.data.wishes) {
      final thing = w.name.isEmpty ? 'la compra' : '«${w.name}»';
      list.add(
        Reminder(
          'w:${w.id}',
          at(dayOf(w.date), hour),
          'deudas',
          '¿Ya da para $thing?',
          'Hoy toca cobro. Revisa «¿Me da?» antes de comprar.',
        ),
      );
    }

    // Un respaldo al mes; sin ninguno, desde mañana.
    if (store.data.txs.isNotEmpty) {
      final last = settings.lastBackup;
      var date = last == null
          ? nextAt(hour)
          : DateTime(last.year, last.month, last.day + 30, hour);
      if (!date.isAfter(now)) date = nextAt(hour);
      list.add(
        Reminder(
          'respaldo',
          date,
          'habitos',
          'Haz un respaldo',
          'Si el teléfono se pierde o se rompe, sin copia pierdes tus datos.',
          everyDays: 30,
        ),
      );
    }
  }

  if (settings.dailyReminder) {
    final noted = store.data.txs.any((t) => dayOf(t.date) == today);
    var first = nextAt(settings.dailyHour);
    if (noted && dayOf(first) == today) {
      first = DateTime(
        today.year,
        today.month,
        today.day + 1,
        settings.dailyHour,
      );
    }
    list.add(
      Reminder(
        'diario',
        first,
        'habitos',
        '¿Anotaste tus gastos de hoy?',
        'Un minuto ahora y las cuentas del mes cuadran.',
        everyDays: 1,
      ),
    );
  }

  if (settings.phrases && settings.onboarded && store.accounts.isNotEmpty) {
    // El tono sale del dinero de ahora; al anotar algo se vuelven a programar.
    final mood = Mood.of(store.netWorth('CUP') ?? 0);
    final first = nextAt(settings.phraseHour);
    for (var i = 0; i < _phraseDays; i++) {
      final date = DateTime(first.year, first.month, first.day + i, first.hour);
      final (title, body) = mood.phraseFor(date);
      list.add(Reminder('frase:$date', date, 'frases', title, body));
    }
  }

  list.removeWhere((r) => !r.when.isAfter(now) || r.when.isAfter(horizon));
  list.sort((a, b) => a.when.compareTo(b.when));
  return list.take(_maxReminders).toList();
}

/// Mantiene los avisos del sistema al día con los datos de la app.
class ReminderSync with WidgetsBindingObserver {
  ReminderSync(this.store);

  final Store store;
  String? _sent;
  Future<void> _last = Future.value();

  void start() {
    if (!Device.supported) return;
    WidgetsBinding.instance.addObserver(this);
    store.addListener(sync);
    sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) sync(force: true);
  }

  /// Una programación detrás de otra, para que no se mezclen.
  Future<void> sync({bool force = false}) => _last = _last
      .then((_) async {
        final plan = plannedReminders(store);
        final signature = [for (final r in plan) r.toJson()].toString();
        if (force || signature != _sent) {
          _sent = signature;
          await Device.schedule(plan);
        }
        // Se pide permiso cuando ya hay un pago o una deuda que avisar. Y una
        // vez a quien ya usaba la app antes de que la bienvenida lo ofreciera.
        final settings = store.settings;
        final upgraded = settings.onboarded && !settings.askedNotifications;
        if (upgraded ||
            plan.any((r) => r.channel == 'pagos' || r.channel == 'deudas')) {
          await Device.requestNotifications(once: true);
        }
        if (upgraded) {
          await store.updateSettings((s) => s.askedNotifications = true);
        }
      })
      .catchError((Object e) => debugPrint('Avisos: $e'));
}
