import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/money_filter.dart';
import '../data/mood.dart';
import '../data/planning.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/format.dart';
import '../util/haptics.dart';
import '../util/icons.dart';
import '../widgets/actions_menu.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';
import '../widgets/selection.dart';
import '../widgets/money_selector.dart';
import '../widgets/motion.dart';
import '../widgets/rate_strip.dart';
import '../widgets/update_notice.dart';
import 'accounts.dart';
import 'afford.dart';
import 'backup.dart';
import 'budgets.dart';
import 'outlook.dart';
import 'plan.dart';
import 'rates.dart';
import 'recurring.dart';
import 'shared.dart';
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
    // Qué dinero se está mirando: se queda como se dejó.
    void pick(MoneyFilter filter) => store.updateSettings((s) {
      s.filterCurrency = filter.currency;
      s.filterKind = filter.kind?.name;
      s.filterAccount = filter.accountId;
    });
    // En el orden de las monedas; dentro de cada una, el de siempre.
    final accounts = [
      for (final c in Currency.all)
        ...store.accounts.where((a) => a.currency == c.code),
    ];
    final filter = MoneyFilter(
      currency: settings.filterCurrency,
      kind: MoneyKind.values.asNameMap()[settings.filterKind],
      accountId: settings.filterAccount,
    ).within(accounts);
    final picked = accounts.where(filter.matches).toList();
    final ids = {for (final a in picked) a.id};
    // La moneda en que se suma lo que se ve.
    final currencies = {for (final a in picked) a.currency};
    final currency = !filter.isAll && currencies.length == 1
        ? currencies.single
        : 'CUP';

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
            // Con los márgenes de cada botón, el mismo hueco que entre ellos.
            const SizedBox(width: 16),
            IconButton(
              style: headerButton,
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
            ActionsMenuButton(actions: _actions(context, store, picked)),
          ],
        ),
        const SizedBox(height: 8),
        const UpdateNotice(),
        _Balance(filter: filter, accounts: picked, currency: currency),
        MoneySelector(accounts: accounts, filter: filter, onChanged: pick),
        const SizedBox(height: 12),
        _Where(accounts: accounts, filter: filter, onPick: pick),
        _MonthFlow(
          ids: filter.isAll ? null : ids,
          unit: currency == 'CUP' ? null : currency,
        ),
        Resize(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _alerts(context, store),
          ),
        ),
        const Resize(child: PlanBlock()),
        const OutlookCard(),
        const SizedBox(height: 10),
        _Recent(filter: filter, ids: ids, onSeeAll: onSeeAll),
      ],
    );
  }

  List<MenuAction> _actions(
    BuildContext context,
    Store store,
    List<Account> picked,
  ) => [
    MenuAction(
      icon: AppIcons.arrowLeftRight,
      label: 'Cambiar',
      detail: 'Transferir o cambiar moneda',
      color: context.colors.primary,
      onTap: store.accounts.length < 2
          ? null
          : () => openTxForm(
              context,
              type: TxType.transfer,
              // Mirando una sola, sale de ella.
              accountId: picked.length == 1 ? picked.single.id : null,
            ),
    ),
    MenuAction(
      icon: AppIcons.calculator,
      label: 'Convertir',
      detail: 'Calcular entre monedas',
      color: context.wireColor,
      onTap: () => push(context, const ConverterScreen()),
    ),
    MenuAction(
      icon: AppIcons.banknote,
      label: 'Contar',
      detail: 'Contar tus billetes',
      color: context.cashColor,
      onTap: () => push(context, const CashCounterScreen()),
    ),
    MenuAction(
      icon: AppIcons.help,
      label: '¿Me da?',
      detail: 'Ver si te alcanza',
      color: context.warningColor,
      onTap: () => push(context, const AffordScreen()),
    ),
  ];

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
          '${shown(context, money(due.first.expected, store.account(due.first.accountId)?.currency ?? ''))}',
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

/// La cara que pone tu dinero.
class _Face extends StatelessWidget {
  const _Face(this.mood);

  final Mood mood;

  @override
  Widget build(BuildContext context) {
    // El verde se hace más vivo según sube el dinero.
    final dark = Theme.of(context).brightness == Brightness.dark;
    Color green(int onDark, int onLight) => Color(dark ? onDark : onLight);
    final (icon, color, label) = switch (mood) {
      Mood.bad => (AppIcons.faceCry, context.expenseColor, 'Muy mal'),
      Mood.low => (AppIcons.faceSad, context.expenseColor, 'Mal'),
      Mood.neutral => (AppIcons.faceNeutral, context.muted, 'Regular'),
      Mood.happy => (AppIcons.faceSmile, green(0xFF9DB8A6, 0xFF648571), 'Bien'),
      Mood.great => (
        AppIcons.faceMoney,
        green(0xFF79C794, 0xFF2F7D50),
        'Muy bien',
      ),
      Mood.top => (
        AppIcons.faceRich,
        green(0xFF45DB80, 0xFF007A30),
        'Excelente',
      ),
    };
    return SizedBox(
      height: 32,
      child: AnimatedSwitcher(
        duration: motionOf(context, const Duration(milliseconds: 300)),
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: Icon(
          icon,
          key: ValueKey(mood),
          // Todas igual de grandes, también las que llevan dibujos.
          size: 24,
          color: color,
          semanticLabel: label,
        ),
      ),
    );
  }
}

/// Cuánto hay de lo que se está mirando, y a cómo está en otra moneda.
class _Balance extends StatelessWidget {
  const _Balance({
    required this.filter,
    required this.accounts,
    required this.currency,
  });

  final MoneyFilter filter;

  /// Las que entran en el filtro.
  final List<Account> accounts;
  final String currency;

  String get _label {
    if (filter.accountId != null) return accounts.first.name;
    if (filter.isAll) return 'Dinero total';
    return switch (filter.kind) {
      MoneyKind.cash => 'En efectivo $currency',
      MoneyKind.transfer => 'Por transferencia ($currency)',
      MoneyKind.wallet => 'En billeteras ($currency)',
      MoneyKind.mobile => 'En saldo móvil',
      null => switch (currency) {
        'Clásica' => 'En la Clásica',
        'Saldo' => 'En saldo móvil',
        _ => 'En $currency',
      },
    };
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final missing = filter.isAll ? store.missingRates : const <String>[];
    // Sumado por monedas y convertido una vez, para no acumular redondeos.
    final byCurrency = <String, int>{};
    for (final a in accounts) {
      byCurrency[a.currency] =
          (byCurrency[a.currency] ?? 0) + store.balanceOf(a.id);
    }
    var total = 0;
    for (final e in byCurrency.entries) {
      total += store.convert(e.value, e.key, currency) ?? 0;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: max(32, MediaQuery.textScalerOf(context).scale(20)),
            child: Row(
              spacing: 8,
              children: [
                Flexible(
                  child: FadeThrough(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _label,
                      key: ValueKey(_label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: context.muted, fontSize: 13),
                    ),
                  ),
                ),
                // Con las cifras ocultas, la carita también las delataría.
                if (filter.isAll && !store.settings.hideBalances)
                  _Face(Mood.of(store.netWorth('CUP') ?? 0)),
              ],
            ),
          ),
          // Al cambiar de moneda entra un total nuevo: contar del uno al otro
          // enseñaría cantidades que no son.
          FadeThrough(
            alignment: Alignment.centerLeft,
            from: const Offset(0, 0.25),
            child: FittedBox(
              key: ValueKey(currency),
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
          ),
          const SizedBox(height: 4),
          RateLine(
            total: total,
            currency: currency,
            onSeeAll: () => push(context, const RatesScreen()),
          ),
          Reveal(
            visible: missing.isNotEmpty,
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: context.warningColor,
                  padding: EdgeInsets.zero,
                ),
                onPressed: () => push(context, const RatesScreen()),
                icon: const Icon(AppIcons.triangleAlert, size: 18),
                label: Text('Falta la tasa de ${missing.join(', ')}'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dónde está el dinero que se ve: una fila por billetera, con su parte.
class _Where extends StatelessWidget {
  const _Where({
    required this.accounts,
    required this.filter,
    required this.onPick,
  });

  /// Todas; las que no entran en el filtro se recogen.
  final List<Account> accounts;
  final MoneyFilter filter;
  final ValueChanged<MoneyFilter> onPick;

  static const _time = Duration(milliseconds: 340);

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final picked = accounts.where(filter.matches).toList();
    int worth(Account a) =>
        max(0, store.convert(store.balanceOf(a.id), a.currency, 'CUP') ?? 0);
    final sum = picked.fold<int>(0, (s, a) => s + worth(a));
    final one = picked.length == 1 ? picked.single : null;

    final open = store.settings.whereOpen;

    void toggle() {
      Haptics.play(Haptic.select);
      store.updateSettings((s) => s.whereOpen = !s.whereOpen);
    }

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _WhereHeader(open: open, count: picked.length, onToggle: toggle),
          Fold(
            open: open,
            children: [
              for (final a in accounts)
                Reveal(
                  key: ValueKey(a.id),
                  duration: _time,
                  visible: filter.matches(a),
                  child: _AccountRow(
                    a,
                    share: sum == 0 ? 0 : worth(a) / sum,
                    percent: picked.length > 1,
                    // Con varias, un toque se queda con esa; con una sola, la
                    // abre.
                    onTap: () => one != null
                        ? push(context, AccountScreen(a.id))
                        : onPick(
                            MoneyFilter(
                              currency: a.currency,
                              kind: MoneyKind.of(a.kind),
                              accountId: a.id,
                            ),
                          ),
                  ),
                ),
              if (accounts.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Aún no tienes billeteras.',
                    style: TextStyle(color: context.muted),
                  ),
                ),
              Reveal(
                duration: _time,
                visible: one != null,
                child: one == null
                    ? const SizedBox.shrink()
                    : _AccountActions(one),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ],
      ),
    );
  }
}

/// El título de «Dónde está», con la flecha que pliega la tarjeta. Plegada dice
/// cuántas billeteras guarda.
class _WhereHeader extends StatelessWidget {
  const _WhereHeader({
    required this.open,
    required this.count,
    required this.onToggle,
  });

  final bool open;
  final int count;
  final VoidCallback onToggle;

  Widget _title(BuildContext context, Duration time) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Dónde está',
        style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      AnimatedSize(
        duration: time,
        curve: Curves.easeOutCubic,
        alignment: Alignment.topLeft,
        child: FadeThrough(
          alignment: Alignment.centerLeft,
          child: open
              ? const SizedBox.shrink(key: ValueKey(0))
              : Text(
                  count == 1 ? '1 billetera' : '$count billeteras',
                  key: ValueKey(count),
                  style: TextStyle(color: context.muted, fontSize: 12),
                ),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final time = motionOf(context, const Duration(milliseconds: 360));
    return AnimatedContainer(
      duration: time,
      margin: const EdgeInsets.only(left: 12, right: 2),
      padding: const EdgeInsets.only(left: 4),
      decoration: BoxDecoration(
        // Plegada no hay nada que separar.
        border: Border(
          bottom: BorderSide(
            color: context.line.withValues(alpha: open ? 1 : 0),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            // Si no caben juntos, «Administrar» baja de línea.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                InkWell(
                  onTap: onToggle,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Align(
                      widthFactor: 1,
                      heightFactor: 1,
                      alignment: Alignment.centerLeft,
                      child: _title(context, time),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => push(context, const AccountsScreen()),
                  child: const Text('Administrar'),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: open ? 'Contraer' : 'Ampliar',
            onPressed: onToggle,
            // «>» plegada, hacia abajo desplegada.
            icon: AnimatedRotation(
              turns: open ? 0.25 : 0,
              duration: time,
              curve: Curves.easeOutBack,
              child: Icon(
                AppIcons.chevronRight,
                size: 20,
                color: context.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow(
    this.account, {
    required this.share,
    required this.percent,
    required this.onTap,
  });

  final Account account;

  /// De 0 a 1: cuánto es de lo que se está viendo.
  final double share;

  /// Con una sola no hay nada que repartir.
  final bool percent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final balance = store.balanceOf(account.id);
    final cup = store.convert(balance, account.currency, 'CUP');
    final hidden = store.settings.hideBalances;
    final clasica = account.currency == 'Clásica';
    final color = clasica
        ? context.warningColor
        : kindColor(context, MoneyKind.of(account.kind));
    final small = TextStyle(color: context.muted, fontSize: 12.5);

    return InkWell(
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: context.colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: SizedBox.square(
                  dimension: 36,
                  child: Icon(
                    accountIcon(account.kind, account.currency),
                    size: 21,
                    color: clasica ? context.warningColor : context.muted,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Row(
                            spacing: 6,
                            children: [
                              Flexible(
                                child: Text(
                                  account.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (account.shareId != null) const SharedMark(),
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
                    ),
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Text(
                            clasica
                                ? 'Tarjeta Clásica'
                                : account.kind.isTransfer
                                ? 'Transferencia'
                                : account.kind.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: small,
                          ),
                        ),
                        Text(
                          account.currency != 'CUP'
                              ? cup == null
                                    ? 'Sin tasa'
                                    : shown(context, '≈ ${money(cup, 'CUP')}')
                              : percent && !hidden
                              ? share > 0 && share < 0.005
                                    ? '<1 %'
                                    : '${(share * 100).round()} %'
                              : '',
                          style: small,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ProgressBar(hidden ? 0 : share, color),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lo que se hace con una billetera cuando se está mirando solo esa.
class _AccountActions extends StatelessWidget {
  const _AccountActions(this.account);
  final Account account;

  @override
  Widget build(BuildContext context) {
    final several = context.read<Store>().accounts.length > 1;
    Widget action(String label, VoidCallback? onTap) => Expanded(
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
        onPressed: onTap,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, style: const TextStyle(fontSize: 13)),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Row(
        spacing: 8,
        children: [
          action('Movimientos', () => push(context, AccountScreen(account.id))),
          action('Ajustar saldo', () => adjustMoney(context, account)),
          action(
            'Transferir',
            several
                ? () => openTxForm(
                    context,
                    type: TxType.transfer,
                    accountId: account.id,
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// Ingresos y gastos del mes y lo que se puede gastar por día.
/// Las cifras del mes. Cada una se explica al dejar el dedo encima.
class _MonthFlow extends StatelessWidget {
  const _MonthFlow({required this.ids, required this.unit});

  /// Las billeteras que se están mirando; null, todas.
  final Set<String>? ids;

  /// Su moneda, si no es CUP.
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final settings = store.settings;
    final month = store.monthStats(store.now(), currency: unit, accounts: ids);
    final coin = unit ?? 'CUP';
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
                currency: unit,
                // Un cero no lleva signo.
                sign: value == 0 ? '' : sign,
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
          'Lo que te ha entrado este mes, en $coin.',
        ),
      if (settings.showExpense)
        cell(
          'Gastos',
          month.expense,
          '−',
          context.expenseColor,
          'Lo que has gastado este mes, en $coin.',
        ),
      // Lo de cada día sale de todo el dinero junto.
      if (settings.showDaily && ids == null)
        cell(
          'Por día',
          // Sin céntimos: es una orientación, no dinero exacto.
          daily.perDay ~/ 100 * 100,
          '',
          context.colors.onSurface,
          'Lo que puedes gastar cada día entre $left '
              '${daily.payday ? 'para el cobro' : 'del mes'}, sin tocar los '
              'pagos fijos ni lo ahorrado.',
        ),
    ];

    return Reveal(
      visible: cells.isNotEmpty,
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: AppCard(
          padding: EdgeInsets.zero,
          // Cada cifra ocupa un tercio; si falta alguna, las otras se
          // centran.
          child: FadeThrough(
            child: LayoutBuilder(
              // Otra moneda u otras casillas: se funden, sin contar entre sí.
              key: ValueKey((unit, cells.length)),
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
      ),
    );
  }
}

/// Lo último que pasó en lo que se está mirando.
class _Recent extends StatelessWidget {
  const _Recent({
    required this.filter,
    required this.ids,
    required this.onSeeAll,
  });

  final MoneyFilter filter;
  final Set<String> ids;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final recent =
        (filter.isAll
                ? store.data.txs
                : store.data.txs.where(
                    (t) =>
                        ids.contains(t.accountId) ||
                        ids.contains(t.toAccountId),
                  ))
            .take(5)
            .toList();
    final listed = [for (final t in recent) t.id];

    return _Panel(
      title: filter.isAll ? 'Últimos movimientos' : 'Movimientos aquí',
      actions: [if (store.data.txs.isNotEmpty) ('Ver todos', onSeeAll)],
      children: [
        Resize(
          child: FadeThrough(
            // La que se va no cuenta para el alto: así crece de una vez.
            layoutBuilder: (current, previous) => Stack(
              children: [
                for (final old in previous)
                  Positioned(top: 0, left: 0, right: 0, child: old),
                ?current,
              ],
            ),
            child: Column(
              key: ValueKey(filter),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, t) in recent.indexed) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  SelectableTx(t, showDate: true, scope: () => listed),
                ],
                if (recent.isEmpty && filter.isAll)
                  const EmptyState(
                    icon: AppIcons.receiptText,
                    title: 'Aún no hay movimientos',
                    message: 'Toca + para registrar tu primer gasto o ingreso.',
                  ),
                if (recent.isEmpty && !filter.isAll)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Sin movimientos aquí.',
                      style: TextStyle(color: context.muted),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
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
        SectionHeader(
          title,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (label, onTap) in actions)
                TextButton(onPressed: onTap, child: Text(label)),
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
