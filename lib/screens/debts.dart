import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';

class DebtsScreen extends StatelessWidget {
  const DebtsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Deudas'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Por pagar'),
              Tab(text: 'Por cobrar'),
            ],
          ),
        ),
        floatingActionButton: Builder(
          builder: (context) => FloatingActionButton.extended(
            onPressed: () => showSheet<void>(
              context,
              _DebtForm(DefaultTabController.of(context).index == 0),
            ),
            icon: const Icon(AppIcons.plus),
            label: const Text('Deuda'),
          ),
        ),
        body: TabBarView(
          children: [
            _DebtList(store, iOwe: true),
            _DebtList(store, iOwe: false),
          ],
        ),
      ),
    );
  }
}

class _DebtList extends StatelessWidget {
  const _DebtList(this.store, {required this.iOwe});
  final Store store;
  final bool iOwe;

  @override
  Widget build(BuildContext context) {
    final debts = store.data.debts.where((d) => d.iOwe == iOwe).toList()
      ..sort(
        (a, b) => a.settled == b.settled
            ? b.date.compareTo(a.date)
            : (a.settled ? 1 : -1),
      );
    final totals = <String, int>{};
    for (final d in debts) {
      if (!d.settled) {
        totals[d.currency] = (totals[d.currency] ?? 0) + d.pending;
      }
    }
    final color = iOwe ? context.expenseColor : context.incomeColor;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        if (debts.isEmpty)
          EmptyState(
            icon: AppIcons.handshake,
            title: iOwe ? 'No debes nada' : 'Nadie te debe',
            message: 'Anota aquí los préstamos para que no se te olviden.',
          ),
        if (totals.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              child: Column(
                children: [
                  Text(
                    iOwe ? 'Total por pagar' : 'Total por cobrar',
                    style: TextStyle(color: context.muted),
                  ),
                  for (final e in totals.entries)
                    Amount(
                      e.value,
                      currency: e.key,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                ],
              ),
            ),
          ),
        for (final d in debts)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              onTap: () => showSheet<void>(context, _DebtDetail(d.id)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: color.withValues(alpha: 0.15),
                        foregroundColor: color,
                        child: Text(d.person.characters.first.toUpperCase()),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              d.person,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              d.settled
                                  ? 'Saldada ✓'
                                  : d.due != null
                                  ? 'Vence el ${fullDate(d.due!)}'
                                  : 'Desde el ${fullDate(d.date)}',
                              style: TextStyle(
                                color:
                                    !d.settled &&
                                        d.due != null &&
                                        d.due!.isBefore(dayOf(store.now()))
                                    ? context.expenseColor
                                    : context.muted,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Amount(
                        d.pending,
                        currency: d.currency,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  if (!d.settled && d.paid > 0) ...[
                    const SizedBox(height: 10),
                    ProgressBar(d.paid / d.amount, color, height: 6),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Billetera opcional de la que sale o a la que entra el dinero.
class _OptionalAccount extends StatelessWidget {
  const _OptionalAccount({
    required this.accounts,
    required this.value,
    required this.onChanged,
  });

  final List<Account> accounts;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      ChoiceChip(
        label: const Text('No mover'),
        selected: value == null,
        onSelected: (_) => onChanged(null),
      ),
      for (final a in accounts)
        ChoiceChip(
          label: Text(a.name),
          selected: value == a.id,
          onSelected: (_) => onChanged(a.id),
        ),
    ],
  );
}

class _DebtDetail extends StatelessWidget {
  const _DebtDetail(this.id);
  final String id;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = store.data.debts.where((d) => d.id == id).firstOrNull;
    if (d == null) return const SizedBox();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(
          d.iOwe ? 'Por pagar a ${d.person}' : 'Por cobrar a ${d.person}',
          onDelete: () async {
            final ok = await confirm(
              context,
              'Eliminar deuda',
              'También se borrarán los movimientos que generó en tus '
                  'billeteras.',
            );
            if (!ok || !context.mounted) return;
            Navigator.pop(context);
            await store.deleteDebt(d);
          },
        ),
        Text(
          shown(
            context,
            'Pendiente: ${money(d.pending, d.currency)} '
            'de ${number(d.amount)}',
          ),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        if (d.note.isNotEmpty) Text(d.note),
        const SizedBox(height: 14),
        if (!d.settled)
          FilledButton(
            onPressed: () =>
                showSheet<void>(context, _PaymentForm(d.id, d.pending)),
            child: Text(d.iOwe ? 'Registrar pago' : 'Registrar cobro'),
          ),
        for (final p in d.payments.reversed)
          ListTile(
            dense: true,
            leading: const Icon(AppIcons.circleCheck),
            title: Text(fullDate(p.date)),
            trailing: Text(
              shown(context, money(p.amount, d.currency)),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }
}

class _PaymentForm extends StatefulWidget {
  const _PaymentForm(this.debtId, this.pending);
  final String debtId;
  final int pending;

  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  late final _amount = TextEditingController(
    text: number(widget.pending).replaceAll(',', ''),
  );
  String? _accountId;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final debt = store.data.debts
        .where((d) => d.id == widget.debtId)
        .firstOrNull;
    if (debt == null) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        SheetTitle(debt.iOwe ? 'Registrar pago' : 'Registrar cobro'),
        MoneyField(controller: _amount, currency: debt.currency, error: _error),
        Text(debt.iOwe ? '¿De dónde sale?' : '¿Dónde entra?'),
        _OptionalAccount(
          accounts: store.accounts
              .where((a) => a.currency == debt.currency)
              .toList(),
          value: _accountId,
          onChanged: (id) => setState(() => _accountId = id),
        ),
        FilledButton(
          onPressed: () async {
            final value = parseCents(_amount.text) ?? 0;
            if (value <= 0 || value > debt.pending) {
              Haptics.play(Haptic.error);
              setState(() => _error = 'Entre 0 y ${number(debt.pending)}');
              return;
            }
            if (value >= debt.pending) Haptics.play(Haptic.success);
            Navigator.pop(context);
            await store.payDebt(debt, value, accountId: _accountId);
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _DebtForm extends StatefulWidget {
  const _DebtForm(this.iOwe);
  final bool iOwe;

  @override
  State<_DebtForm> createState() => _DebtFormState();
}

class _DebtFormState extends State<_DebtForm> {
  final _person = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  late var _iOwe = widget.iOwe;
  var _currency = 'CUP';
  late DateTime _date = context.read<Store>().now();
  DateTime? _due;
  String? _accountId;
  String? _personError, _amountError;

  @override
  void dispose() {
    _person.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        const SheetTitle('Nueva deuda'),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: true, label: Text('Por pagar')),
            ButtonSegment(value: false, label: Text('Por cobrar')),
          ],
          selected: {_iOwe},
          onSelectionChanged: (s) => setState(() => _iOwe = s.first),
        ),
        TextField(
          controller: _person,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: _iOwe ? '¿A quién le debes?' : '¿Quién te debe?',
            errorText: _personError,
          ),
        ),
        CurrencyPicker(
          value: _currency,
          onChanged: (c) => setState(() {
            _currency = c;
            _accountId = null;
          }),
        ),
        MoneyField(
          controller: _amount,
          currency: _currency,
          error: _amountError,
        ),
        DateButton(
          label: 'Fecha del préstamo',
          value: _date,
          onChanged: (d) => setState(() => _date = d!),
        ),
        DateButton(
          label: 'Vence (opcional)',
          value: _due,
          clearable: true,
          onChanged: (d) => setState(() => _due = d),
        ),
        TextField(
          controller: _note,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Nota (opcional)'),
        ),
        Text(
          _iOwe
              ? '¿El dinero entró a alguna billetera?'
              : '¿El dinero salió de alguna billetera?',
        ),
        _OptionalAccount(
          accounts: store.accounts
              .where((a) => a.currency == _currency)
              .toList(),
          value: _accountId,
          onChanged: (id) => setState(() => _accountId = id),
        ),
        FilledButton(
          onPressed: () async {
            final amount = parseCents(_amount.text) ?? 0;
            setState(() {
              _personError = _person.text.trim().isEmpty
                  ? 'Escribe el nombre'
                  : null;
              _amountError = amount <= 0 ? 'Escribe un monto' : null;
            });
            if (_personError != null || _amountError != null) {
              Haptics.play(Haptic.error);
              return;
            }
            Navigator.pop(context);
            await store.addDebt(
              Debt(
                id: newId(),
                iOwe: _iOwe,
                person: _person.text.trim(),
                currency: _currency,
                amount: amount,
                date: _date,
                due: _due,
                note: _note.text.trim(),
              ),
              accountId: _accountId,
            );
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
