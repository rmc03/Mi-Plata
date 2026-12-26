import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../widgets/common.dart';
import '../widgets/ticket_menu.dart';
import '../widgets/ledger.dart';
import 'home.dart';
import 'rates.dart';
import '../util/app_icons.dart';

class ConverterScreen extends StatefulWidget {
  const ConverterScreen({super.key});

  @override
  State<ConverterScreen> createState() => _ConverterScreenState();
}

class _ConverterScreenState extends State<ConverterScreen> {
  final _amount = TextEditingController(text: '1');
  var _from = 'USD';

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cents = parseCents(_amount.text) ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Convertidor')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          MoneyField(
            controller: _amount,
            currency: _from,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          CurrencyPicker(
            value: _from,
            onChanged: (c) => setState(() => _from = c),
          ),
          Section(
            title: 'Equivale a',
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              children: [
                for (final c in Currency.all)
                  if (c.code != _from)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Expanded(child: Text(c.name)),
                          Text(
                            switch (store.convert(cents, _from, c.code)) {
                              final v? => money(v, c.code),
                              null => 'sin tasa',
                            },
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => push(context, const RatesScreen()),
            child: const Text('Cambiar las tasas'),
          ),
        ],
      ),
    );
  }
}

const _notes = <String, List<int>>{
  'CUP': [20000, 10000, 5000, 2000, 1000, 500, 200, 100, 50, 20, 10, 5, 3, 1],
  'USD': [100, 50, 20, 10, 5, 2, 1],
  'EUR': [500, 200, 100, 50, 20, 10, 5],
};

class CashCounterScreen extends StatefulWidget {
  const CashCounterScreen({super.key, this.currency = 'CUP'});

  final String currency;

  /// Si hay billetes de esa moneda para contar.
  static bool counts(String currency) => _notes.containsKey(currency);

  @override
  State<CashCounterScreen> createState() => _CashCounterScreenState();
}

class _CashCounterScreenState extends State<CashCounterScreen> {
  late var _currency = widget.currency;
  final _counts = <String, TextEditingController>{};

  TextEditingController _controller(int note) =>
      _counts.putIfAbsent('$_currency-$note', TextEditingController.new);

  int _count(int note) => int.tryParse(_controller(note).text) ?? 0;

  @override
  void dispose() {
    for (final c in _counts.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _step(int note, int delta) {
    final value = (_count(note) + delta).clamp(0, 999999);
    setState(() => _controller(note).text = value == 0 ? '' : '$value');
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final notes = _notes[_currency]!;
    final total = notes.fold<int>(0, (s, n) => s + n * _count(n)) * 100;
    final bills = notes.fold<int>(0, (s, n) => s + _count(n));
    final accounts = store.accounts
        .where((a) => a.currency == _currency && a.kind == AccountKind.cash)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Contador de efectivo'),
        actions: [
          IconButton(
            tooltip: 'Poner en cero',
            icon: const Icon(AppIcons.refreshCw),
            onPressed: () => setState(() {
              for (final n in notes) {
                _controller(n).clear();
              }
            }),
          ),
        ],
      ),
      body: Column(
        children: [
          Segments<String>(
            options: [for (final c in _notes.keys) (c, c)],
            value: _currency,
            onChanged: (c) => setState(() => _currency = c),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              key: ValueKey(_currency),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final note in notes)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 60,
                          child: Text(
                            number(note * 100),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Quitar uno de $note',
                          onPressed: () => _step(note, -1),
                          icon: const Icon(AppIcons.circleMinus),
                        ),
                        SizedBox(
                          width: 72,
                          child: TextField(
                            controller: _controller(note),
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              isDense: true,
                              hintText: '0',
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Sumar uno de $note',
                          onPressed: () => _step(note, 1),
                          icon: const Icon(AppIcons.circlePlus),
                        ),
                        Expanded(
                          child: Text(
                            _count(note) == 0
                                ? ''
                                : number(note * _count(note) * 100),
                            textAlign: TextAlign.end,
                            style: TextStyle(color: context.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bills == 1 ? '1 billete' : '$bills billetes',
                            style: TextStyle(color: context.muted),
                          ),
                          FittedBox(
                            child: Text(
                              money(total, _currency),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (accounts.isNotEmpty && total > 0)
                      MenuButton<Account>(
                        tooltip: 'Guardar en billetera',
                        label: 'Guardar en billetera',
                        options: [
                          for (final a in accounts)
                            MenuOption(
                              a,
                              a.name,
                              icon: accountIcon(a.kind, a.currency),
                              detail: shown(
                                context,
                                money(store.balanceOf(a.id), a.currency),
                              ),
                            ),
                        ],
                        onSelected: (a) async {
                          final messenger = ScaffoldMessenger.of(context);
                          final ok = await confirm(
                            context,
                            'Ajustar ${a.name}',
                            'La billetera pasará de '
                                '${money(store.balanceOf(a.id), a.currency)} a '
                                '${money(total, a.currency)}.',
                            action: 'Ajustar',
                          );
                          if (!ok) return;
                          await store.adjustBalance(a.id, total);
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('Billetera actualizada'),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
