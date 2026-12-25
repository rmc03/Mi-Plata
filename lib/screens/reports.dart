import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/ledger.dart';
import 'outlook.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  var _yearly = false;
  var _showIncome = false;
  var _ahead = false;
  var _offset = 0;

  /// null: todo convertido a CUP.
  String? _currency;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final now = store.now();
    final from = _yearly
        ? DateTime(now.year + _offset)
        : DateTime(now.year, now.month + _offset);
    final to = _yearly
        ? DateTime(from.year + 1)
        : DateTime(from.year, from.month + 1);
    final used = {for (final t in store.data.txs) t.currency};
    final filter = used.contains(_currency) ? _currency : null;
    final code = filter ?? 'CUP';
    final stats = store.stats(from, to, currency: filter);

    final byCategory = _showIncome
        ? stats.incomeByCategory
        : stats.expenseByCategory;
    final total = _showIncome ? stats.income : stats.expense;
    final entries = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Días transcurridos del período, para el promedio diario.
    final today = DateTime.utc(now.year, now.month, now.day);
    final start = DateTime.utc(from.year, from.month, from.day);
    final end = DateTime.utc(to.year, to.month, to.day);
    final days = max(
      1,
      (today.isBefore(end) ? today.difference(start).inDays + 1 : null) ??
          end.difference(start).inDays,
    );

    final bars = [
      if (_yearly)
        for (var m = 1; m <= 12; m++) DateTime(from.year, m)
      else
        for (var i = 5; i >= 0; i--) DateTime(from.year, from.month - i),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Text(
          'Informes',
          style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Segments<bool>(
          options: const [(false, 'Historial'), (true, 'Proyección')],
          value: _ahead,
          onChanged: (ahead) => setState(() => _ahead = ahead),
        ),
        if (_ahead)
          const ProjectionView()
        else ...[
          const SizedBox(height: 10),
          Segments<bool>(
            options: const [(false, 'Por mes'), (true, 'Por año')],
            value: _yearly,
            onChanged: (yearly) => setState(() {
              _yearly = yearly;
              _offset = 0;
            }),
          ),
          MonthSelector(
            label: _yearly ? '${from.year}' : monthName(from),
            onPrevious: () => setState(() => _offset--),
            onNext: _offset >= 0 ? null : () => setState(() => _offset++),
          ),
          if (used.any((c) => c != 'CUP'))
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Todo en CUP'),
                  selected: filter == null,
                  onSelected: (_) => setState(() => _currency = null),
                ),
                for (final c in used)
                  ChoiceChip(
                    label: Text('Solo $c'),
                    selected: filter == c,
                    onSelected: (_) => setState(() => _currency = c),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          Row(
            spacing: 10,
            children: [
              _Summary('Ingresos', stats.income, code, context.incomeColor),
              _Summary('Gastos', stats.expense, code, context.expenseColor),
            ],
          ),
          const SizedBox(height: 10),
          AppCard(
            child: Column(
              children: [
                _line(
                  stats.balance >= 0 ? 'Sobrante' : 'Déficit',
                  DoubleRule(
                    color: context.colors.outline,
                    child: Amount(
                      stats.balance.abs(),
                      currency: code,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: stats.balance >= 0
                            ? context.incomeColor
                            : context.expenseColor,
                      ),
                    ),
                  ),
                ),
                if (stats.income > 0 && stats.balance > 0)
                  _line(
                    'Ahorro de ingresos',
                    Text(
                      shown(
                        context,
                        '${(stats.balance * 100 / stats.income).round()} %',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                _line(
                  'Gasto promedio diario',
                  Amount(
                    (stats.expense / days).round(),
                    currency: code,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          if (stats.unconverted > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '⚠ ${stats.unconverted} movimientos sin tasa no están incluidos.',
                style: TextStyle(color: context.warningColor),
              ),
            ),
          Section(
            title: 'Por categoría',
            trailing: SizedBox(
              width: 172,
              child: Segments<bool>(
                ruled: false,
                options: const [(false, 'Gastos'), (true, 'Ingresos')],
                value: _showIncome,
                onChanged: (v) => setState(() => _showIncome = v),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Resize(
              child: Column(
                children: [
                  Amount(
                    total,
                    currency: code,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (entries.isEmpty)
                    Text(
                      'Sin datos en este período',
                      style: TextStyle(color: context.muted),
                    ),
                  for (final e in entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          IconBubble(
                            iconFor(store.category(e.key)?.icon),
                            size: 36,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        store.category(e.key)?.name ?? 'Otros',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Amount(
                                      e.value,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    SizedBox(
                                      width: 46,
                                      child: Text(
                                        '${(e.value * 100 / total).round()} %',
                                        textAlign: TextAlign.end,
                                        style: TextStyle(
                                          color: context.muted,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                ProgressBar(
                                  // Relativa a la mayor, para comparar mejor.
                                  e.value / entries.first.value,
                                  context.muted,
                                  height: 5,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          Section(
            title: _yearly ? 'Mes a mes' : 'Últimos 6 meses',
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: BarsChart(
              key: ValueKey('$_yearly$_offset$filter'),
              currency: code,
              groups: [
                for (final m in bars)
                  () {
                    final s = store.monthStats(m, currency: filter);
                    return BarGroup(
                      '${shortMonth(m)} ${m.year}',
                      s.income,
                      s.expense,
                    );
                  }(),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// Una fila de la cuenta, con su renglón.
  Widget _line(String label, Widget value) => Container(
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: context.line)),
    ),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        value,
      ],
    ),
  );
}

class _Summary extends StatelessWidget {
  const _Summary(this.label, this.value, this.currency, this.color);

  final String label;
  final int value;
  final String currency;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: context.muted)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Amount(
              value,
              currency: currency,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
