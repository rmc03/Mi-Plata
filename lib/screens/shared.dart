/// Billeteras compartidas: la cuenta, las invitaciones y quién está en cada
/// una.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/cloud_api.dart';
import '../data/cloud_sync.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';
import '../util/icons.dart';
import '../widgets/cheque.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';
import '../widgets/money_selector.dart' show currencyColor;
import 'home.dart' show push;

/// El código en dos grupos, para dictarlo o copiarlo sin perderse.
String spacedCode(String code) =>
    code.length == 8 ? '${code.substring(0, 4)} ${code.substring(4)}' : code;

String _join(List<String> names) => names.length < 2
    ? names.join()
    : '${names.sublist(0, names.length - 1).join(', ')} y ${names.last}';

/// La señal de que una billetera se comparte.
class SharedMark extends StatelessWidget {
  const SharedMark({super.key});

  @override
  Widget build(BuildContext context) => Icon(
    AppIcons.users,
    size: 14,
    color: context.colors.primary,
    semanticLabel: 'Compartida',
  );
}

/// Con quién se comparte, bajo el saldo de la billetera.
class SharedWith extends StatelessWidget {
  const SharedWith(this.account, {super.key});
  final Account account;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: InkWell(
      onTap: () => openSharing(context, account),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [
          const SharedMark(),
          Flexible(
            child: Text(
              account.people.isEmpty
                  ? 'Compartida: falta que alguien se una'
                  : 'Compartida con ${_join(account.people)}',
              style: TextStyle(color: context.muted, fontSize: 12.5),
            ),
          ),
        ],
      ),
    ),
  );
}

/// La invitación si ya se comparte; si no, la pregunta para empezar. Sin sesión
/// lleva a entrar.
Future<void> openSharing(BuildContext context, Account account) async {
  final cloud = context.read<CloudSync>();
  if (!cloud.signedIn) {
    push(context, const SharedScreen());
    return;
  }
  if (account.shareId != null) {
    await showDialog<void>(
      context: context,
      builder: (_) => _InviteDialog(account.id),
    );
    return;
  }
  final shared = await showDialog<bool>(
    context: context,
    builder: (_) => _ShareDialog(account),
  );
  if (shared == true && context.mounted) {
    await showDialog<void>(
      context: context,
      builder: (_) => _InviteDialog(account.id),
    );
  }
}

/// El botón principal de un diálogo, que espera al servidor y dice si falló.
class _Working extends StatefulWidget {
  const _Working({required this.label, required this.run});

  final String label;

  /// Devuelve lo que responde el diálogo al cerrarse.
  final Future<Object?> Function() run;

  @override
  State<_Working> createState() => _WorkingState();
}

class _WorkingState extends State<_Working> {
  var _busy = false;
  String? _error;

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.run();
      Haptics.play(Haptic.success);
      if (mounted) Navigator.pop(context, result);
    } on CloudException catch (e) {
      Haptics.play(Haptic.error);
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.expenseColor, fontSize: 13),
          ),
        ),
      Row(
        spacing: 10,
        children: [
          Expanded(
            flex: 2,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
          ),
          Expanded(
            flex: 3,
            child: FilledButton(
              onPressed: _busy ? null : _run,
              child: FittedBox(
                child: Text(_busy ? 'Un momento…' : widget.label),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}

class _ShareDialog extends StatelessWidget {
  const _ShareDialog(this.account);
  final Account account;

  @override
  Widget build(BuildContext context) => ChequeDialog(
    label: 'Compartir',
    stamp: account.name,
    stampColor: currencyColor(context, account.currency),
    body: Column(
      spacing: 8,
      children: [
        const Text(
          '¿Compartir esta billetera?',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        Text(
          'Quien se una verá su saldo y sus movimientos, y podrá anotar. Tus '
          'otras billeteras siguen siendo solo tuyas.',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.muted, fontSize: 13.5),
        ),
      ],
    ),
    actions: _Working(
      label: 'Compartir',
      run: () async {
        await context.read<CloudSync>().share(account);
        return true;
      },
    ),
  );
}

/// El cheque de la invitación: el código, quién está y cómo salir.
class _InviteDialog extends StatelessWidget {
  const _InviteDialog(this.accountId);
  final String accountId;

  Future<void> _leave(BuildContext context, Account a) async {
    final cloud = context.read<CloudSync>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirm(
      context,
      a.guest ? 'Salir de ${a.name}' : 'Dejar de compartir ${a.name}',
      a.guest
          ? 'Dejarás de recibir sus cambios. Lo que ya está aquí se queda.'
          : 'Las demás personas dejarán de recibir cambios. No se borra nada.',
      action: a.guest ? 'Salir' : 'Dejar de compartir',
    );
    if (!ok) return;
    try {
      await cloud.leave(a);
      navigator.pop();
    } on CloudException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = context.watch<Store>().account(accountId);
    if (a == null || a.shareId == null) return const SizedBox.shrink();
    final code = a.code;
    return ChequeDialog(
      label: code == null ? 'Compartida' : 'Invitación',
      stamp: a.name,
      stampColor: currencyColor(context, a.currency),
      body: Column(
        spacing: 8,
        children: [
          if (code != null) ...[
            Text(
              'Pásale este código',
              style: TextStyle(color: context.muted, fontSize: 15),
            ),
            Semantics(
              button: true,
              label: 'Copiar el código',
              child: InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: code));
                  Haptics.play(Haptic.select);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Código copiado')),
                  );
                },
                child: FittedBox(
                  child: Text(
                    spacedCode(code),
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 4,
                    ),
                  ),
                ),
              ),
            ),
            const ChequeRule(),
            Text(
              'Se escribe en Más, Compartir, «Unirme con un código».',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.muted, fontSize: 12.5),
            ),
          ],
          Text(
            a.people.isEmpty
                ? 'Todavía no se ha unido nadie.'
                : 'Contigo: ${_join(a.people)}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.expenseColor),
            onPressed: () => _leave(context, a),
            child: Text(a.guest ? 'Salir' : 'Dejar de compartir'),
          ),
        ],
      ),
      actions: Row(
        spacing: 10,
        children: [
          Expanded(
            flex: 2,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar'),
            ),
          ),
          if (code != null)
            Expanded(
              flex: 3,
              child: FilledButton(
                onPressed: () => SharePlus.instance.share(
                  ShareParams(
                    text:
                        'Te comparto «${a.name}» en Mi Plata. En Más, '
                        'Compartir, únete con el código ${spacedCode(code)}',
                  ),
                ),
                child: const Text('Enviar'),
              ),
            ),
        ],
      ),
    );
  }
}

class _JoinDialog extends StatefulWidget {
  const _JoinDialog();

  @override
  State<_JoinDialog> createState() => _JoinDialogState();
}

class _JoinDialogState extends State<_JoinDialog> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChequeDialog(
    label: 'Unirme',
    body: Column(
      spacing: 6,
      children: [
        Text(
          'Escribe el código que te pasaron',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.muted, fontSize: 15),
        ),
        Semantics(
          label: 'Código',
          child: TextField(
            controller: _code,
            autofocus: true,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9 ]')),
              LengthLimitingTextInputFormatter(12),
            ],
            style: const TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: 4,
            ),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
          ),
        ),
        const ChequeRule(),
      ],
    ),
    actions: _Working(
      label: 'Unirme',
      run: () async {
        await context.read<CloudSync>().join(_code.text);
        return true;
      },
    ),
  );
}

class SharedScreen extends StatelessWidget {
  const SharedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cloud = context.watch<CloudSync>();
    context.watch<Store>();
    return Scaffold(
      appBar: AppBar(title: const Text('Compartir')),
      body: cloud.signedIn ? const _Home() : const _SignIn(),
    );
  }
}

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  @override
  void initState() {
    super.initState();
    final cloud = context.read<CloudSync>();
    WidgetsBinding.instance.addPostFrameCallback((_) => cloud.sync());
  }

  String _status(CloudSync cloud, Store store) {
    if (cloud.busy) return 'Sincronizando…';
    if (cloud.error != null) {
      return cloud.pending
          ? 'Sin conexión. Lo tuyo sube cuando vuelva.'
          : 'Sin conexión. Se reintenta solo.';
    }
    if (cloud.pending) return 'Hay cambios por subir';
    final at = cloud.syncedAt;
    if (at == null) return 'Aún sin sincronizar';
    return 'Al día, ${TimeOfDay.fromDateTime(at).format(context)}';
  }

  @override
  Widget build(BuildContext context) {
    final cloud = context.watch<CloudSync>();
    final store = context.watch<Store>();
    final session = cloud.session!;
    final shared = [
      for (final a in store.accounts)
        if (a.shareId != null) a,
    ];
    final own = [
      for (final a in store.accounts)
        if (a.shareId == null) a,
    ];
    final muted = TextStyle(color: context.muted, fontSize: 12.5);

    Widget row(Account a, String detail, Widget trailing, VoidCallback? tap) =>
        ListTile(
          leading: IconBubble(accountIcon(a.kind, a.currency)),
          title: Text(
            a.name,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(detail, style: muted),
          trailing: trailing,
          onTap: tap,
        );

    return RefreshIndicator(
      onRefresh: cloud.sync,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          AppCard(
            child: Row(
              spacing: 12,
              children: [
                DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: Banknote(
                      inner: context.colors.primary,
                      radius: 4,
                      side: BorderSide(color: context.colors.primary),
                    ),
                  ),
                  child: SizedBox.square(
                    dimension: 44,
                    child: Center(
                      child: Text(
                        session.name.isEmpty
                            ? '?'
                            : session.name.characters.first.toUpperCase(),
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: context.colors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(session.email, style: muted),
                      Text(_status(cloud, store), style: muted),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Sincronizar ahora',
                  onPressed: cloud.busy ? null : cloud.sync,
                  icon: const Icon(AppIcons.refreshCw, size: 20),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => showDialog<bool>(
              context: context,
              builder: (_) => const _JoinDialog(),
            ),
            icon: const Icon(AppIcons.key, size: 18),
            label: const Text('Unirme con un código'),
          ),
          if (shared.isNotEmpty)
            Section(
              title: 'Compartidas',
              child: Column(
                children: [
                  for (final a in shared)
                    row(
                      a,
                      a.people.isEmpty
                          ? 'Falta que alguien se una'
                          : 'Con ${_join(a.people)}',
                      Amount(
                        store.balanceOf(a.id),
                        currency: a.currency,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      () => openSharing(context, a),
                    ),
                ],
              ),
            ),
          if (own.isNotEmpty)
            Section(
              title: 'Solo tuyas',
              child: Column(
                children: [
                  for (final a in own)
                    row(
                      a,
                      '${a.kind.label} · ${a.currency}',
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          textStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () => openSharing(context, a),
                        child: const Text('Compartir'),
                      ),
                      null,
                    ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'Cada quien cambia o borra solo lo que anotó. Presupuestos, metas y '
            'deudas no se comparten.',
            style: muted,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () async {
              final ok = await confirm(
                context,
                'Cerrar sesión',
                'Tus datos se quedan en este teléfono. Dejará de sincronizarse '
                    'hasta que vuelvas a entrar.',
                action: 'Cerrar sesión',
              );
              if (ok) await cloud.signOut();
            },
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
  }
}

class _SignIn extends StatefulWidget {
  const _SignIn();

  @override
  State<_SignIn> createState() => _SignInState();
}

class _SignInState extends State<_SignIn> {
  late final Store _store = context.read<Store>();
  late final _name = TextEditingController(
    text: _store.data.cloud?.name ?? _store.settings.name,
  );
  late final _email = TextEditingController(text: _store.data.cloud?.email);
  final _password = TextEditingController();
  late var _isNew = _store.data.cloud == null;
  var _busy = false;
  var _hidden = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _name.text.trim();
    final email = _email.text.trim().toLowerCase();
    final password = _password.text;
    final problem = _isNew && name.isEmpty
        ? 'Escribe tu nombre'
        : !RegExp(r'^\S+@\S+\.\S+$').hasMatch(email)
        ? 'Escribe un correo válido'
        : password.length < 8
        ? 'La contraseña lleva 8 caracteres o más'
        : null;
    if (problem != null) {
      Haptics.play(Haptic.error);
      setState(() => _error = problem);
      return;
    }
    final cloud = context.read<CloudSync>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _isNew
          ? await cloud.signUp(name, email, password)
          : await cloud.signIn(email, password);
      Haptics.play(Haptic.success);
    } on CloudException catch (e) {
      Haptics.play(Haptic.error);
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: context.muted, fontSize: 13);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Icon(AppIcons.users, size: 44, color: context.colors.primary),
        const SizedBox(height: 10),
        Text(
          'Comparte una billetera',
          textAlign: TextAlign.center,
          style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          'Con tu pareja o tus amistades: los dos ven el saldo y anotan. La '
          'cuenta solo hace falta para esto.',
          textAlign: TextAlign.center,
          style: muted,
        ),
        const SizedBox(height: 18),
        Segments<bool>(
          options: const [(true, 'Crear cuenta'), (false, 'Ya tengo')],
          value: _isNew,
          onChanged: (v) => setState(() {
            _isNew = v;
            _error = null;
          }),
        ),
        const SizedBox(height: 14),
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (_isNew)
                TextField(
                  key: const Key('cloud-name'),
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Tu nombre'),
                ),
              TextField(
                key: const Key('cloud-email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Correo'),
              ),
              TextField(
                key: const Key('cloud-password'),
                controller: _password,
                obscureText: _hidden,
                autofillHints: [
                  _isNew ? AutofillHints.newPassword : AutofillHints.password,
                ],
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  suffixIcon: IconButton(
                    tooltip: _hidden ? 'Ver' : 'Ocultar',
                    icon: Icon(_hidden ? AppIcons.eye : AppIcons.eyeOff),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.expenseColor),
            ),
          ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(
            _busy
                ? 'Un momento…'
                : _isNew
                ? 'Crear cuenta'
                : 'Entrar',
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Guarda bien tu contraseña: por ahora no se puede recuperar desde la '
          'app.',
          textAlign: TextAlign.center,
          style: muted,
        ),
      ],
    );
  }
}
