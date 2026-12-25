import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/planning.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../util/haptics.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';
import '../widgets/ticket_menu.dart';

/// Al anotar un cobro en pesos, ofrece repartirlo. No insiste mientras haya un
/// reparto en curso.
Future<void> offerPlan(
  BuildContext context, {
  required TxType type,
  required int amount,
  required String accountId,
}) async {
  final store = context.read<Store>();
  if (type != TxType.income ||
      !store.settings.offerPlan ||
      store.activePlan != null ||
      !store.isCash(accountId)) {
    return;
  }
  final navigator = Navigator.of(context);
  final yes = await showSheet<bool>(context, _Offer(amount));
  if (yes != true) return;
  await navigator.push(
    MaterialPageRoute<void>(builder: (_) => PlanScreen(total: amount)),
  );
}

class _Offer extends StatelessWidget {
  const _Offer(this.amount);
  final int amount;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Cobro anotado',
        textAlign: TextAlign.center,
        style: TextStyle(color: context.muted, fontSize: 13),
      ),
      Center(
        child: DoubleRule(
          child: Text(
            shown(context, '+${money(amount, 'CUP')}'),
            style: TextStyle(
              color: context.incomeColor,
              fontSize: 30,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
      const SizedBox(height: 18),
      const Text(
        '¿Repartirlo ahora?',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 4),
      Text(
        'Primero lo que no puede faltar; el resto queda libre.',
        textAlign: TextAlign.center,
        style: TextStyle(color: context.muted, fontSize: 13),
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: () => Navigator.pop(context, true),
        icon: const Icon(AppIcons.split),
        label: const Text('Repartir'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Ahora no'),
      ),
    ],
  );
}

/// Los tonos de las partes, de los pagos fijos a lo libre.
Color _shade(BuildContext context, int i) {
  final base = context.colors.primary;
  final surface = context.colors.surfaceContainerLow;
  return Color.lerp(base, surface, (i * 0.22).clamp(0, 0.66))!;
}

/// Dar destino a un cobro.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key, this.total});

  /// Lo que se reparte si no se está cambiando el reparto en curso.
  final int? total;

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  late final Store _store = context.read<Store>();
  late final Plan? _editing = _store.activePlan;
  late final int _total = _editing?.total ?? widget.total ?? _store.cash;
  late final DateTime _until = _editing?.until ?? _defaultUntil();
  late final List<PlanPart> _parts = _initialParts();
  var _remember = true;

  DateTime _defaultUntil() {
    final today = dayOf(_store.now());
    return _store.nextPayday ??
        DateTime(today.year, today.month + 1, today.day);
  }

  List<Goal> get _goals => [
    for (final g in _store.data.goals)
      if (g.currency == 'CUP') g,
  ];

  /// Las de la última vez; sin ellas, comida y ahorro.
  List<PlanPart> _initialParts() {
    PlanPart copy(PlanPart p) => PlanPart.fromJson(p.toJson());
    if (_editing != null) return _editing.parts.map(copy).toList();
    bool usable(PlanPart p) {
      final category = p.categoryId;
      if (category != null) return _store.category(category) != null;
      return p.goalId == null || _goals.any((g) => g.id == p.goalId);
    }

    final saved = _store.data.planParts.where(usable).map(copy).toList();
    if (saved.isNotEmpty) return saved;
    return [
      if (_store.category('food') != null)
        PlanPart(categoryId: 'food', amount: _store.data.budgets['food'] ?? 0),
      PlanPart(
        goalId: _goals.where((g) => g.saved < g.target).firstOrNull?.id,
        amount: 0,
      ),
    ];
  }

  Future<void> _edit(int i) async {
    final part = _parts[i];
    final value = await askAmount(
      context,
      title: _nameOf(part),
      currency: 'CUP',
      initial: part.amount == 0 ? null : part.amount,
      allowZero: true,
    );
    if (value != null) setState(() => part.amount = value);
  }

  String _nameOf(PlanPart p) =>
      p.isSavings ? 'Ahorro' : _store.category(p.categoryId)?.name ?? 'Otra';

  Future<void> _add() async {
    final taken = {for (final p in _parts) p.categoryId};
    final id = await showSheet<String>(
      context,
      Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetTitle('Separar para'),
            for (final c in _store.visibleCategories(income: false))
              if (!taken.contains(c.id))
                ListTile(
                  leading: Icon(iconFor(c.icon), color: context.muted),
                  title: Text(c.name),
                  onTap: () => Navigator.pop(context, c.id),
                ),
          ],
        ),
      ),
    );
    if (id == null || !mounted) return;
    final value = await askAmount(
      context,
      title: _store.category(id)!.name,
      currency: 'CUP',
    );
    if (value == null) return;
    setState(() {
      // Las categorías van antes del ahorro.
      final at = _parts.indexWhere((p) => p.isSavings);
      _parts.insert(
        at < 0 ? _parts.length : at,
        PlanPart(categoryId: id, amount: value),
      );
    });
  }

  Widget _row(
    BuildContext context, {
    required Color color,
    required String name,
    required String detail,
    required int amount,
    VoidCallback? onTap,
    VoidCallback? onRemove,
  }) => InkWell(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 58),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.line)),
      ),
      child: Row(
        children: [
          Container(width: 8, height: 36, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: context.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            shown(context, number(amount)),
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: amount < 0 ? context.expenseColor : null,
            ),
          ),
          SizedBox(
            width: 40,
            child: onRemove != null
                ? IconButton(
                    tooltip: 'Quitar $name',
                    onPressed: onRemove,
                    icon: Icon(AppIcons.x, size: 18, color: context.muted),
                  )
                : onTap != null
                ? Icon(AppIcons.pencil, size: 16, color: context.colors.primary)
                : null,
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    context.watch<Store>();
    final payments = _store.pendingPayments(_until);
    final fixed =
        _editing?.fixed ?? payments.fold<int>(0, (s, p) => s + p.item.expected);
    final names = {for (final p in payments) p.item.name}.join(', ');
    final draft = Plan(
      date: _editing?.date ?? _store.now(),
      until: _until,
      total: _total,
      fixed: fixed,
      parts: _parts,
    );
    final free = draft.free;
    final slices = [
      fixed,
      for (final p in _parts) p.amount,
      if (free > 0) free,
    ];
    final savings = _parts.where((p) => p.isSavings).firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(shown(context, 'Repartir ${money(_total, 'CUP')}')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SizedBox(
            height: 12,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 2,
              children: [
                for (final (i, v) in slices.indexed)
                  if (v > 0)
                    Expanded(
                      flex: (v * 1000 / (_total < 1 ? 1 : _total))
                          .round()
                          .clamp(1, 1000),
                      child: ColoredBox(
                        color: i == slices.length - 1 && free > 0
                            ? context.colors.outline
                            : _shade(context, i),
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _row(
            context,
            color: _shade(context, 0),
            name: 'Pagos fijos',
            detail: names.isEmpty
                ? 'Nada antes del ${shortDate(_until)}'
                : names,
            amount: fixed,
          ),
          for (final (i, p) in _parts.indexed)
            _row(
              context,
              color: _shade(context, i + 1),
              name: _nameOf(p),
              detail: p.isSavings
                  ? _goals.where((g) => g.id == p.goalId).firstOrNull?.name ??
                        'Sin meta'
                  : p.categoryId == 'food'
                  ? 'Para comer hasta el ${shortDate(_until)}'
                  : 'Hasta el ${shortDate(_until)}',
              amount: p.amount,
              onTap: () => _edit(i),
              onRemove: p.isSavings || p.categoryId == 'food'
                  ? null
                  : () => setState(() => _parts.removeAt(i)),
            ),
          _row(
            context,
            color: context.colors.outline,
            name: free < 0 ? 'Se pasa' : 'Libre',
            detail: free < 0 ? 'Baja alguna parte' : 'Lo que sobra',
            amount: free,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _add,
              icon: const Icon(AppIcons.plus, size: 18),
              label: const Text('Añadir otra parte'),
            ),
          ),
          if (savings != null && _goals.isNotEmpty) ...[
            MenuButton<String>(
              caption: 'El ahorro va a',
              label:
                  _goals
                      .where((g) => g.id == savings.goalId)
                      .firstOrNull
                      ?.name ??
                  'Sin meta',
              selected: savings.goalId ?? '',
              options: [
                const MenuOption('', 'Sin meta'),
                for (final g in _goals) MenuOption(g.id, g.name),
              ],
              onSelected: (id) => setState(() {
                _parts[_parts.indexOf(savings)] = PlanPart(
                  goalId: id.isEmpty ? null : id,
                  amount: savings.amount,
                );
              }),
            ),
            const SizedBox(height: 4),
          ],
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('Proponer lo mismo la próxima vez'),
            value: _remember,
            onChanged: (v) => setState(() => _remember = v!),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: free < 0
                ? null
                : () async {
                    final navigator = Navigator.of(context);
                    Haptics.play(Haptic.success);
                    navigator.pop();
                    draft.parts.removeWhere((p) => p.amount <= 0);
                    await _store.savePlan(draft, remember: _remember);
                  },
            icon: const Icon(AppIcons.check),
            label: const Text('Confirmar reparto'),
          ),
          if (_editing != null)
            TextButton(
              onPressed: () async {
                final navigator = Navigator.of(context);
                final ok = await confirm(
                  context,
                  'Quitar el reparto',
                  'Lo que fue a una meta se queda en ella.',
                  action: 'Quitar',
                );
                if (!ok) return;
                navigator.pop();
                await _store.removePlan();
              },
              child: const Text('Quitar el reparto'),
            ),
        ],
      ),
    );
  }
}

/// Cómo va el reparto, en el Resumen.
class PlanBlock extends StatelessWidget {
  const PlanBlock({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final plan = store.activePlan;
    if (plan == null) return const SizedBox.shrink();

    Widget row(String name, String detail, double value, {bool over = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    shown(context, detail),
                    style: TextStyle(
                      color: over ? context.expenseColor : context.muted,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ProgressBar(
                value,
                over ? context.expenseColor : context.colors.primary,
                height: 6,
              ),
            ],
          ),
        );

    double ratio(int part, int whole) =>
        whole <= 0 ? 0 : (part / whole).clamp(0, 1).toDouble();

    Widget left(String name, int amount, int spent) {
      final rest = amount - spent;
      return row(
        name,
        rest < 0
            ? 'pasado por ${number(-rest)}'
            : 'quedan ${number(rest)} de ${number(amount)}',
        rest < 0 ? 1 : ratio(rest, amount),
        over: rest < 0,
      );
    }

    final paid = store.fixedPaid(plan);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              'Reparto',
              trailing: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const PlanScreen()),
                ),
                child: const Text('Cambiar'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Column(
                children: [
                  if (plan.fixed > 0)
                    row(
                      'Pagos fijos',
                      '${number(paid)} de ${number(plan.fixed)} pagados',
                      ratio(paid, plan.fixed),
                    ),
                  for (final p in plan.parts)
                    if (p.isSavings)
                      row('Ahorro', '${number(p.amount)} apartados', 1)
                    else
                      left(
                        store.category(p.categoryId)?.name ?? 'Otra',
                        p.amount,
                        store.spentSince(plan, p.categoryId!),
                      ),
                  if (plan.free > 0)
                    left('Libre', plan.free, store.freeSpent(plan)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
