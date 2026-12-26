import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/seed.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../widgets/common.dart';
import '../widgets/money_selector.dart' show currencyColor;
import '../util/app_icons.dart';
import '../util/haptics.dart';

/// Cuánto hay que apartar al mes para llegar a tiempo.
int? _monthlyNeed(Goal g, DateTime now) {
  final deadline = g.deadline;
  final left = g.target - g.saved;
  if (deadline == null || left <= 0) return null;
  final months = (deadline.year - now.year) * 12 + deadline.month - now.month;
  return (left / (months < 1 ? 1 : months)).ceil();
}

/// Una meta nueva, con lo que ya se sabe de ella.
Future<void> openGoalForm(
  BuildContext context, {
  String name = '',
  int? target,
  DateTime? deadline,
}) => showSheet<void>(
  context,
  _GoalForm(null, name: name, target: target, deadline: deadline),
);

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    return Scaffold(
      appBar: AppBar(title: const Text('Metas de ahorro')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showSheet<void>(context, const _GoalForm(null)),
        icon: const Icon(AppIcons.plus),
        label: const Text('Meta'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          if (store.data.goals.isEmpty)
            const EmptyState(
              icon: AppIcons.flag,
              title: 'Sin metas todavía',
              message:
                  '¿Un refrigerador, un panel solar, un viaje? Crea una meta '
                  'y ve anotando lo que apartas.',
            ),
          for (final g in store.data.goals)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                onTap: () => showSheet<void>(context, _GoalDetail(g.id)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconBubble(iconFor(g.icon)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            g.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '${(g.progress * 100).floor()} %',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ProgressBar(g.progress, context.muted),
                    const SizedBox(height: 8),
                    Text(
                      shown(
                        context,
                        '${number(g.saved)} de ${money(g.target, g.currency)}',
                      ),
                    ),
                    if (_monthlyNeed(g, store.now()) case final need?)
                      Text(
                        shown(
                          context,
                          'Aparta ${money(need, g.currency)} al mes para '
                          'lograrlo el ${fullDate(g.deadline!)}',
                        ),
                        style: TextStyle(color: context.muted, fontSize: 12.5),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _GoalDetail extends StatelessWidget {
  const _GoalDetail(this.id);
  final String id;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final g = store.data.goals.where((g) => g.id == id).firstOrNull;
    if (g == null) return const SizedBox();

    Future<void> move({required bool add}) async {
      var value = await askAmount(
        context,
        title: add ? 'Apartar dinero' : 'Sacar dinero',
        currency: g.currency,
        label: 'Meta',
        stamp: g.name,
        stampColor: currencyColor(context, g.currency),
      );
      if (value == null) return;
      if (!add && value > g.saved) value = g.saved;
      if (value <= 0) return;
      if (add && g.saved < g.target && g.saved + value >= g.target) {
        Haptics.play(Haptic.success);
      }
      await store.addToGoal(g, add ? value : -value);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(
          g.name,
          onDelete: () async {
            final ok = await confirm(
              context,
              'Eliminar meta',
              'Se borrará "${g.name}" y su historial de aportes.',
            );
            if (!ok || !context.mounted) return;
            Navigator.pop(context);
            await store.deleteGoal(g);
          },
        ),
        Text(
          shown(
            context,
            '${number(g.saved)} de ${money(g.target, g.currency)}',
          ),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        ProgressBar(g.progress, context.muted, height: 14),
        const SizedBox(height: 6),
        Text(
          'Es un apartado: el dinero sigue en tus billeteras.',
          style: TextStyle(color: context.muted, fontSize: 12.5),
        ),
        const SizedBox(height: 14),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: FilledButton(
                onPressed: () => move(add: true),
                child: const Text('Apartar'),
              ),
            ),
            Expanded(
              child: OutlinedButton(
                onPressed: g.saved <= 0 ? null : () => move(add: false),
                child: const Text('Sacar'),
              ),
            ),
          ],
        ),
        TextButton.icon(
          onPressed: () => showSheet<void>(context, _GoalForm(g)),
          icon: const Icon(AppIcons.pencil),
          label: const Text('Editar meta'),
        ),
        for (final e in g.entries.reversed)
          ListTile(
            dense: true,
            title: Text(fullDate(e.date)),
            trailing: Text(
              shown(
                context,
                '${e.amount > 0 ? '+' : ''}${money(e.amount, g.currency)}',
              ),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: e.amount > 0
                    ? context.incomeColor
                    : context.expenseColor,
              ),
            ),
          ),
      ],
    );
  }
}

class _GoalForm extends StatefulWidget {
  const _GoalForm(this.goal, {this.name = '', this.target, this.deadline});
  final Goal? goal;

  /// Para una meta nueva que ya trae datos.
  final String name;
  final int? target;
  final DateTime? deadline;

  @override
  State<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<_GoalForm> {
  late final _name = TextEditingController(
    text: widget.goal?.name ?? widget.name,
  );
  late final _target = TextEditingController(
    text: switch (widget.goal?.target ?? widget.target) {
      null => '',
      final cents => number(cents).replaceAll(',', ''),
    },
  );
  late var _currency = widget.goal?.currency ?? 'CUP';
  late var _icon = widget.goal?.icon ?? 'savings';
  late final _color = widget.goal?.color ?? palette.first;
  late DateTime? _deadline = widget.goal == null
      ? widget.deadline
      : widget.goal!.deadline;
  String? _nameError, _targetError;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      SheetTitle(widget.goal == null ? 'Nueva meta' : 'Editar meta'),
      TextField(
        controller: _name,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: '¿Para qué ahorras?',
          errorText: _nameError,
        ),
      ),
      CurrencyPicker(
        value: _currency,
        enabled: widget.goal == null || widget.goal!.entries.isEmpty,
        onChanged: (c) => setState(() => _currency = c),
      ),
      MoneyField(
        controller: _target,
        currency: _currency,
        label: '¿Cuánto necesitas?',
        error: _targetError,
      ),
      DateButton(
        label: 'Fecha límite (opcional)',
        value: _deadline,
        clearable: true,
        onChanged: (d) => setState(() => _deadline = d),
      ),
      IconChooser(value: _icon, onChanged: (i) => setState(() => _icon = i)),
      FilledButton(
        onPressed: () async {
          final target = parseCents(_target.text) ?? 0;
          setState(() {
            _nameError = _name.text.trim().isEmpty ? 'Ponle un nombre' : null;
            _targetError = target <= 0 ? 'Escribe un monto' : null;
          });
          if (_nameError != null || _targetError != null) {
            Haptics.play(Haptic.error);
            return;
          }
          final store = context.read<Store>();
          Navigator.pop(context);
          await store.saveGoal(
            Goal(
              id: widget.goal?.id ?? newId(),
              name: _name.text.trim(),
              currency: _currency,
              target: target,
              icon: _icon,
              color: _color,
              deadline: _deadline,
              entries: widget.goal?.entries,
            ),
          );
        },
        child: const Text('Guardar'),
      ),
    ],
  );
}
