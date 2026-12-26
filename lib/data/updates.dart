/// Pregunta a GitHub si hay una versión más nueva: cuando se pide y, sola, cada
/// semana (update_sync.dart).
library;

import 'package:http/http.dart' as http;

import '../util/author.dart';
import 'models.dart';

class Update {
  const Update(this.tag, this.asset);

  /// Como en GitHub: «v1.0.12».
  final String tag;

  /// El instalador de este equipo.
  final String asset;

  String get version => tag.replaceFirst('v', '');

  /// La descarga directa.
  String get url => '$repoUrl/releases/download/$tag/$asset';
}

/// La versión de la que hay que avisar ahora, según lo último que se vio. Null
/// si no hay ninguna más nueva, se dejó para después o este equipo no instala.
Update? pendingUpdate(
  Settings settings,
  DateTime now, {
  required String? asset,
  String current = appVersion,
}) {
  final tag = settings.updateTag;
  if (asset == null || tag == null || !isNewer(tag, current)) return null;
  final snooze = settings.updateSnooze;
  if (snooze != null && now.isBefore(snooze)) return null;
  return Update(tag, asset);
}

/// «v1.0.10» es posterior a «1.0.9». Lo que va tras «+» no cuenta.
bool isNewer(String tag, String current) {
  List<int> parts(String version) => [
    for (final p in version.replaceFirst('v', '').split('+').first.split('.'))
      int.tryParse(p) ?? 0,
  ];
  final a = parts(tag), b = parts(current);
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

/// La versión nueva, o null si ya se tiene la última. Lanza un error si no se
/// pudo preguntar.
///
/// Usa la redirección de «la última publicación» y no la API de GitHub, que
/// limita las consultas por IP y aquí muchos comparten la misma.
Future<Update?> findUpdate(String asset, {String current = appVersion}) async {
  final client = http.Client();
  try {
    final request = http.Request('HEAD', Uri.parse('$repoUrl/releases/latest'))
      ..followRedirects = false;
    final response = await client
        .send(request)
        .timeout(const Duration(seconds: 20));
    final location = response.headers['location'] ?? '';
    final found = RegExp(r'/releases/tag/([^/?#]+)').firstMatch(location);
    if (found == null) {
      throw http.ClientException('HTTP ${response.statusCode}');
    }
    final tag = Uri.decodeComponent(found.group(1)!);
    return isNewer(tag, current) ? Update(tag, asset) : null;
  } finally {
    client.close();
  }
}
