import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/ledger.dart';
import 'accounts.dart';
import 'backup.dart';
import 'budgets.dart';
import 'rates.dart';
import 'recurring.dart';
import 'tools.dart';
import 'tx_form.dart';

void push(BuildContext context, Widget screen) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

/// Separación entre los botones y entre las cifras que van sobre ellos.
const _gap = 8.0;

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onSeeAll});

  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final settings = store.settings;
    final accounts = store.accounts;
    final recent = store.data.txs.take(5).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                settings.name.isEmpty ? 'Mi Plata' : 'Hola, ${settings.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              monthName(store.now()),
              style: TextStyle(color: context.muted, fontSize: 13),
            ),
            IconButton(
              tooltip: settings.hideBalances
                  ? 'Mostrar cantidades'
                  : 'Ocultar cantidades',
              onPressed: () =>
                  store.updateSettings((s) => s.hideBalances = !s.hideBalances),
              icon: Icon(
                settings.hideBalances ? AppIcons.eyeOff : AppIcons.eye,
                size: 20,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const _Balance(),
        const _MonthFlow(),
        Resize(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _alerts(context, store),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          spacing: _gap,
          children: [
            _Action(
              AppIcons.arrowLeftRight,
              'Cambiar',
              accounts.length < 2
                  ? null
                  : () => openTxForm(context, type: TxType.transfer),
            ),
            _Action(
              AppIcons.calculator,
              'Convertir',
              () => push(context, const ConverterScreen()),
            ),
            _Action(
              AppIcons.banknote,
              'Contar',
              () => push(context, const CashCounterScreen()),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _Panel(
          title: 'Cuentas',
          actions: [
            ('Tasas', () => push(context, const RatesScreen())),
            ('Administrar', () => push(context, const AccountsScreen())),
          ],
          children: [
            for (final group in store.groupedAccounts)
              if (group.length == 1)
                _AccountRow(group.single)
              else
                Column(
                  children: [
                    TransferHeader(group),
                    for (final a in group) _AccountRow(a, nested: true),
                  ],
                ),
            if (accounts.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Aún no tienes billeteras.',
                  style: TextStyle(color: context.muted),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        _Panel(
          title: 'Últimos movimientos',
          actions: [if (recent.isNotEmpty) ('Ver todos', onSeeAll)],
          children: [
            for (final t in recent)
              TxTile(
                t,
                showDate: true,
                onTap: () => openTxForm(context, tx: t),
              ),
            if (recent.isEmpty)
              const EmptyState(
                icon: AppIcons.receiptText,
                title: 'Aún no hay movimientos',
                message: 'Toca + para registrar tu primer gasto o ingreso.',
              ),
          ],
        ),
      ],
    );
  }

  List<Widget> _alerts(BuildContext context, Store store) {
    Widget alert(
      IconData icon,
      String title,
      String message,
      Color color,
      VoidCallback? onTap,
    ) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    message,
                    style: TextStyle(color: context.muted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            if (onTap != null) const Icon(AppIcons.chevronRight),
          ],
        ),
      ),
    );

    final due = store.dueRecurring();
    final month = store.monthStats(store.now());
    final over = [
      for (final b in store.data.budgets.entries)
        if ((month.expenseByCategory[b.key] ?? 0) > b.value)
          store.category(b.key)?.name ?? '',
    ];
    return [
      if (store.saveError != null)
        alert(
          AppIcons.circleAlert,
          'No se pudo guardar',
          'Revisa el espacio del teléfono y exporta un respaldo.',
          context.expenseColor,
          () => push(context, const BackupScreen()),
        ),
      if (due.isNotEmpty)
        alert(
          AppIcons.calendarClock,
          due.length == 1
              ? 'Pendiente: ${due.first.name}'
              : '${due.length} pagos fijos pendientes',
          '${dayLabel(due.first.nextDate, store.now())} · '
          '${shown(context, money(due.first.amount, store.account(due.first.accountId)?.currency ?? ''))}',
          context.warningColor,
          () => push(context, const RecurringScreen()),
        ),
      if (over.isNotEmpty)
        alert(
          AppIcons.triangleAlert,
          'Presupuesto superado',
          over.join(', '),
          context.expenseColor,
          () => push(context, const BudgetsScreen()),
        ),
    ];
  }
}

/// Dinero total y de qué monedas se compone.
class _Balance extends StatelessWidget {
  const _Balance();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final missing = store.missingRates;
    final currencies = <String>{
      'CUP',
      for (final c in ['USD', 'EUR', 'Clásica'])
        if (store.rateOf(c) != null) c,
    }.toList();
    final currency = currencies.contains(store.settings.displayCurrency)
        ? store.settings.displayCurrency
        : 'CUP';
    final total = store.netWorth(currency) ?? 0;

    final parts = store.composition.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sum = parts.fold<int>(0, (s, e) => s + e.value);
    final shades = [
      context.colors.primary,
      Color.lerp(context.colors.primary, context.colors.surface, 0.45)!,
      Color.lerp(context.colors.primary, context.colors.onSurface, 0.65)!,
      context.colors.outline,
    ];
    Color shade(int i) => shades[i < shades.length ? i : shades.length - 1];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dinero total',
            style: TextStyle(color: context.muted, fontSize: 13),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: DoubleRule(
              child: Amount(
                total,
                currency: currency,
                style: const TextStyle(
                  fontSize: 38,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (currencies.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 6,
                children: [
                  for (final c in currencies)
                    ChoiceChip(
                      label: Text(c),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      selected: c == currency,
                      onSelected: (_) =>
                          store.updateSettings((s) => s.displayCurrency = c),
                    ),
                ],
              ),
            ),
          Reveal(
            visible: parts.length > 1 && !store.settings.hideBalances,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                SizedBox(
                  height: 4,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 2,
                    children: [
                      for (final (i, e) in parts.indexed)
                        Expanded(
                          flex: (e.value * 1000 / sum).round().clamp(1, 1000),
                          child: ColoredBox(color: shade(i)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    for (final (i, e) in parts.indexed)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(width: 10, height: 10, color: shade(i)),
                          const SizedBox(width: 6),
                          Text(
                            '${e.key} ${(e.value * 100 / sum).round()} %',
                            style: TextStyle(
                              color: context.muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (missing.isNotEmpty)
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: context.warningColor,
                padding: EdgeInsets.zero,
              ),
              onPressed: () => push(context, const RatesScreen()),
              icon: const Icon(AppIcons.triangleAlert, size: 18),
              label: Text('Falta la tasa de ${missing.join(', ')}'),
            ),
        ],
      ),
    );
  }
}

/// Ingresos y gastos del mes y lo que se puede gastar por día.
/// Las cifras del mes. Cada una se explica al dejar el dedo encima.
class _MonthFlow extends StatelessWidget {
  const _MonthFlow();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final settings = store.settings;
    final month = store.monthStats(store.now());
    final daily = store.dailyAllowance;
    final left = daily.days == 1
        ? 'el día que falta'
        : 'los ${daily.days} días que faltan';

    Widget cell(
      String label,
      int value,
      String sign,
      Color color,
      String help,
    ) => Tooltip(
      message: help,
      triggerMode: TooltipTriggerMode.longPress,
      showDuration: const Duration(seconds: 4),
      enableFeedback: settings.vibration,
      preferBelow: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        child: Column(
          children: [
            Text(label, style: TextStyle(color: context.muted, fontSize: 12)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Amount(
                value,
                sign: sign,
                style: TextStyle(
                  color: color,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final cells = [
      if (settings.showIncome)
        cell(
          'Ingresos',
          month.income,
          '+',
          context.incomeColor,
          'Lo que te ha entrado este mes, en CUP.',
        ),
      if (settings.showExpense)
        cell(
          'Gastos',
          month.expense,
          '−',
          context.expenseColor,
          'Lo que has gastado este mes, en CUP.',
        ),
      if (settings.showDaily)
        cell(
          'Por día',
          // Sin céntimos: es una orientación, no dinero exacto.
          daily.perDay ~/ 100 * 100,
          '',
          context.colors.primary,
          'Lo que puedes gastar cada día: tus pesos entre $left '
              '${daily.payday ? 'para el cobro' : 'del mes'}.',
        ),
    ];

    return Reveal(
      visible: cells.isNotEmpty,
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: AppCard(
          padding: EdgeInsets.zero,
          // Cada cifra mide lo mismo que un botón de abajo, así que las tres
          // quedan en columna con ellos y, si falta alguna, se centran.
          child: LayoutBuilder(
            builder: (context, box) => Row(
              mainAxisAlignment: MainAxisAlignment.center,
              // Dos solas se separan un poco más.
              spacing: cells.length == 2 ? 48 : _gap,
              children: [
                for (final (i, cell) in cells.indexed)
                  SizedBox(
                    width: (box.maxWidth - 2 * _gap) / 3,
                    child: DecoratedBox(
                      // Una raya entre cifra y cifra.
                      decoration: BoxDecoration(
                        border: Border(
                          left: i == 0
                              ? BorderSide.none
                              : BorderSide(color: context.line),
                        ),
                      ),
                      child: cell,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta con título, enlaces y filas separadas.
class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.actions,
    required this.children,
  });

  final String title;
  final List<(String, VoidCallback)> actions;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          padding: const EdgeInsets.only(left: 4),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: context.line)),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Align(
                  widthFactor: 1,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    title,
                    style: context.text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (label, onTap) in actions)
                    TextButton(onPressed: onTap, child: Text(label)),
                ],
              ),
            ],
          ),
        ),
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const Divider(indent: 16, endIndent: 16),
          child,
        ],
        const SizedBox(height: 4),
      ],
    ),
  );
}

class _AccountRow extends StatelessWidget {
  const _AccountRow(this.account, {this.nested = false});
  final Account account;

  /// Dentro de un grupo de transferencia.
  final bool nested;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final balance = store.balanceOf(account.id);
    final foreign = account.currency != 'CUP';
    final cup = store.convert(balance, account.currency, 'CUP');
    final rate = store.rateOf(account.currency);
    return InkWell(
      onTap: () => push(context, AccountScreen(account.id)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(nested ? 30 : 14, 10, 14, 10),
        child: Row(
          children: [
            IconBubble(
              accountIcon(account.kind),
              Color(account.color),
              size: nested ? 32 : 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    account.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    !foreign
                        ? account.kind.label
                        : rate == null
                        ? 'Sin tasa'
                        : shown(
                            context,
                            '${money(balance, account.currency)} · '
                            'a ${rateText(rate)}',
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.muted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Amount(
              cup ?? balance,
              currency: cup == null ? account.currency : 'CUP',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: balance < 0 ? context.expenseColor : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Opacity(
      opacity: onTap == null ? 0.45 : 1,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: context.colors.outline, width: 2),
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 20, color: context.colors.primary),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
