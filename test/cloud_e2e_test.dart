/// Dos teléfonos contra un servidor de verdad. Necesita Postgres, Hasura con la
/// carpeta `nhost/` y hasura-auth en local; sin MP_CLOUD_TEST se salta.
///
/// MP_CLOUD_TEST=1 flutter test test/cloud_e2e_test.dart
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mi_plata/data/cloud_api.dart';
import 'package:mi_plata/data/cloud_sync.dart';
import 'package:mi_plata/data/models.dart';
import 'package:mi_plata/data/storage.dart';
import 'package:mi_plata/data/store.dart';

import 'support.dart';

final _run = DateTime.now().microsecondsSinceEpoch;

CloudSync phone() => CloudSync(
  emptyStore(),
  api: CloudApi(
    authUrl: 'http://localhost:4000',
    graphqlUrl: 'http://localhost:8080/v1/graphql',
  ),
);

Future<void> settle(CloudSync c) async {
  await c.sync();
  expect(c.error, isNull);
}

void main() {
  final skip = Platform.environment['MP_CLOUD_TEST'] == null
      ? 'Necesita el servidor local'
      : null;

  test('dos personas con una billetera compartida', skip: skip, () async {
    final ana = phone(), beto = phone();
    final a = ana.store, b = beto.store;
    await a.saveAccount(account('fondo', 'Fondo', 'CUP', initial: 100000));
    await a.saveAccount(account('mia', 'Mía', 'CUP', initial: 500000));
    await a.saveTx(tx(TxType.expense, 1000, 'fondo', category: 'food'));
    await a.saveTx(tx(TxType.expense, 7777, 'mia', category: 'food'));

    await ana.signUp('Ana', 'ana$_run@x.com', 'secreto123');
    await beto.signUp('Beto', 'beto$_run@x.com', 'secreto123');
    await ana.share(a.account('fondo')!);
    final code = a.account('fondo')!.code!;
    expect(code, hasLength(8));

    await expectLater(beto.join('NOEXISTE'), throwsA(isA<CloudException>()));
    await beto.join(
      ' ${code.toLowerCase().substring(0, 4)} ${code.substring(4)}',
    );
    expect(beto.error, isNull);
    final theirs = b.data.accounts.single;
    expect(theirs.name, 'Fondo');
    expect(theirs.guest, true);
    expect(theirs.people, ['Ana']);
    expect(theirs.code, isNull);
    // Solo lo de la compartida, nada de la otra.
    expect(b.data.txs.single.author, 'Ana');
    expect(b.data.txs.single.amount, 1000);
    expect(b.balanceOf(theirs.id), a.balanceOf('fondo'));
    expect(b.isLocked(b.data.txs.single), true);
    await b.deleteTx(b.data.txs.single);
    expect(b.data.txs, hasLength(1));
    expect(beto.pending, false);

    // Beto anota y Ana lo ve.
    await b.saveTx(tx(TxType.expense, 2500, theirs.id, category: 'food'));
    expect(beto.pending, true);
    await settle(beto);
    await settle(ana);
    expect(a.balanceOf('fondo'), 100000 - 1000 - 2500);
    expect(a.account('fondo')!.people, ['Beto']);
    expect(a.data.txs.where((t) => t.author == 'Beto'), hasLength(1));
    expect(ana.pending, false);

    // Corregir y borrar lo propio llega al otro.
    final mine = a.data.txs.firstWhere((t) => t.amount == 1000);
    mine.amount = 1200;
    await a.saveTx(mine);
    await settle(ana);
    await settle(beto);
    expect(b.balanceOf(theirs.id), 100000 - 1200 - 2500);
    await a.deleteTx(mine);
    await settle(ana);
    await settle(beto);
    expect(b.balanceOf(theirs.id), 100000 - 2500);
    expect(b.data.txs, hasLength(1));

    // Una transferencia desde una privada: el otro solo ve que entró.
    await a.saveTx(
      tx(
        TxType.transfer,
        5000,
        'mia',
        to: 'fondo',
        received: 5000,
        toCurrency: 'CUP',
      ),
    );
    await settle(ana);
    await settle(beto);
    final move = b.data.txs.firstWhere((t) => t.amount == 5000);
    expect((move.type, move.ref), (TxType.moneyIn, TxRef.move));
    expect(b.balanceOf(theirs.id), a.balanceOf('fondo'));
    final count = a.data.txs.length;
    await settle(ana);
    expect(a.data.txs, hasLength(count));

    // El dueño cambia el nombre.
    a.account('fondo')!.name = 'Casa';
    await a.commitSync();
    await settle(ana);
    await settle(beto);
    expect(b.account(theirs.id)!.name, 'Casa');

    // Ana reinstala: vuelve a entrar y lo recupera, sin duplicar nada.
    final again = phone();
    await again.signIn('ana$_run@x.com', 'secreto123');
    expect(again.error, isNull);
    final back = again.store.data.accounts.single;
    expect((back.name, back.guest, back.code), ('Casa', false, code));
    expect(again.store.balanceOf(back.id), a.balanceOf('fondo'));
    expect(again.pending, false);
    await settle(again);
    await settle(beto);
    expect(b.balanceOf(theirs.id), a.balanceOf('fondo'));

    // Cerrar sesión y volver no duplica.
    final before = b.data.txs.length;
    await beto.signOut();
    await beto.signIn('beto$_run@x.com', 'secreto123');
    expect(b.data.txs, hasLength(before));

    // La sesión no va en el respaldo.
    expect(b.exportJson(), isNot(contains('refreshToken')));

    // Beto sale: se queda con su copia.
    await beto.leave(b.data.accounts.single);
    expect(b.data.accounts.single.shareId, isNull);
    expect(b.isLocked(move), false);
    await settle(ana);
    expect(a.account('fondo')!.people, isEmpty);

    // Vuelve a unirse y Ana deja de compartir.
    await beto.join(code);
    await ana.leave(a.account('fondo')!);
    await settle(beto);
    expect(b.data.accounts.every((x) => x.shareId == null), true);
    expect(a.account('fondo')!.shareId, isNull);
  });

  test('entre dos compartidas y con la sesión vencida', skip: skip, () async {
    var clock = today;
    final ana = CloudSync(
      Store(MemoryStorage(), AppData(), clock: () => clock),
      api: phone().api,
    );
    final a = ana.store;
    await a.saveAccount(account('uno', 'Uno', 'CUP', initial: 100000));
    await a.saveAccount(account('dos', 'Dos', 'CUP'));
    await ana.signUp('Ana', 'dos$_run@x.com', 'secreto123');
    await ana.share(a.account('uno')!);
    await ana.share(a.account('dos')!);
    await a.saveTx(
      tx(
        TxType.transfer,
        3000,
        'uno',
        to: 'dos',
        received: 3000,
        toCurrency: 'CUP',
      ),
    );
    final token = a.data.cloud!.refreshToken;
    clock = clock.add(const Duration(hours: 1));
    await settle(ana);
    expect(a.data.cloud!.refreshToken, isNot(token));

    final again = phone();
    await again.signIn('dos$_run@x.com', 'secreto123');
    final t = again.store.data.txs.single;
    expect(t.type, TxType.transfer);
    expect(again.pending, false);
  });
}
