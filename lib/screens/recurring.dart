import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';

class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final today = dayOf(store.now());
    return Scaffold(
      appBar: AppBar(title: const Text('Pagos fijos')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: store.accounts.isEmpty
            ? null
            : () => showSheet<void>(context, const _RecurringForm(null)),
        icon: const Icon(AppIcons.plus),
        label: const Text('Pago fijo'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          if (store.data.recurring.isEmpty)
            const EmptyState(
              icon: AppIcons.calendarClock,
              title: 'Sin pagos fijos',
              message:
                  'Agrega la corriente, el teléfono, el alquiler o tu salario '
                  'y anótalos con un toque cuando llegue la fecha.',
            ),
          for (final r in store.sortedRecurring)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                onTap: () => showSheet<void>(context, _RecurringForm(r)),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconBubble(
                          iconFor(store.category(r.categoryId)?.icon),
                          Color(
                            store.category(r.categoryId)?.color ?? 0xFF7F8B9B,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${r.frequency.label} · '
                                '${dayLabel(r.nextDate, store.now())}',
                                style: TextStyle(
                                  color: r.nextDate.isBefore(today)
                                      ? context.expenseColor
                                      : context.muted,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          shown(
                            context,
                            '${r.isIncome ? '+' : '−'}'
                            '${money(r.amount, store.account(r.accountId)?.currency ?? '')}',
                          ),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: r.isIncome
                                ? context.incomeColor
                                : context.expenseColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      spacing: 10,
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: context.muted,
                            ),
                            onPressed: () => store.skipRecurring(r),
                            child: const FittedBox(child: Text('Saltar')),
                          ),
                        ),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              Haptics.play(Haptic.success);
                              await store.registerRecurring(r);
                              messenger.showSnackBar(
                                SnackBar(content: Text('${r.name} anotado')),
                              );
                            },
                            child: FittedBox(
                              child: Text(r.isIncome ? 'Ya cobré' : 'Ya pagué'),
                            ),
                          ),
                        ),
                      ],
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

class _RecurringForm extends StatefulWidget {
  const _RecurringForm(this.item);
  final Recurring? item;

  @override
  State<_RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends State<_RecurringForm> {
  late final Store _store = context.read<Store>();
  late final _name = TextEditingController(text: widget.item?.name);
  late final _amount = TextEditingController(
    text: widget.item == null
        ? ''
        : number(widget.item!.amount).replaceAll(',', ''),
  );
  late var _isIncome = widget.item?.isIncome ?? false;
  late var _accountId = widget.item?.accountId ?? _store.accounts.first.id;
  late String? _categoryId = widget.item?.categoryId;
  late var _frequency = widget.item?.frequency ?? Frequency.monthly;
  late var _next = widget.item?.nextDate ?? dayOf(_store.now());
  String? _nameError, _amountError, _categoryError;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final categories = _store.categoriesOf(income: _isIncome);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        SheetTitle(
          item == null ? 'Nuevo pago fijo' : 'Editar pago fijo',
          onDelete: item == null
              ? null
              : () async {
                  final ok = await confirm(
                    context,
                    'Eliminar ${item.name}',
                    'Lo que ya anotaste se conserva.',
                  );
                  if (!ok || !context.mounted) return;
                  Navigator.pop(context);
                  await _store.deleteRecurring(item);
                },
        ),
        Segments<bool>(
          options: const [(false, 'Pago'), (true, 'Cobro')],
          value: _isIncome,
          onChanged: (v) => setState(() {
            _isIncome = v;
            _categoryId = null;
          }),
        ),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Nombre (ej. Corriente)',
            errorText: _nameError,
          ),
        ),
        AccountPicker(
          accounts: _store.accounts,
          value: _accountId,
          onChanged: (id) => setState(() => _accountId = id),
        ),
        MoneyField(
          controller: _amount,
          currency: _store.account(_accountId)?.currency ?? 'CUP',
          error: _amountError,
        ),
        DropdownButtonFormField<String>(
          dropdownColor: context.colors.surfaceContainerLow,
          key: ValueKey(_isIncome),
          initialValue: categories.any((c) => c.id == _categoryId)
              ? _categoryId
              : null,
          decoration: InputDecoration(
            labelText: 'Categoría',
            errorText: _categoryError,
          ),
          items: [
            for (final c in categories)
              DropdownMenuItem(value: c.id, child: Text(c.name)),
          ],
          onChanged: (v) => _categoryId = v,
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final f in Frequency.values)
              ChoiceChip(
                label: Text(f.label),
                selected: _frequency == f,
                onSelected: (_) => setState(() => _frequency = f),
              ),
          ],
        ),
        DateButton(
          label: 'Próxima fecha',
          value: _next,
          onChanged: (d) => setState(() => _next = d!),
        ),
        FilledButton(
          onPressed: () async {
            final amount = parseCents(_amount.text) ?? 0;
            setState(() {
              _nameError = _name.text.trim().isEmpty ? 'Ponle un nombre' : null;
              _amountError = amount <= 0 ? 'Escribe un monto' : null;
              _categoryError = categories.any((c) => c.id == _categoryId)
                  ? null
                  : 'Elige una categoría';
            });
            if (_nameError != null ||
                _amountError != null ||
                _categoryError != null) {
              Haptics.play(Haptic.error);
              return;
            }
            Navigator.pop(context);
            await _store.saveRecurring(
              Recurring(
                id: item?.id ?? newId(),
                name: _name.text.trim(),
                isIncome: _isIncome,
                amount: amount,
                accountId: _accountId,
                categoryId: _categoryId!,
                frequency: _frequency,
                nextDate: _next,
                // Si no se cambió la fecha se respeta el día original.
                anchorDay: item?.nextDate == _next ? item?.anchorDay : null,
              ),
            );
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
