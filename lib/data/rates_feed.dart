/// Las tasas del mercado informal (elTOQUE). El teléfono no le pregunta a
/// elTOQUE: lee un Worker de Cloudflare propio (ver `worker/`), que es quien
/// guarda la clave, o la copia de sus tasas que hay en GitHub.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

const ratesUrl = 'https://mi-plata-tasas.rmc03.workers.dev/';

/// La copia que GitHub guarda cada hora (.github/workflows/tasas.yml), para
/// cuando sin VPN no se llega al Worker.
const ratesMirrorUrl =
    'https://raw.githubusercontent.com/rmc03/Mi-Plata/tasas/tasas.json';

/// De dónde se piden, por orden.
const ratesSources = [ratesUrl, ratesMirrorUrl];

/// Las tasas de hoy y de los días anteriores.
class RateFeed {
  RateFeed({required this.takenAt, required this.days});

  /// Lee la respuesta del Worker, que es también como se guarda.
  factory RateFeed.fromJson(Map<String, dynamic> j) {
    final days = <String, Map<String, double>>{};
    for (final entry in (j['historial'] as List)) {
      final day = entry as Map<String, dynamic>;
      days[day['dia'] as String] = {
        for (final e in (day['tasas'] as Map<String, dynamic>).entries)
          if (e.value is num && (e.value as num) > 0)
            e.key: (e.value as num).toDouble(),
      };
    }
    if (days.isEmpty) throw const FormatException('Sin tasas');
    return RateFeed(
      takenAt: DateTime.parse(j['actualizada'] as String).toLocal(),
      days: {for (final day in days.keys.toList()..sort()) day: days[day]!},
    );
  }

  /// La guardada, o null si no hay o no se entiende: se vuelve a traer.
  static RateFeed? tryFromJson(Object? j) {
    try {
      return j == null ? null : RateFeed.fromJson(j as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Cuándo se tomó la última.
  final DateTime takenAt;

  /// «AAAA-MM-DD» → moneda → CUP, del más viejo al más nuevo.
  final Map<String, Map<String, double>> days;

  double? rateOf(String currency) => days.values.last[currency];

  /// Cuánto cambió respecto al día anterior, o null si no se sabe.
  double? changeOf(String currency) {
    final last = DateTime.parse('${days.keys.last}T12:00:00Z');
    final before = last
        .subtract(const Duration(days: 1))
        .toIso8601String()
        .substring(0, 10);
    final now = rateOf(currency), old = days[before]?[currency];
    return now == null || old == null ? null : now - old;
  }

  Map<String, dynamic> toJson() => {
    'actualizada': takenAt.toUtc().toIso8601String(),
    'historial': [
      for (final e in days.entries) {'dia': e.key, 'tasas': e.value},
    ],
  };
}

/// No hubo tasas. [reason] es el código del Worker, o null si no se llegó a él.
class RatesException implements Exception {
  const RatesException([this.reason]);

  final String? reason;

  String get message => switch (reason) {
    null => 'No se pudo conectar. Revisa tu internet.',
    'sin_clave' => 'El servidor todavía no tiene la clave de elTOQUE.',
    'eltoque_401' || 'eltoque_403' => 'elTOQUE rechazó la clave.',
    _ => 'El servidor no tiene tasas ahora ($reason).',
  };

  @override
  String toString() => message;
}

/// Prueba el Worker y, si no responde, la copia de GitHub. Lanza
/// [RatesException] si no las consigue en ninguno.
Future<RateFeed> fetchRates({http.Client? client}) async {
  final used = client ?? http.Client();
  try {
    try {
      // Sin VPN puede no contestar nunca: no se le espera mucho.
      return await _ask(used, ratesUrl, const Duration(seconds: 8));
    } on RatesException catch (worker) {
      try {
        return await _ask(used, ratesMirrorUrl, const Duration(seconds: 20));
      } on RatesException {
        // Lo que dijo el Worker explica mejor lo que pasa.
        throw worker;
      }
    }
  } finally {
    if (client == null) used.close();
  }
}

Future<RateFeed> _ask(http.Client client, String url, Duration patience) async {
  try {
    final response = await client.get(Uri.parse(url)).timeout(patience);
    final body = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200) {
      throw RatesException(
        '${(body as Map<String, dynamic>)['error'] ?? response.statusCode}',
      );
    }
    return RateFeed.fromJson(body as Map<String, dynamic>);
  } on RatesException {
    rethrow;
  } on FormatException {
    throw const RatesException('respuesta_rara');
  } catch (_) {
    throw const RatesException();
  }
}
