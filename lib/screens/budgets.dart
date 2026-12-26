import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../widgets/common.dart';
import '../widgets/money_selector.dart' show currencyColor;
import '../util/app_icons.dart';

Color _colorFor(BuildContext context, double ratio) => ratio > 1
    ? context.expenseColor
    : ratio >= 0.8
    ? context.warningColor
    : context.incomeColor;

class BudgetsScreen extends StatelessWidget {
  const BudgetsScreen({super.key});

  Future<void> _edit(BuildContext context, Category category) async {
    final store = context.read<Store>();
    final value = await askAmount(
      context,
      title: category.name,
      currency: 'CUP',
      label: 'Presupuesto',
      stamp: 'CUP',
      stampColor: currencyColor(context, 'CUP'),
      message: 'Límite al mes. Pon 0 para quitar el presupuesto.',
      initial: store.data.budgets[category.id],
      allowZero: true,
    );
    if (value != null) await store.setBudget(category.id, value);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final now = store.now();
    final stats = store.monthStats(now);
    final daysLeft = DateTime(now.year, now.month + 1, 0).day - now.day + 1;
    final budgets = [
      for (final e in store.data.budgets.entries)
        if (store.category(e.key) case final category?)
          (category, e.value, stats.expenseByCategory[e.key] ?? 0),
    ]..sort((a, b) => (b.$3 / b.$2).compareTo(a.$3 / a.$2));
    final limit = budgets.fold<int>(0, (s, b) => s + b.$2);
    final spent = budgets.fold<int>(0, (s, b) => s + b.$3);

    return Scaffold(
      appBar: AppBar(title: const Text('Presupuestos')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final category = await showSheet<Category>(
            context,
            Builder(
              builder: (context) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SheetTitle('¿Para qué categoría?'),
                  for (final c in store.visibleCategories(income: false))
                    ListTile(
                      leading: IconBubble(iconFor(c.icon)),
                      title: Text(c.name),
                      onTap: () => Navigator.pop(context, c),
                    ),
                ],
              ),
            ),
          );
          if (category != null && context.mounted) {
            await _edit(context, category);
          }
        },
        icon: const Icon(AppIcons.plus),
        label: const Text('Presupuesto'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          if (budgets.isEmpty)
            const EmptyState(
              icon: AppIcons.gauge,
              title: 'Sin presupuestos',
              message:
                  'Decide cuánto quieres gastar al mes en comida, transporte '
                  'y lo demás, y te aviso si te pasas.',
            )
          else ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Gastado en ${monthName(now)}',
                    style: TextStyle(color: context.muted),
                  ),
                  Text(
                    shown(
                      context,
                      '${number(spent)} de ${money(limit, 'CUP')}',
                    ),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ProgressBar(spent / limit, _colorFor(context, spent / limit)),
                  const SizedBox(height: 10),
                  Text(
                    spent >= limit
                        ? 'Ya no queda margen este mes.'
                        : 'Puedes gastar ${shown(context, money(max(0, limit - spent) ~/ daysLeft, 'CUP'))} '
                              'al día ($daysLeft días restantes).',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final (category, budget, used) in budgets)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  onTap: () => _edit(context, category),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconBubble(iconFor(category.icon), size: 38),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              category.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            shown(
                              context,
                              '${number(used)} / ${number(budget)}',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ProgressBar(
                        used / budget,
                        _colorFor(context, used / budget),
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          shown(
                            context,
                            used > budget
                                ? 'Te pasaste por ${money(used - budget, 'CUP')}'
                                : 'Quedan ${money(budget - used, 'CUP')}',
                          ),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: _colorFor(context, used / budget),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
