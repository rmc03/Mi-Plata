import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../widgets/common.dart';
import 'accounts.dart';
import 'backup.dart';
import 'budgets.dart';
import 'rates.dart';
import 'recurring.dart';
import 'tools.dart';
import 'tx_form.dart';

void push(BuildContext context, Widget screen) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onSeeAll});

  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final settings = store.settings;
    final accounts = store.accounts;
    final recent = store.data.txs.take(6).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    settings.name.isEmpty ? 'Hola' : 'Hola, ${settings.name}',
                    style: context.text.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    monthName(store.now()),
                    style: TextStyle(color: context.muted),
                  ),
                ],
              ),
            ),
            IconButton.filledTonal(
              tooltip: settings.hideBalances
                  ? 'Mostrar saldos'
                  : 'Ocultar saldos',
              onPressed: () =>
                  store.updateSettings((s) => s.hideBalances = !s.hideBalances),
              icon: Icon(
                settings.hideBalances
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const _BalanceCard(),
        ..._alerts(context, store),
        SectionTitle(
          'Mis billeteras',
          action: 'Administrar',
          onAction: () => push(context, const AccountsScreen()),
        ),
        SizedBox(
          // Crece con el tamaño de letra del teléfono.
          height: 56 + MediaQuery.textScalerOf(context).scale(56),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: accounts.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) => i == accounts.length
                ? SizedBox(
                    width: 112,
                    child: AppCard(
                      onTap: () => editAccount(context),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [Icon(Icons.add_rounded), Text('Nueva')],
                      ),
                    ),
                  )
                : _WalletCard(accounts[i]),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          spacing: 10,
          children: [
            _Action(
              Icons.currency_exchange_rounded,
              'Cambiar',
              accounts.length < 2
                  ? null
                  : () => openTxForm(context, type: TxType.transfer),
            ),
            _Action(
              Icons.calculate_rounded,
              'Convertir',
              () => push(context, const ConverterScreen()),
            ),
            _Action(
              Icons.payments_rounded,
              'Contar',
              () => push(context, const CashCounterScreen()),
            ),
            _Action(
              Icons.trending_up_rounded,
              'Tasas',
              () => push(context, const RatesScreen()),
            ),
          ],
        ),
        SectionTitle(
          'Últimos movimientos',
          action: recent.isEmpty ? null : 'Ver todos',
          onAction: onSeeAll,
        ),
        if (recent.isEmpty)
          const AppCard(
            child: EmptyState(
              icon: Icons.receipt_long_rounded,
              title: 'Aún no hay movimientos',
              message:
                  'Toca "Anotar" para registrar tu primer gasto o ingreso.',
            ),
          )
        else
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                for (final t in recent)
                  TxTile(
                    t,
                    showDate: true,
                    onTap: () => openTxForm(context, tx: t),
                  ),
              ],
            ),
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
            IconBubble(icon, color, size: 38),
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
            if (onTap != null) const Icon(Icons.chevron_right_rounded),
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
    final last = store.settings.lastBackup;
    final needsBackup =
        store.data.txs.length >= 10 &&
        (last == null || store.now().difference(last).inDays >= 30);

    return [
      if (store.saveError != null)
        alert(
          Icons.error_rounded,
          'No se pudo guardar',
          'Revisa el espacio del teléfono y exporta un respaldo.',
          context.expenseColor,
          () => push(context, const BackupScreen()),
        ),
      if (due.isNotEmpty)
        alert(
          Icons.event_repeat_rounded,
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
          Icons.warning_rounded,
          'Presupuesto superado',
          over.join(', '),
          context.expenseColor,
          () => push(context, const BudgetsScreen()),
        ),
      if (needsBackup)
        alert(
          Icons.backup_rounded,
          'Haz un respaldo',
          last == null
              ? 'Si se rompe el teléfono perderás tus datos.'
              : 'El último fue el ${fullDate(last)}.',
          const Color(0xFF2E7DD1),
          () => push(context, const BackupScreen()),
        ),
    ];
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final missing = store.missingRates;
    final currencies = <String>{
      'CUP',
      for (final c in ['USD', 'EUR', 'MLC'])
        if (store.rateOf(c) != null) c,
    }.toList();
    final currency = currencies.contains(store.settings.displayCurrency)
        ? store.settings.displayCurrency
        : 'CUP';
    final total = store.netWorth(currency) ?? 0;
    final month = store.monthStats(store.now());

    Widget flow(IconData icon, String label, int value) => Expanded(
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: Colors.white.withValues(alpha: 0.18),
            child: Icon(icon, size: 18, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    shown(context, money(value, 'CUP')),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF12A37D), Color(0xFF0A5F63), Color(0xFF12365A)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Tengo en total', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              shown(context, money(total, currency)),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (currencies.length > 1) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final c in currencies)
                  Semantics(
                    button: true,
                    selected: c == currency,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () =>
                          store.updateSettings((s) => s.displayCurrency = c),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          color: c == currency
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.16),
                        ),
                        child: Text(
                          c,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c == currency
                                ? const Color(0xFF0A5F63)
                                : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (missing.isNotEmpty)
            InkWell(
              onTap: () => push(context, const RatesScreen()),
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '⚠ Falta la tasa de ${missing.join(', ')}. Tócame.',
                  style: const TextStyle(
                    color: Color(0xFFFFE0A3),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 18),
          Row(
            spacing: 12,
            children: [
              flow(Icons.south_west_rounded, 'Ingresos del mes', month.income),
              flow(Icons.north_east_rounded, 'Gastos del mes', month.expense),
            ],
          ),
        ],
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard(this.account);
  final Account account;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final color = Color(account.color);
    return SizedBox(
      width: 160,
      child: AppCard(
        padding: const EdgeInsets.all(12),
        onTap: () => push(context, AccountScreen(account.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBubble(accountIcon(account.kind), color, size: 34),
            const Spacer(),
            Text(
              account.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: context.muted, fontSize: 12.5),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                shown(
                  context,
                  money(store.balanceOf(account.id), account.currency),
                ),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: store.balanceOf(account.id) < 0
                      ? context.expenseColor
                      : null,
                ),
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
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Column(
          children: [
            Icon(icon, color: context.colors.primary),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    ),
  );
}
