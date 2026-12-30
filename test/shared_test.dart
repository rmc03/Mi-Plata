/// Las pantallas de compartir, con un servidor de mentira.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mi_plata/app.dart';
import 'package:mi_plata/data/cloud_api.dart';
import 'package:mi_plata/data/cloud_sync.dart';
import 'package:mi_plata/data/models.dart';
import 'package:mi_plata/data/store.dart';
import 'package:mi_plata/screens/shared.dart';

import 'support.dart';

CloudSync fakeCloud(Store store, {bool offline = false}) {
  final members = <String>[];
  return CloudSync(
    store,
    api: CloudApi(
      client: MockClient((request) async {
        if (offline) throw http.ClientException('sin red');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        http.Response ok(Object data) => http.Response.bytes(
          utf8.encode(jsonEncode(data)),
          200,
          headers: {'content-type': 'application/json'},
        );
        final path = request.url.path;
        if (path.endsWith('/signin/email-password') &&
            body['password'] == 'equivocada') {
          return http.Response('{"error":"invalid-email-password"}', 401);
        }
        if (path.contains('/sign') || path.endsWith('/token')) {
          return ok({
            'session': {
              'accessToken': 'a',
              'refreshToken': 'r',
              'accessTokenExpiresIn': 900,
              'user': {'id': 'u1', 'displayName': 'Ruslan', 'email': 'r@x.com'},
            },
          });
        }
        final vars = body['variables'] as Map<String, dynamic>;
        Map<String, dynamic> data = {};
        if (vars['action'] == 'share') {
          data = {'id': 'w1', 'code': 'K7MPQ2XR'};
        } else if (vars['action'] == 'sync') {
          data = {
            'wallets': [
              if (store.data.accounts.any((a) => a.shareId == 'w1'))
                {
                  'id': 'w1',
                  'owner': true,
                  'code': 'K7MPQ2XR',
                  'data': {},
                  'members': [
                    for (final m in members)
                      {'name': m, 'me': false, 'owner': false},
                  ],
                },
            ],
            'entries': [],
          };
        }
        return ok({
          'data': {
            'mp_call': [
              {'data': data},
            ],
          },
        });
      }),
    ),
  );
}

void main() {
  setUpAll(setUpFonts);

  testWidgets('crear cuenta, compartir una billetera y ver el código', (
    tester,
  ) async {
    usePhone(tester);
    final store = emptyStore();
    await store.updateSettings((s) => s.onboarded = true);
    await store.saveAccount(account('fondo', 'Casa', 'CUP', initial: 100000));
    final cloud = fakeCloud(store);
    await tester.pumpWidget(MiPlataApp(store: store, cloud: cloud));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(Scaffold).first))
        .push(MaterialPageRoute<void>(builder: (_) => const SharedScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Crear cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe tu nombre'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('cloud-name')), 'Ruslan');
    await tester.enterText(find.byKey(const Key('cloud-email')), 'r@x.com');
    await tester.enterText(
      find.byKey(const Key('cloud-password')),
      'secreto123',
    );
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Crear cuenta'),
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Crear cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('Unirme con un código'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Compartir'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Compartir'));
    await tester.pumpAndSettle();
    expect(find.text('K7MP Q2XR'), findsOneWidget);
    expect(store.account('fondo')!.shareId, 'w1');

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Falta que alguien se una'), findsOneWidget);
    cloud.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('lo de otra persona se ve pero no se cambia', (tester) async {
    usePhone(tester);
    final store = emptyStore();
    await store.updateSettings((s) => s.onboarded = true);
    await store.saveAccount(
      account('w1', 'Casa', 'CUP', initial: 100000)
        ..shareId = 'w1'
        ..guest = true
        ..people = ['Dani'],
    );
    await store.saveTx(
      tx(TxType.expense, 2500, 'w1', category: 'food')..author = 'Dani',
    );
    await tester.pumpWidget(MiPlataApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byTooltip('Movimientos').evaluate().isEmpty
          ? find.text('Movimientos').last
          : find.byTooltip('Movimientos'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Dani').first);
    await tester.pumpAndSettle();
    expect(
      find.text('Lo anotó Dani. Solo Dani puede cambiarlo o borrarlo.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });

  test('sin conexión no se pierde nada y la clave mala se explica', () async {
    final store = emptyStore();
    final cloud = fakeCloud(store);
    await expectLater(
      cloud.signIn('r@x.com', 'equivocada'),
      throwsA(
        isA<CloudException>().having(
          (e) => e.message,
          'mensaje',
          'El correo o la contraseña no son correctos.',
        ),
      ),
    );
    store.data.cloud = Cloud(
      userId: 'u1',
      name: 'Ruslan',
      email: 'r@x.com',
      refreshToken: 'r',
    );
    final offline = fakeCloud(store, offline: true);
    await offline.sync();
    expect(offline.error!.code, isNull);
    expect(offline.signedIn, true);
    offline.dispose();
  });
}
