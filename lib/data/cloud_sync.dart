/// Las billeteras compartidas. Todo se anota primero en el teléfono; esto sube
/// lo propio y baja lo de los demás cuando hay conexión.
///
/// Cada movimiento es de quien lo anotó y solo esa persona lo cambia, así que
/// dos teléfonos nunca se pisan.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';

import 'cloud_api.dart';
import 'models.dart';
import 'store.dart';

/// El servidor devuelve los campos en otro orden: se ordenan antes de comparar.
Object? _sorted(Object? value) => switch (value) {
  Map() => {
    for (final key in value.keys.cast<String>().toList()..sort())
      key: _sorted(value[key]),
  },
  double() when value == value.roundToDouble() => value.toInt(),
  _ => value,
};

String _print(Object value) => sha1
    .convert(utf8.encode(jsonEncode(_sorted(value))))
    .toString()
    .substring(0, 16);

class CloudSync extends ChangeNotifier with WidgetsBindingObserver {
  CloudSync(this.store, {CloudApi? api}) : api = api ?? CloudApi();

  final Store store;
  final CloudApi api;

  /// Cada cuánto se mira si hay algo nuevo, con la app delante.
  static const every = Duration(seconds: 45);

  static const retries = [
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
  ];

  /// Cuántos movimientos suben de una vez.
  static const _batch = 100;

  String? _access;
  DateTime? _expires;
  Timer? _timer;
  Future<void>? _running;
  int _failures = 0;
  bool _visible = true;
  bool _started = false;

  /// La última vez que todo quedó al día, y lo que falló después.
  DateTime? syncedAt;
  CloudException? error;

  Cloud? get session => store.data.cloud;
  bool get signedIn => session?.refreshToken != null;
  bool get busy => _running != null;

  bool get _anyShared => store.data.accounts.any((a) => a.shareId != null);

  void start() {
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    store.addListener(_changed);
    if (signedIn) unawaited(sync());
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_started) {
      store.removeListener(_changed);
      WidgetsBinding.instance.removeObserver(this);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
    if (_visible) {
      if (signedIn) unawaited(sync());
    } else if (state == AppLifecycleState.paused) {
      // Lo recién anotado sale antes de dormirse.
      _timer?.cancel();
      if (signedIn && pending) unawaited(sync());
    }
  }

  /// Si hay algo aquí que el servidor todavía no tiene.
  bool get pending {
    final cloud = session;
    if (cloud == null) return false;
    final push = _outgoing(cloud);
    return push.entries.isNotEmpty || push.wallets.isNotEmpty;
  }

  void _changed() {
    if (!signedIn || !pending) return;
    // Un momento, para juntar varios cambios seguidos.
    _plan(const Duration(seconds: 3));
  }

  void _plan(Duration wait) {
    _timer?.cancel();
    _timer = Timer(wait, () => unawaited(sync()));
  }

  // ------------------------------------------------------------------ cuenta

  Future<void> signUp(String name, String email, String password) async =>
      _enter(await api.signUp(name, email, password));

  Future<void> signIn(String email, String password) async =>
      _enter(await api.signIn(email, password));

  Future<void> _enter(CloudSession s) async {
    final old = session;
    final same = old?.userId == s.userId;
    store.data.cloud = Cloud(
      userId: s.userId,
      name: s.name,
      email: s.email,
      refreshToken: s.refreshToken,
      cursors: same ? old!.cursors : null,
      sent: same ? old!.sent : null,
    );
    _keep(s);
    error = null;
    await store.commitSync();
    notifyListeners();
    await sync();
  }

  Future<void> signOut() async {
    final token = session?.refreshToken;
    _timer?.cancel();
    await _running;
    _access = null;
    error = null;
    syncedAt = null;
    // Se conserva lo sincronizado, por si vuelve a entrar la misma persona.
    session?.refreshToken = null;
    await store.commitSync();
    notifyListeners();
    if (token == null) return;
    try {
      await api.signOut(token);
    } on CloudException {
      // Sin conexión basta con olvidarla aquí.
    }
  }

  void _keep(CloudSession s) {
    _access = s.accessToken;
    _expires = store.now().add(s.expiresIn - const Duration(minutes: 1));
  }

  Future<String> _token() async {
    final cloud = session!;
    final access = _access;
    if (access != null && store.now().isBefore(_expires!)) return access;
    final fresh = await api.refresh(cloud.refreshToken!);
    cloud.refreshToken = fresh.refreshToken;
    _keep(fresh);
    // La anterior deja de valer: se guarda ya.
    await store.commitSync();
    return fresh.accessToken;
  }

  Future<Map<String, dynamic>> _call(
    String action, [
    Map<String, dynamic> payload = const {},
  ]) async {
    try {
      return await api.call(await _token(), action, payload);
    } on CloudException catch (e) {
      if (e.code != 'sin_token') rethrow;
      _access = null;
      return api.call(await _token(), action, payload);
    }
  }

  // --------------------------------------------------------------- compartir

  Future<void> share(Account account) async {
    final result = await _call('share', {'data': _wallet(account)});
    final id = result['id'] as String;
    account
      ..shareId = id
      ..guest = false
      ..code = result['code'] as String
      ..people = [];
    // Lo que quedó de cuando era de otro pasa a ser de quien la comparte.
    for (final t in store.data.txs) {
      if (t.accountId == account.id) t.author = null;
    }
    session!.sent['w/$id'] = _print(_wallet(account));
    await store.commitSync();
    await sync();
  }

  Future<void> join(String code) async {
    await _call('join', {'code': code});
    await sync();
  }

  /// Sale de una billetera ajena o deja de compartir una propia. Lo anotado se
  /// queda en el teléfono como una billetera más.
  Future<void> leave(Account account) async {
    final id = account.shareId!;
    await _running;
    await _call('leave', {'wallet': id});
    _unlink(account);
    _forget(session!, id);
    await store.commitSync();
    notifyListeners();
  }

  void _unlink(Account a) => a
    ..shareId = null
    ..guest = false
    ..code = null
    ..people = [];

  void _forget(Cloud cloud, String wallet) {
    cloud.cursors.remove(wallet);
    cloud.sent.removeWhere(
      (key, _) => key == 'w/$wallet' || key.startsWith('$wallet/'),
    );
  }

  // ------------------------------------------------------------ sincronizar

  /// Sube y baja lo que haya. No lanza: deja el fallo en [error].
  Future<void> sync() => _running ??= _sync().whenComplete(() {
    _running = null;
    notifyListeners();
  });

  Future<void> _sync() async {
    if (!signedIn) return;
    _timer?.cancel();
    Duration? wait;
    try {
      // Un rato como mucho, aunque haya miles esperando.
      for (var i = 0; i < 100 && await _round(); i++) {}
      _failures = 0;
      error = null;
      syncedAt = store.now();
      wait = _anyShared ? every : null;
    } on CloudException catch (e) {
      error = e;
      if (e.signedOut) {
        session?.refreshToken = null;
        _access = null;
        await store.commitSync();
      } else {
        wait = retries[min(_failures++, retries.length - 1)];
      }
    } catch (_) {
      // Una respuesta que no se entiende no debe tumbar la app.
      error = const CloudException('respuesta_rara');
      wait = retries[min(_failures++, retries.length - 1)];
    }
    // Lo que se anotó mientras tanto no espera a la próxima vuelta.
    if (error == null && pending) wait = const Duration(seconds: 3);
    // Dormida solo se insiste si queda algo por subir.
    if (wait != null && (_visible || pending)) _plan(wait);
  }

  /// Una ida y vuelta. Devuelve true si quedó algo para otra.
  Future<bool> _round() async {
    final cloud = session!;
    final shared = _shared;
    // De lo que ya no está aquí se olvida todo: se vuelve a bajar entero.
    final known = {
      ...cloud.cursors.keys,
      for (final key in cloud.sent.keys)
        key.startsWith('w/') ? key.substring(2) : key.split('/').first,
    };
    for (final id in known) {
      if (!shared.containsKey(id)) _forget(cloud, id);
    }

    final push = _outgoing(cloud);
    final entries = push.entries.take(_batch).toList();
    final result = await _call('sync', {
      'wallets': push.wallets,
      'entries': entries,
      'since': cloud.cursors,
    });
    // Se salió mientras llegaba: no se aplica nada.
    if (session != cloud || cloud.refreshToken == null) return false;

    for (final w in push.wallets) {
      cloud.sent['w/${w['id']}'] = _print(w['data'] as Object);
    }
    for (final e in entries) {
      final key = '${e['wallet']}/${e['id']}';
      if (e['deleted'] == true) {
        cloud.sent.remove(key);
      } else {
        cloud.sent[key] = _print(e['data'] as Object);
      }
    }

    var changed = push.wallets.isNotEmpty || entries.isNotEmpty;
    changed = _takeWallets(cloud, result['wallets'] as List) || changed;
    final incoming = result['entries'] as List;
    for (final e in incoming) {
      changed = _takeEntry(cloud, e as Map<String, dynamic>) || changed;
    }
    if (changed) await store.commitSync();
    return push.entries.length > entries.length || incoming.length >= 1000;
  }

  Map<String, Account> get _shared => {
    for (final a in store.data.accounts) ?a.shareId: a,
  };

  /// Lo que se ve de una billetera desde cualquier teléfono.
  Map<String, dynamic> _wallet(Account a) => {
    'name': a.name,
    'currency': a.currency,
    'kind': a.kind.name,
    'color': a.color,
    'initial': a.initial,
  };

  /// Un movimiento visto desde una billetera. De una transferencia solo se
  /// cuenta que entró o salió: la otra billetera no es asunto de los demás.
  Map<String, dynamic> _entry(Tx t, Account a) {
    var type = t.type;
    var amount = t.amount;
    var ref = t.ref;
    if (type == TxType.transfer) {
      final out = t.accountId == a.id;
      type = out ? TxType.moneyOut : TxType.moneyIn;
      amount = out ? t.amount : t.toAmount ?? t.amount;
      ref = TxRef.move;
    }
    final category = store.category(t.categoryId);
    // En las deudas la nota lleva nombres de terceros.
    final private = ref == TxRef.debt || ref == TxRef.debtPayment;
    return {
      'type': type.name,
      'amount': amount,
      'date': t.date.toIso8601String(),
      if (t.note.isNotEmpty && !private) 'note': t.note,
      'rate': ?(t.type == TxType.transfer ? null : t.rate),
      if (t.discount > 0) 'discount': t.discount,
      'ref': ?ref?.name,
      if (category != null)
        'category': {
          'id': category.id,
          'name': category.name,
          'icon': category.icon,
          'color': category.color,
          'income': category.isIncome,
        },
    };
  }

  ({List<Map<String, dynamic>> wallets, List<Map<String, dynamic>> entries})
  _outgoing(Cloud cloud) {
    final shared = _shared;
    final wallets = <Map<String, dynamic>>[
      for (final e in shared.entries)
        if (!e.value.guest &&
            cloud.sent['w/${e.key}'] != _print(_wallet(e.value)))
          {'id': e.key, 'data': _wallet(e.value)},
    ];
    final entries = <Map<String, dynamic>>[];
    if (shared.isEmpty) return (wallets: wallets, entries: entries);
    final byId = {for (final e in shared.entries) e.value.id: e.key};
    final here = <String>{};
    for (final t in store.data.txs) {
      for (final accountId in {t.accountId, ?t.toAccountId}) {
        final wallet = byId[accountId];
        if (wallet == null) continue;
        final id = _remoteId(t, wallet);
        here.add('$wallet/$id');
        if (t.author != null) continue;
        final data = _entry(t, shared[wallet]!);
        if (cloud.sent['$wallet/$id'] != _print(data)) {
          entries.add({'wallet': wallet, 'id': id, 'data': data});
        }
      }
    }
    // Lo que se borró aquí. Lo ajeno no está en [sent].
    for (final key in cloud.sent.keys) {
      if (key.startsWith('w/') || here.contains(key)) continue;
      final slash = key.indexOf('/');
      final wallet = key.substring(0, slash);
      if (!shared.containsKey(wallet)) continue;
      entries.add({
        'wallet': wallet,
        'id': key.substring(slash + 1),
        'data': <String, dynamic>{},
        'deleted': true,
      });
    }
    return (wallets: wallets, entries: entries);
  }

  /// Lo ajeno se guarda con la billetera delante, para que no choque.
  String _remoteId(Tx t, String wallet) =>
      t.id.startsWith('$wallet:') ? t.id.substring(wallet.length + 1) : t.id;

  bool _takeWallets(Cloud cloud, List<dynamic> list) {
    var changed = false;
    final shared = _shared;
    final seen = <String>{};
    for (final raw in list) {
      final w = raw as Map<String, dynamic>;
      final id = w['id'] as String;
      seen.add(id);
      final data = w['data'] as Map<String, dynamic>;
      final mine = w['owner'] as bool;
      var account = shared[id];
      if (account == null) {
        account = Account(
          // La propia en un teléfono nuevo, o la de otra persona.
          id: id,
          name: data['name'] as String,
          currency: data['currency'] as String,
          kind:
              AccountKind.values.asNameMap()[data['kind']] ?? AccountKind.cash,
          color: (data['color'] as num).toInt(),
          initial: (data['initial'] as num).toInt(),
          shareId: id,
        );
        store.data.accounts.removeWhere((a) => a.id == id);
        store.data.accounts.add(account);
        if (mine) cloud.sent['w/$id'] = _print(_wallet(account));
        changed = true;
      } else if (!mine) {
        final before = _print(_wallet(account));
        account
          ..name = data['name'] as String
          ..color = (data['color'] as num).toInt()
          ..initial = (data['initial'] as num).toInt()
          ..kind = AccountKind.values.asNameMap()[data['kind']] ?? account.kind;
        changed = before != _print(_wallet(account)) || changed;
      }
      final people = [
        for (final m in (w['members'] as List? ?? const []))
          if ((m as Map)['me'] != true) '${m['name']}',
      ];
      final code = w['code'] as String?;
      if (account.guest == mine ||
          account.code != code ||
          account.people.join('\n') != people.join('\n')) {
        account
          ..guest = !mine
          ..code = code
          ..people = people;
        changed = true;
      }
    }
    // Dejaron de compartirla: se queda como una billetera propia.
    for (final e in shared.entries) {
      if (seen.contains(e.key)) continue;
      _unlink(e.value);
      _forget(cloud, e.key);
      changed = true;
    }
    return changed;
  }

  bool _takeEntry(Cloud cloud, Map<String, dynamic> e) {
    final wallet = e['wallet'] as String;
    final account = _shared[wallet];
    if (account == null) return false;
    final seq = (e['seq'] as num).toInt();
    cloud.cursors[wallet] = max(cloud.cursors[wallet] ?? 0, seq);

    final remote = e['id'] as String;
    final mine = e['mine'] as bool;
    final deleted = e['deleted'] as bool;
    final txs = store.data.txs;
    bool touches(Tx t) =>
        t.accountId == account.id || t.toAccountId == account.id;
    final current = txs
        .where((t) => _remoteId(t, wallet) == remote && touches(t))
        .firstOrNull;
    final key = '$wallet/$remote';

    if (mine) {
      // Lo propio manda desde aquí. Solo se toma lo que cambió en otro
      // teléfono de la misma persona, o lo que falta tras reinstalar.
      if (current != null) {
        final untouched =
            cloud.sent[key] == _print(_entry(current, account)) &&
            current.type != TxType.transfer;
        if (!untouched) return false;
        if (deleted) {
          txs.remove(current);
          cloud.sent.remove(key);
          return true;
        }
        if (_print(e['data'] as Object) == cloud.sent[key]) return false;
      } else if (deleted || cloud.sent.containsKey(key)) {
        // Borrado aquí y aún sin subir.
        return false;
      }
    } else if (deleted) {
      if (current == null) return false;
      txs.remove(current);
      return true;
    }

    final tx = _read(e, account, mine ? remote : '$wallet:$remote');
    if (mine) {
      cloud.sent[key] = _print(e['data'] as Object);
      // Las dos mitades de una transferencia entre compartidas.
      final other = txs.where((t) => t.id == remote && !touches(t)).firstOrNull;
      if (other != null &&
          other.ref == TxRef.move &&
          tx.ref == TxRef.move &&
          other.type != tx.type) {
        final out = tx.type == TxType.moneyOut ? tx : other;
        final into = tx.type == TxType.moneyOut ? other : tx;
        out
          ..type = TxType.transfer
          ..toAccountId = into.accountId
          ..toAmount = into.amount
          ..toCurrency = into.currency
          ..ref = null;
        txs.remove(other);
        txs.remove(current);
        txs.add(out);
        return true;
      }
    } else if (current != null &&
        jsonEncode(current.toJson()) == jsonEncode(tx.toJson())) {
      return false;
    }
    txs.remove(current);
    txs.add(tx);
    return true;
  }

  Tx _read(Map<String, dynamic> e, Account account, String id) {
    final data = e['data'] as Map<String, dynamic>;
    final category = data['category'] as Map<String, dynamic>?;
    // Una categoría que aquí no existe entra oculta: no se ofrece al anotar.
    if (category != null && store.category(category['id'] as String) == null) {
      store.data.categories.add(
        Category(
          id: category['id'] as String,
          name: category['name'] as String,
          icon: category['icon'] as String,
          color: (category['color'] as num).toInt(),
          isIncome: category['income'] as bool,
          hidden: true,
        ),
      );
    }
    return Tx(
      id: id,
      type: TxType.values.byName(data['type'] as String),
      amount: (data['amount'] as num).toInt(),
      accountId: account.id,
      currency: account.currency,
      date: DateTime.parse(data['date'] as String),
      categoryId: category?['id'] as String?,
      note: data['note'] as String? ?? '',
      rate: (data['rate'] as num?)?.toDouble(),
      discount: (data['discount'] as num?)?.toInt() ?? 0,
      ref: TxRef.values.asNameMap()[data['ref']],
      author: e['mine'] == true ? null : e['author'] as String,
    );
  }
}
