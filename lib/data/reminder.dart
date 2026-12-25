/// Un aviso que el sistema mostrará a su hora.
class Reminder {
  const Reminder(
    this.key,
    this.when,
    this.channel,
    this.title,
    this.body, {
    this.everyDays = 0,
  });

  /// Identifica el aviso entre una programación y la siguiente.
  final String key;
  final DateTime when;

  /// pagos, deudas, habitos o frases (los canales de Android).
  final String channel;
  final String title;
  final String body;

  /// 0: una sola vez.
  final int everyDays;

  /// Número estable a partir de [key] (FNV-1a, 31 bits).
  int get id => idOf(key);

  static int idOf(String key) {
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }

  Map<String, Object> toJson() => {
    'id': id,
    'at': when.millisecondsSinceEpoch,
    'channel': channel,
    'title': title,
    'body': body,
    'everyDays': everyDays,
  };
}

/// Para los sistemas que no repiten solos: un aviso por cada vez, durante
/// [days] días.
List<Reminder> expandRepeats(List<Reminder> plan, {int days = 30}) => [
  for (final r in plan)
    if (r.everyDays == 0)
      r
    else
      for (var d = 0; d < days; d += r.everyDays)
        Reminder(
          '${r.key}:$d',
          DateTime(
            r.when.year,
            r.when.month,
            r.when.day + d,
            r.when.hour,
            r.when.minute,
          ),
          r.channel,
          r.title,
          r.body,
        ),
];
