import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/seed.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../widgets/common.dart';
import '../widgets/money_selector.dart' show currencyColor;
import '../widgets/ledger.dart';
import 'home.dart';
import 'shared.dart';
import 'tools.dart';
import 'tx_form.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';

Future<void> editAccount(BuildContext context, [Account? account]) =>
    showSheet<void>(context, _AccountForm(account));

/// Pregunta cuánto hay de verdad y anota la diferencia.
Future<void> adjustMoney(BuildContext context, Account a) async {
  final store = context.read<Store>();
  final noted = store.balanceOf(a.id);
  final value = await askAmount(
    context,
    title: '¿Cuánto hay en realidad?',
    currency: a.currency,
    message:
        'Se anotará un ajuste por la diferencia, sin contarlo como '
        'gasto ni ingreso.',
    allowZero: true,
    label: 'Ajuste',
    stamp: a.name,
    stampColor: currencyColor(context, a.currency),
    preview: store.settings.hideBalances
        ? null
        : (cents) {
            final change = cents - noted;
            if (change == 0) return 'Sin diferencia';
            return 'Diferencia: ${change > 0 ? '+' : '−'}'
                '${money(change.abs(), a.currency)}, no cuenta como '
                '${change > 0 ? 'ingreso' : 'gasto'}';
          },
  );
  if (value != null) await store.adjustBalance(a.id, value);
}

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    return Scaffold(
      appBar: AppBar(title: const Text('Billeteras')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => editAccount(context),
        icon: const Icon(AppIcons.plus),
        label: const Text('Billetera'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          if (store.accounts.isEmpty)
            const EmptyState(
              icon: AppIcons.wallet,
              title: 'Sin billeteras',
              message: 'Crea una para empezar a anotar movimientos.',
            ),
          for (final group in store.groupedAccounts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: group.length == 1
                  ? AppCard(
                      onTap: () =>
                          push(context, AccountScreen(group.single.id)),
                      child: _AccountLine(group.single),
                    )
                  : AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          TransferHeader(group),
                          for (final a in group)
                            InkWell(
                              onTap: () => push(context, AccountScreen(a.id)),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  30,
                                  10,
                                  16,
                                  10,
                                ),
                                child: _AccountLine(a),
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          if (store.balanceByCurrency.isNotEmpty) ...[
            Section(
              title: 'Total por moneda',
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                children: [
                  for (final e in store.balanceByCurrency.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(child: Text(Currency.of(e.key).name)),
                          Amount(
                            e.value,
                            currency: e.key,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AccountLine extends StatelessWidget {
  const _AccountLine(this.account);
  final Account account;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final balance = store.balanceOf(account.id);
    return Row(
      children: [
        IconBubble(accountIcon(account.kind, account.currency)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                spacing: 6,
                children: [
                  Flexible(
                    child: Text(
                      account.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (account.shareId != null) const SharedMark(),
                ],
              ),
              Text(
                '${account.kind.label} · ${account.currency}',
                style: TextStyle(color: context.muted),
              ),
            ],
          ),
        ),
        Amount(
          balance,
          currency: account.currency,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: balance < 0 ? context.expenseColor : null,
          ),
        ),
      ],
    );
  }
}

/// Una billetera: lo que tiene, sus atajos, su mes y lo último que pasó.
class AccountScreen extends StatefulWidget {
  const AccountScreen(this.accountId, {super.key});
  final String accountId;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  static const _latest = 5;

  /// Meses hacia atrás desde el actual.
  var _back = 0;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final a = store.account(widget.accountId);
    if (a == null || !store.accounts.contains(a)) {
      return Scaffold(appBar: AppBar(), body: const SizedBox());
    }
    final txs = _txsOf(store, a.id);
    final counts =
        a.kind == AccountKind.cash && CashCounterScreen.counts(a.currency);

    return Scaffold(
      appBar: AppBar(
        title: Text(a.name),
        actions: [
          IconButton(
            tooltip: 'Compartir',
            icon: Icon(
              AppIcons.users,
              color: a.shareId == null ? null : context.colors.primary,
            ),
            onPressed: () => openSharing(context, a),
          ),
          IconButton(
            tooltip: 'Editar billetera',
            icon: const Icon(AppIcons.pencil),
            onPressed: () => editAccount(context, a),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _balance(context, store, a),
          if (a.shareId != null) SharedWith(a),
          const SizedBox(height: 14),
          Row(
            spacing: 8,
            children: [
              ActionTile(
                AppIcons.arrowUpRight,
                'Gasto',
                () => openTxForm(context, accountId: a.id),
                primary: true,
              ),
              ActionTile(
                AppIcons.arrowDownLeft,
                'Ingreso',
                () => openTxForm(context, type: TxType.income, accountId: a.id),
              ),
              ActionTile(
                AppIcons.arrowLeftRight,
                'Pasar',
                store.accounts.length < 2
                    ? null
                    : () => openTxForm(
                        context,
                        type: TxType.transfer,
                        accountId: a.id,
                      ),
              ),
              if (counts)
                ActionTile(
                  AppIcons.banknote,
                  'Contar',
                  () => push(context, CashCounterScreen(currency: a.currency)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _month(context, store, a),
          const SizedBox(height: 12),
          _Block(
            title: 'Movimientos',
            trailing: txs.length > _latest
                ? TextButton(
                    onPressed: () => push(context, AccountHistoryScreen(a.id)),
                    child: const Text('Ver todos'),
                  )
                : null,
            child: txs.isEmpty
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                    child: Column(
                      spacing: 6,
                      children: [
                        const Text(
                          'Todavía no hay nada aquí',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Anota un gasto o un ingreso con los botones de arriba.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: context.muted),
                        ),
                      ],
                    ),
                  )
                : Column(
                    children: [
                      for (final t in txs.take(_latest))
                        TxTile(
                          t,
                          inAccount: a.id,
                          showDate: true,
                          onTap: () => openTxForm(context, tx: t),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _balance(BuildContext context, Store store, Account a) {
    final balance = store.balanceOf(a.id);
    // En la otra moneda de siempre, a la tasa que se haya puesto.
    final other = a.currency == 'CUP' ? 'USD' : 'CUP';
    final converted = store.convert(balance, a.currency, other);
    return Column(
      children: [
        Text('Dinero', style: TextStyle(color: context.muted)),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: DoubleRule(
            child: Amount(
              balance,
              currency: a.currency,
              style: const TextStyle(
                fontSize: 36,
                height: 1.25,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        if (converted != null && balance != 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Equivale a ${shown(context, money(converted, other))} a tu tasa',
              style: TextStyle(color: context.muted, fontSize: 12.5),
            ),
          ),
        TextButton.icon(
          onPressed: () => adjustMoney(context, a),
          icon: const Icon(AppIcons.slidersHorizontal, size: 18),
          label: const Text('Ajustar dinero'),
        ),
      ],
    );
  }

  Widget _month(BuildContext context, Store store, Account a) {
    final now = store.now();
    final month = DateTime(now.year, now.month - _back);
    final flow = store.accountFlow(a.id, month);
    final difference = flow.inflow - flow.outflow;
    // El año solo hace falta si no es el de ahora.
    final label = month.year == now.year
        ? monthName(month).split(' ').first
        : monthName(month);

    Widget arrow(String tooltip, IconData icon, VoidCallback? onPressed) =>
        IconButton(
          tooltip: tooltip,
          visualDensity: VisualDensity.compact,
          icon: Icon(icon, size: 18),
          color: context.colors.primary,
          onPressed: onPressed,
        );

    Widget figure(String title, String value, Color? color) => Expanded(
      child: Column(
        children: [
          Text(title, style: TextStyle(color: context.muted, fontSize: 12.5)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              shown(context, value),
              maxLines: 1,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );

    String signed(int cents) =>
        '${cents > 0
            ? '+'
            : cents < 0
            ? '−'
            : ''}${number(cents.abs())}';

    return _Block(
      title: _back == 0 ? 'Este mes' : 'Ese mes',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          arrow('Mes anterior', AppIcons.chevronLeft, () {
            setState(() => _back++);
          }),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          arrow(
            'Mes siguiente',
            AppIcons.chevronRight,
            _back == 0 ? null : () => setState(() => _back--),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            figure(
              'Entró',
              signed(flow.inflow),
              flow.inflow > 0 ? context.incomeColor : null,
            ),
            figure('Salió', signed(-flow.outflow), null),
            figure(
              'Diferencia',
              signed(difference),
              difference < 0
                  ? context.expenseColor
                  : difference > 0
                  ? context.incomeColor
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

List<Tx> _txsOf(Store store, String accountId) => store.data.txs
    .where((t) => t.accountId == accountId || t.toAccountId == accountId)
    .toList();

/// Bloque de doble filete con su título.
class _Block extends StatelessWidget {
  const _Block({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Framed(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        child,
      ],
    ),
  );
}

/// Todo lo que pasó en una billetera.
class AccountHistoryScreen extends StatelessWidget {
  const AccountHistoryScreen(this.accountId, {super.key});
  final String accountId;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final txs = _txsOf(store, accountId);
    return Scaffold(
      appBar: AppBar(title: Text(store.account(accountId)?.name ?? '')),
      body: ListView.builder(
        padding: const EdgeInsets.only(bottom: 32),
        itemCount: txs.length,
        itemBuilder: (context, i) => TxTile(
          txs[i],
          inAccount: accountId,
          showDate: true,
          onTap: () => openTxForm(context, tx: txs[i]),
        ),
      ),
    );
  }
}

class _AccountForm extends StatefulWidget {
  const _AccountForm(this.account);
  final Account? account;

  @override
  State<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<_AccountForm> {
  late final _name = TextEditingController(text: widget.account?.name);
  late final _initial = TextEditingController(
    text: widget.account == null || widget.account!.initial == 0
        ? ''
        : number(widget.account!.initial).replaceAll(',', ''),
  );
  late var _kind = widget.account?.kind ?? AccountKind.cash;
  late var _currency = widget.account?.currency ?? 'CUP';
  late final _color = widget.account?.color ?? palette.first;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _initial.dispose();
    super.dispose();
  }

  /// El saldo del móvil es su propia moneda: va con esa forma y solo con ella.
  void _pickKind(AccountKind kind, {required bool used}) => setState(() {
    _kind = kind;
    if (used) return;
    if (kind == AccountKind.mobile) {
      _currency = 'Saldo';
    } else if (_currency == 'Saldo') {
      _currency = 'CUP';
    }
  });

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      Haptics.play(Haptic.error);
      setState(() => _error = 'Ponle un nombre');
      return;
    }
    final initial = _initial.text.trim().isEmpty
        ? 0
        : parseCents(_initial.text);
    if (initial == null) {
      Haptics.play(Haptic.error);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La cantidad inicial no es válida')),
      );
      return;
    }
    final store = context.read<Store>();
    Navigator.pop(context);
    await store.saveAccount(
      Account(
        id: widget.account?.id ?? newId(),
        name: _name.text.trim(),
        currency: _currency,
        kind: _kind,
        color: _color,
        initial: initial,
        archived: widget.account?.archived ?? false,
        shareId: widget.account?.shareId,
        code: widget.account?.code,
        people: widget.account?.people,
      ),
    );
  }

  Future<void> _delete() async {
    final store = context.read<Store>();
    final a = widget.account!;
    final navigator = Navigator.of(context);
    if (a.shareId != null) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Está compartida'),
          content: const Text('Deja de compartirla antes de eliminarla.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
      return;
    }
    final ok = await confirm(
      context,
      'Eliminar ${a.name}',
      store.accountHasHistory(a.id)
          ? 'Tiene movimientos, así que se archivará: el historial se conserva.'
          : 'Esta billetera no tiene movimientos.',
    );
    if (!ok || !mounted) return;
    if (await store.removeAccount(a.id)) {
      navigator.pop();
    } else if (mounted) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Todavía tiene dinero'),
          content: const Text(
            'Transfiere o ajústalo a cero antes de eliminarla.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // La de otra persona la cambia ella.
    if (widget.account?.guest ?? false) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          SheetTitle(widget.account!.name),
          Text(
            'Esta billetera te la compartieron: su nombre y su dinero inicial '
            'los cambia quien la creó.',
            style: TextStyle(color: context.muted),
          ),
        ],
      );
    }
    final used =
        widget.account != null &&
        (widget.account!.shareId != null ||
            context.read<Store>().accountHasHistory(widget.account!.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        SheetTitle(
          widget.account == null ? 'Nueva billetera' : 'Editar billetera',
          onDelete: widget.account == null ? null : _delete,
        ),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Nombre',
            hintText: _kind == AccountKind.card
                ? 'BPA, BANDEC, Metropolitano…'
                : null,
            errorText: _error,
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final k in AccountKind.values)
              ChoiceChip(
                label: Text(k.label),
                selected: _kind == k,
                // Con historial la moneda no cambia, así que tampoco se pasa
                // de saldo a otra forma ni al revés.
                onSelected:
                    !used ||
                        k == widget.account!.kind ||
                        (k == AccountKind.mobile) == (_currency == 'Saldo')
                    ? (_) => _pickKind(k, used: used)
                    : null,
              ),
          ],
        ),
        if (_currency == 'Saldo')
          Text(
            'Se cuenta como Saldo, con la tasa que tú le pongas.',
            style: TextStyle(color: context.muted, fontSize: 12),
          )
        else ...[
          CurrencyPicker(
            value: _currency,
            enabled: !used,
            saldo: false,
            onChanged: (c) => setState(() => _currency = c),
          ),
          if (used)
            Text(
              'La moneda no se puede cambiar porque ya tiene movimientos.',
              style: TextStyle(color: context.muted, fontSize: 12),
            ),
        ],
        MoneyField(
          controller: _initial,
          currency: _currency,
          label: 'Dinero inicial',
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }
}
