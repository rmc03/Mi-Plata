/// El servidor de las billeteras compartidas (Nhost, ver `nhost/`): las cuentas
/// y una sola llamada, `mp_call`, que hace todo lo demás.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

const _project = 'ybgrcehizlrpzgypilkm';
const _region = 'us-east-1';

/// No se pudo. [code] es lo que dijo el servidor, o null si no se llegó a él.
class CloudException implements Exception {
  const CloudException([this.code]);

  final String? code;

  /// La sesión ya no vale: hay que volver a entrar.
  bool get signedOut => code == 'invalid-refresh-token' || code == 'sin_sesion';

  String get message => switch (code) {
    null => 'No se pudo conectar. Revisa tu internet.',
    'invalid-email-password' => 'El correo o la contraseña no son correctos.',
    'email-already-in-use' => 'Ya hay una cuenta con ese correo.',
    'password-too-short' => 'La contraseña es muy corta.',
    'password-in-hibp-database' =>
      'Esa contraseña es muy conocida. Usa otra distinta.',
    'invalid-request' => 'Revisa el correo y la contraseña.',
    'unverified-user' => 'Falta verificar el correo de esta cuenta.',
    'too-many-requests' => 'Demasiados intentos. Espera unos minutos.',
    'codigo' => 'Ese código no existe.',
    'limite' => 'Llegaste al límite de billeteras compartidas.',
    'invalid-refresh-token' ||
    'sin_sesion' => 'La sesión caducó. Vuelve a entrar.',
    _ => 'El servidor no pudo hacerlo ($code).',
  };

  @override
  String toString() => message;
}

class CloudSession {
  const CloudSession({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
    required this.userId,
    required this.name,
    required this.email,
  });

  factory CloudSession.fromJson(Map<String, dynamic> j) {
    final user = j['user'] as Map<String, dynamic>;
    return CloudSession(
      accessToken: j['accessToken'] as String,
      refreshToken: j['refreshToken'] as String,
      expiresIn: Duration(seconds: (j['accessTokenExpiresIn'] as num).toInt()),
      userId: user['id'] as String,
      name: user['displayName'] as String? ?? '',
      email: user['email'] as String? ?? '',
    );
  }

  final String accessToken;
  final String refreshToken;
  final Duration expiresIn;
  final String userId;
  final String name;
  final String email;
}

class CloudApi {
  CloudApi({http.Client? client, String? authUrl, String? graphqlUrl})
    : _client = client ?? http.Client(),
      _auth = authUrl ?? 'https://$_project.auth.$_region.nhost.run/v1',
      _graphql =
          graphqlUrl ?? 'https://$_project.graphql.$_region.nhost.run/v1';

  final http.Client _client;
  final String _auth;
  final String _graphql;

  /// Con mala conexión se espera bastante antes de dar por perdido.
  static const patience = Duration(seconds: 25);

  Future<CloudSession> signUp(
    String name,
    String email,
    String password,
  ) async {
    final body = await _post('$_auth/signup/email-password', {
      'email': email,
      'password': password,
      'options': {'displayName': name},
    });
    final session = body['session'];
    // Sin sesión es que el servidor pide verificar el correo.
    if (session == null) throw const CloudException('unverified-user');
    return CloudSession.fromJson(session as Map<String, dynamic>);
  }

  Future<CloudSession> signIn(String email, String password) async {
    final body = await _post('$_auth/signin/email-password', {
      'email': email,
      'password': password,
    });
    final session = body['session'];
    if (session == null) throw const CloudException('unverified-user');
    return CloudSession.fromJson(session as Map<String, dynamic>);
  }

  Future<CloudSession> refresh(String refreshToken) async =>
      CloudSession.fromJson(
        await _post('$_auth/token', {'refreshToken': refreshToken}),
      );

  Future<void> signOut(String refreshToken) =>
      _post('$_auth/signout', {'refreshToken': refreshToken});

  Future<Map<String, dynamic>> call(
    String accessToken,
    String action, [
    Map<String, dynamic> payload = const {},
  ]) async {
    final body = await _post(_graphql, {
      'query':
          r'mutation($action: String!, $payload: jsonb!) '
          r'{ mp_call(args: {action: $action, payload: $payload}) { data } }',
      'variables': {'action': action, 'payload': payload},
    }, token: accessToken);
    final errors = body['errors'] as List?;
    if (errors != null) {
      final extensions = (errors.first as Map)['extensions'] as Map?;
      final code = '${extensions?['code']}';
      throw CloudException(
        code == 'invalid-jwt' || code == 'access-denied' ? 'sin_token' : code,
      );
    }
    final rows = (body['data'] as Map)['mp_call'] as List;
    final data = (rows.first as Map)['data'] as Map<String, dynamic>;
    final error = data['error'];
    if (error != null) throw CloudException('$error');
    return data;
  }

  Future<Map<String, dynamic>> _post(
    String url,
    Map<String, dynamic> body, {
    String? token,
  }) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse(url),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode(body),
          )
          .timeout(patience);
    } catch (_) {
      throw const CloudException();
    }
    Object? json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      json = null;
    }
    if (response.statusCode >= 400) {
      final code = json is Map ? json['error'] : null;
      throw CloudException(
        response.statusCode == 429
            ? 'too-many-requests'
            : code is String && !code.contains(' ')
            ? code
            : response.statusCode == 400
            ? 'invalid-request'
            : '${response.statusCode}',
      );
    }
    // Cerrar sesión contesta solo «OK».
    return json is Map<String, dynamic> ? json : {};
  }
}
