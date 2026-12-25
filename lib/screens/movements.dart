import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import '../widgets/selection.dart';
import 'tx_form.dart';
import '../util/app_icons.dart';

enum _Filter {
  all('Todos'),
  expense('Gastos'),
  income('Ingresos'),
  transfer('Transferencias'),
  other('Préstamos y ajustes');

  const _Filter(this.label);
  final String label;

  bool accepts(TxType t) => switch (this) {
    all => true,
    expense => t == TxType.expense,
    income => t == TxType.income,
    transfer => t == TxType.transfer,
    other => t == TxType.moneyIn || t == TxType.moneyOut,
  };
}

class MovementsScreen extends StatefulWidget {
  const MovementsScreen({super.key});

  @override
  State<MovementsScreen> createState() => _MovementsScreenState();
}

class _MovementsScreenState extends State<MovementsScreen> {
  late DateTime _month = monthStart(context.read<Store>().now());
  var _filter = _Filter.all;
  String? _accountId;
  final _search = TextEditingController();

  /// Lo que se ve ahora, para «Todos».
  var _visible = const <String>[];

  /// Cambiar de mes o de filtro suelta lo marcado: nadie debe borrar algo
  /// que ya no ve.
  void _change(VoidCallback change) {
    context.read<TxSelection>().clear();
    setState(change);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(Store store, Tx t, String query) {
    final text = [
      t.note,
      store.category(t.categoryId)?.name ?? '',
      store.account(t.accountId)?.name ?? '',
      store.account(t.toAccountId)?.name ?? '',
      t.currency,
      number(t.amount).replaceAll(',', ''),
    ].join(' ').toLowerCase();
    return text.contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final query = _search.text.trim().toLowerCase();
    final filtered = [
      for (final t in store.data.txs)
        // Al buscar se mira en todo el historial.
        if ((query.isNotEmpty || sameMonth(t.date, _month)) &&
            _filter.accepts(t.type) &&
            (_accountId == null ||
                t.accountId == _accountId ||
                t.toAccountId == _accountId) &&
            (query.isEmpty || _matches(store, t, query)))
          t,
    ];

    _visible = [for (final t in filtered) t.id];
    final selecting = context.select<TxSelection, bool>((s) => s.active);

    // Lista plana de encabezados (DateTime) y movimientos.
    final rows = <Object>[];
    for (final t in filtered) {
      final day = dayOf(t.date);
      if (rows.whereType<DateTime>().lastOrNull != day) rows.add(day);
      rows.add(t);
    }

    int dayTotal(DateTime day) {
      var total = 0;
      for (final t in filtered.where((t) => dayOf(t.date) == day)) {
        if (t.type == TxType.income) total += store.cupValue(t) ?? 0;
        if (t.type == TxType.expense) total -= store.cupValue(t) ?? 0;
      }
      return total;
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Movimientos',
              style: context.text.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(
            controller: _search,
            onChanged: (_) => _change(() {}),
            decoration: InputDecoration(
              hintText: 'Buscar por nota, categoría o monto',
              prefixIcon: const Icon(AppIcons.search, size: 20),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar búsqueda',
                      icon: const Icon(AppIcons.x),
                      onPressed: () => _change(_search.clear),
                    ),
              isDense: true,
            ),
          ),
        ),
        if (query.isEmpty)
          MonthSelector(
            label: monthName(_month),
            onPrevious: () => _change(() => _month = addMonths(_month, -1)),
            onNext: () => _change(() => _month = addMonths(_month, 1)),
          )
        else
          Padding(
            padding: const EdgeInsets.all(10),
            child: Text('${filtered.length} resultados en todo el historial'),
          ),
        if (query.isEmpty) _Totals(store.monthStats(_month)),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            spacing: 8,
            children: [
              PopupMenuButton<String>(
                tooltip: 'Filtrar por billetera',
                onSelected: (id) =>
                    _change(() => _accountId = id.isEmpty ? null : id),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: '',
                    child: Text('Todas las billeteras'),
                  ),
                  for (final a in store.data.accounts)
                    PopupMenuItem(value: a.id, child: Text(a.name)),
                ],
                child: Chip(
                  avatar: const Icon(AppIcons.listFilter, size: 18),
                  label: Text(store.account(_accountId)?.name ?? 'Billetera'),
                ),
              ),
              for (final f in _Filter.values)
                ChoiceChip(
                  label: Text(f.label),
                  selected: _filter == f,
                  onSelected: (_) => _change(() => _filter = f),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: rows.isEmpty
              ? const SingleChildScrollView(
                  child: EmptyState(
                    icon: AppIcons.searchX,
                    title: 'Nada por aquí',
                    message: 'No hay movimientos con estos filtros.',
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
                    final row = rows[i];
                    if (row is DateTime) {
                      final total = dayTotal(row);
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                dayLabel(row, store.now()),
                                style: TextStyle(
                                  color: context.muted,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                            if (total != 0)
                              Text(
                                shown(
                                  context,
                                  '${total > 0 ? '+' : ''}${money(total, 'CUP')}',
                                ),
                                style: TextStyle(
                                  color: context.muted,
                                  fontSize: 12.5,
                                ),
                              ),
                          ],
                        ),
                      );
                    }
                    final t = row as Tx;
                    return Dismissible(
                      key: ValueKey(t.id),
                      direction: selecting
                          ? DismissDirection.none
                          : DismissDirection.endToStart,
                      background: Container(
                        color: context.expenseColor,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 24),
                        child: const Icon(AppIcons.trash2, color: Colors.white),
                      ),
                      onDismissed: (_) => deleteWithUndo(context, t),
                      // Sin relleno: un renglón por movimiento, sobre el papel.
                      child: Material(
                        type: MaterialType.transparency,
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: context.line),
                            ),
                          ),
                          child: SelectableTx(t, scope: () => _visible),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// Ingresos, gastos y neto del mes elegido.
class _Totals extends StatelessWidget {
  const _Totals(this.stats);
  final Stats stats;

  @override
  Widget build(BuildContext context) {
    Widget cell(String label, int value, {String sign = '', Color? color}) =>
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: context.muted, fontSize: 12)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Amount(
                  value,
                  sign: sign,
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
              ),
            ],
          ),
        );

    final net = stats.balance;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Row(
        spacing: 8,
        children: [
          cell('Ingresos', stats.income, sign: '+', color: context.incomeColor),
          cell('Gastos', stats.expense, sign: '−'),
          cell(
            'Neto',
            net.abs(),
            sign: net < 0 ? '−' : '+',
            color: net < 0 ? context.expenseColor : context.incomeColor,
          ),
        ],
      ),
    );
  }
}
