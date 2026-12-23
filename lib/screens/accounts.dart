import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/seed.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../widgets/common.dart';
import 'home.dart';
import 'tx_form.dart';

Future<void> editAccount(BuildContext context, [Account? account]) =>
    showSheet<void>(context, _AccountForm(account));

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    return Scaffold(
      appBar: AppBar(title: const Text('Billeteras')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => editAccount(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Billetera'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          if (store.accounts.isEmpty)
            const EmptyState(
              icon: Icons.account_balance_wallet_rounded,
              title: 'Sin billeteras',
              message: 'Crea una para empezar a anotar movimientos.',
            ),
          for (final a in store.accounts)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                onTap: () => push(context, AccountScreen(a.id)),
                child: Row(
                  children: [
                    IconBubble(accountIcon(a.kind), Color(a.color)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${a.kind.label} · ${a.currency}',
                            style: TextStyle(color: context.muted),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      shown(context, money(store.balanceOf(a.id), a.currency)),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: store.balanceOf(a.id) < 0
                            ? context.expenseColor
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (store.balanceByCurrency.isNotEmpty) ...[
            const SectionTitle('Total por moneda'),
            AppCard(
              child: Column(
                children: [
                  for (final e in store.balanceByCurrency.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${Currency.of(e.key).flag}  '
                              '${Currency.of(e.key).name}',
                            ),
                          ),
                          Text(
                            shown(context, money(e.value, e.key)),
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

class AccountScreen extends StatelessWidget {
  const AccountScreen(this.accountId, {super.key});
  final String accountId;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final a = store.account(accountId);
    if (a == null || !store.accounts.contains(a)) {
      return Scaffold(appBar: AppBar(), body: const SizedBox());
    }
    final txs = store.data.txs
        .where((t) => t.accountId == a.id || t.toAccountId == a.id)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(a.name),
        actions: [
          IconButton(
            tooltip: 'Editar billetera',
            icon: const Icon(Icons.edit_rounded),
            onPressed: () => editAccount(context, a),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openTxForm(context, accountId: a.id),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Anotar'),
      ),
      // La cabecera es el primer elemento para que la lista pueda ser larga.
      body: ListView.builder(
        padding: const EdgeInsets.only(bottom: 96),
        itemCount: txs.length + 1,
        itemBuilder: (context, i) {
          if (i > 0) {
            final t = txs[i - 1];
            return TxTile(
              t,
              showDate: true,
              onTap: () => openTxForm(context, tx: t),
            );
          }
          return Padding(
            padding: const EdgeInsets.all(16),
            child: AppCard(
              child: Column(
                children: [
                  Text('Saldo', style: TextStyle(color: context.muted)),
                  FittedBox(
                    child: Text(
                      shown(context, money(store.balanceOf(a.id), a.currency)),
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      final value = await askAmount(
                        context,
                        title: '¿Cuánto hay en realidad?',
                        currency: a.currency,
                        message:
                            'Se anotará un ajuste por la diferencia, sin '
                            'contarlo como gasto ni ingreso.',
                        allowZero: true,
                      );
                      if (value != null) {
                        await store.adjustBalance(a.id, value);
                      }
                    },
                    icon: const Icon(Icons.tune_rounded),
                    label: const Text('Ajustar saldo'),
                  ),
                ],
              ),
            ),
          );
        },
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
  late var _color = widget.account?.color ?? palette.first;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _initial.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Ponle un nombre');
      return;
    }
    final initial = _initial.text.trim().isEmpty
        ? 0
        : parseCents(_initial.text);
    if (initial == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('El saldo inicial no es válido')),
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
      ),
    );
  }

  Future<void> _delete() async {
    final store = context.read<Store>();
    final a = widget.account!;
    final navigator = Navigator.of(context);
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
            'Transfiere o ajusta el saldo a cero antes de eliminarla.',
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
    final used =
        widget.account != null &&
        context.read<Store>().accountHasHistory(widget.account!.id);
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
          decoration: InputDecoration(labelText: 'Nombre', errorText: _error),
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final k in AccountKind.values)
              ChoiceChip(
                label: Text(k.label),
                selected: _kind == k,
                onSelected: (_) => setState(() => _kind = k),
              ),
          ],
        ),
        CurrencyPicker(
          value: _currency,
          enabled: !used,
          onChanged: (c) => setState(() => _currency = c),
        ),
        if (used)
          Text(
            'La moneda no se puede cambiar porque ya tiene movimientos.',
            style: TextStyle(color: context.muted, fontSize: 12),
          ),
        MoneyField(
          controller: _initial,
          currency: _currency,
          label: 'Saldo inicial',
        ),
        ColorPicker(
          value: _color,
          onChanged: (c) => setState(() => _color = c),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }
}
