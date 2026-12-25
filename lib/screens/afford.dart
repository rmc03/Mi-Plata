import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/device.dart';
import '../data/models.dart';
import '../data/planning.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/format.dart';
import '../util/haptics.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';
import '../widgets/motion.dart';
import 'goals.dart';
import 'tx_form.dart';

/// Antes de comprar: se escribe el precio y dice si da.
class AffordScreen extends StatefulWidget {
  const AffordScreen({super.key});

  @override
  State<AffordScreen> createState() => _AffordScreenState();
}

class _AffordScreenState extends State<AffordScreen> {
  final _price = TextEditingController();
  final _name = TextEditingController();

  @override
  void dispose() {
    _price.dispose();
    _name.dispose();
    super.dispose();
  }

  /// La billetera con la que se pagaría: la última usada o la más llena.
  String? _wallet(Store store) {
    for (final t in store.data.txs) {
      if (store.isCash(t.accountId)) return t.accountId;
    }
    final wallets = store.cashAccounts
      ..sort((a, b) => store.balanceOf(b.id) - store.balanceOf(a.id));
    return wallets.firstOrNull?.id;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final spare = store.freeMoney;
    final price = parseCents(_price.text) ?? 0;
    final name = _name.text.trim();
    final fits = price <= spare.free;
    final until = spare.payday ? 'el cobro' : 'fin de mes';

    return Scaffold(
      appBar: AppBar(title: const Text('¿Me da?')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text(
            'Cuánto cuesta, en CUP',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted, fontSize: 13),
          ),
          TextField(
            key: const ValueKey('precio'),
            controller: _price,
            autofocus: true,
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [amountInput],
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(hintText: '0'),
          ),
          TextField(
            key: const ValueKey('que'),
            controller: _name,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: '¿Qué es? (opcional)'),
          ),
          Resize(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: price <= 0
                  ? [_today(context, spare)]
                  : fits
                  ? [
                      _Verdict(
                        ok: true,
                        title: 'Sí da',
                        text: shown(
                          context,
                          'Lo libre por día baja de '
                          '${number(_round(spare.perDay()))} a '
                          '${money(_round(spare.perDay(price)), 'CUP')} '
                          'hasta $until.',
                        ),
                      ),
                      _account(context, spare, price),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () async {
                          final before = store.data.txs.length;
                          final navigator = Navigator.of(context);
                          await openTxForm(
                            context,
                            accountId: _wallet(store),
                            amount: price,
                            note: name,
                          );
                          // Ya se compró: la pregunta quedó respondida.
                          if (mounted && store.data.txs.length > before) {
                            navigator.pop();
                          }
                        },
                        icon: const Icon(AppIcons.check),
                        label: const Text('Anotar la compra'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () =>
                            openGoalForm(context, name: name, target: price),
                        icon: const Icon(AppIcons.flag),
                        label: const Text('Guardar como meta'),
                      ),
                    ]
                  : [
                      _Verdict(
                        ok: false,
                        title: 'Todavía no',
                        text: shown(
                          context,
                          'Faltan ${money(price - spare.free, 'CUP')} para no '
                          'tocar lo que ya tiene destino.',
                        ),
                      ),
                      _account(context, spare, price),
                      ..._later(context, store, spare, price),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () => openGoalForm(
                          context,
                          name: name,
                          target: price,
                          deadline: spare.payday ? spare.until : null,
                        ),
                        icon: const Icon(AppIcons.flag),
                        label: const Text('Crear una meta'),
                      ),
                      if (spare.payday &&
                          Device.supported &&
                          store.settings.reminders) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            Haptics.play(Haptic.success);
                            await store.addWish(
                              Wish(id: newId(), name: name, date: spare.until),
                            );
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Aviso anotado para el '
                                  '${shortDate(spare.until)}',
                                ),
                              ),
                            );
                          },
                          icon: const Icon(AppIcons.bell),
                          label: const Text('Avisar el día del cobro'),
                        ),
                      ],
                    ],
            ),
          ),
        ],
      ),
    );
  }

  /// Sin céntimos, que aquí son una orientación.
  static int _round(int cents) => cents ~/ 100 * 100;

  /// Lo que hay libre antes de preguntar nada.
  Widget _today(BuildContext context, FreeMoney m) => _Block(
    title: 'Hoy',
    rows: [
      ..._reserved(context, m),
      LedgerLine('Libre', number(m.free), color: _tone(context, m.free)),
      LedgerLine(
        'Libre por día',
        number(_round(m.perDay())),
        detail: m.days == 1
            ? 'Queda 1 día'
            : 'Quedan ${m.days} días, hasta el ${shortDate(m.until)}',
      ),
    ],
  );

  Widget _account(BuildContext context, FreeMoney m, int price) => _Block(
    title: 'La cuenta',
    rows: [
      ..._reserved(context, m),
      LedgerLine('Libre hoy', number(m.free)),
      LedgerLine('Esta compra', '−${number(price)}'),
      LedgerLine(
        price <= m.free ? 'Queda' : 'Faltan',
        number((m.free - price).abs()),
        color: price <= m.free ? context.incomeColor : context.expenseColor,
      ),
    ],
  );

  /// Lo que se descuenta del dinero en pesos.
  List<Widget> _reserved(BuildContext context, FreeMoney m) => [
    LedgerLine('Dinero en CUP', number(m.cash), detail: 'Sin saldo móvil'),
    if (m.fixed > 0)
      LedgerLine(
        'Pagos fijos',
        '−${number(m.fixed)}',
        detail: 'Antes ${m.payday ? 'del cobro' : 'de fin de mes'}',
      ),
    if (m.parts > 0)
      LedgerLine(
        'Apartado en el reparto',
        '−${number(m.parts)}',
        detail: 'Comida y demás sin gastar',
      ),
    if (m.savings > 0) LedgerLine('Ahorro apartado', '−${number(m.savings)}'),
  ];

  Color? _tone(BuildContext context, int value) =>
      value < 0 ? context.expenseColor : context.incomeColor;

  /// Si con el próximo cobro ya daría, decirlo.
  List<Widget> _later(
    BuildContext context,
    Store store,
    FreeMoney m,
    int price,
  ) {
    if (!m.payday) return const [];
    var income = 0;
    for (final r in store.data.recurring) {
      if (!r.isIncome || r.isFrequent || !store.isCash(r.accountId)) continue;
      final end = m.until.add(const Duration(days: 1));
      if (store.pendingDates(r, end).contains(m.until)) income += r.amount;
    }
    if (income <= 0 || price > m.free + income) return const [];
    return [
      const SizedBox(height: 12),
      Framed(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(AppIcons.calendarClock, color: context.colors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Con el cobro del ${shortDate(m.until)} sí',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    shown(context, 'Entran ${money(income, 'CUP')}'),
                    style: TextStyle(color: context.muted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ];
  }
}

class _Verdict extends StatelessWidget {
  const _Verdict({required this.ok, required this.title, required this.text});

  final bool ok;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Verdict(
      icon: ok ? AppIcons.check : AppIcons.x,
      color: ok ? context.incomeColor : context.expenseColor,
      title: title,
      text: text,
    ),
  );
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Section(
    title: title,
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    child: Column(children: rows),
  );
}
