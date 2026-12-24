import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/calculator.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../widgets/common.dart';
import '../widgets/keypad.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';

Future<void> openTxForm(
  BuildContext context, {
  Tx? tx,
  TxType type = TxType.expense,
  String? accountId,
}) {
  // Los préstamos y ajustes no se editan: solo se pueden borrar.
  if (tx != null && (tx.type == TxType.moneyIn || tx.type == TxType.moneyOut)) {
    return showSheet<void>(context, _NeutralSheet(tx));
  }
  return Navigator.push(
    context,
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) =>
          TxFormScreen(tx: tx, initialType: type, accountId: accountId),
    ),
  );
}

/// Borra un movimiento ofreciendo deshacer.
void deleteWithUndo(BuildContext context, Tx tx) {
  final store = context.read<Store>();
  final messenger = ScaffoldMessenger.of(context);
  store.deleteTx(tx);
  Haptics.play(Haptic.delete);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: const Text('Movimiento eliminado'),
        persist: false,
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () => store.restoreTx(tx),
        ),
      ),
    );
}

class _NeutralSheet extends StatelessWidget {
  const _NeutralSheet(this.tx);
  final Tx tx;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SheetTitle('Detalle'),
      TxTile(tx, showDate: true),
      const SizedBox(height: 8),
      Text(
        'Este movimiento cambia tu dinero pero no cuenta como ingreso ni gasto.',
        style: TextStyle(color: context.muted),
      ),
      const SizedBox(height: 16),
      FilledButton.tonalIcon(
        onPressed: () {
          deleteWithUndo(context, tx);
          Navigator.pop(context);
        },
        icon: const Icon(AppIcons.trash2),
        label: const Text('Eliminar movimiento'),
      ),
    ],
  );
}

class TxFormScreen extends StatefulWidget {
  const TxFormScreen({
    super.key,
    this.tx,
    this.initialType = TxType.expense,
    this.accountId,
  });

  final Tx? tx;
  final TxType initialType;
  final String? accountId;

  @override
  State<TxFormScreen> createState() => _TxFormScreenState();
}

class _TxFormScreenState extends State<TxFormScreen> {
  late final Store _store = context.read<Store>();
  late TxType _type = widget.tx?.type ?? widget.initialType;
  late var _expression = widget.tx == null
      ? ''
      : number(widget.tx!.amount).replaceAll(',', '');
  late String? _accountId = widget.tx?.accountId ?? _defaultAccount();
  late String? _toId = widget.tx?.toAccountId;
  late String? _categoryId = widget.tx?.categoryId;
  late DateTime _date = widget.tx?.date ?? _store.now();
  late final _note = TextEditingController(text: widget.tx?.note);
  // Si llegó lo mismo que salió se deja vacío, para que siga al monto.
  late final _received = TextEditingController(
    text:
        widget.tx?.toAmount == null ||
            (widget.tx!.toCurrency == widget.tx!.currency &&
                widget.tx!.toAmount == widget.tx!.amount)
        ? ''
        : number(widget.tx!.toAmount!).replaceAll(',', ''),
  );
  late final _rate = TextEditingController(
    text: widget.tx?.rate == null
        ? ''
        : rateText(widget.tx!.rate!).replaceAll(',', ''),
  );
  final _noteFocus = FocusNode();
  final _receivedFocus = FocusNode();
  final _rateFocus = FocusNode();
  late var _keypad = widget.tx == null;
  var _rateEdited = false;
  var _triedToSave = false;

  /// La última billetera usada, o la primera.
  String? _defaultAccount() {
    final accounts = _store.accounts;
    if (widget.accountId != null) return widget.accountId;
    for (final t in _store.data.txs) {
      if (accounts.any((a) => a.id == t.accountId)) return t.accountId;
    }
    return accounts.firstOrNull?.id;
  }

  @override
  void initState() {
    super.initState();
    for (final f in [_noteFocus, _receivedFocus, _rateFocus]) {
      f.addListener(() {
        if (f.hasFocus) setState(() => _keypad = false);
      });
    }
  }

  @override
  void dispose() {
    _note.dispose();
    _received.dispose();
    _rate.dispose();
    _noteFocus.dispose();
    _receivedFocus.dispose();
    _rateFocus.dispose();
    super.dispose();
  }

  bool get _isTransfer => _type == TxType.transfer;

  Account? get _from => _store.account(_accountId);
  Account? get _to => _store.account(_toId);

  bool get _isExchange =>
      _isTransfer && _to != null && _to!.currency != _from?.currency;

  /// Lo que llegaría según las tasas, para sugerirlo.
  int? get _suggested {
    final from = _from, to = _to;
    if (from == null || to == null) return null;
    final amount = evaluate(_expression);
    return _store.convert(amount, from.currency, to.currency);
  }

  int? get _toAmount =>
      _received.text.trim().isEmpty ? _suggested : parseCents(_received.text);

  /// Al cambiar divisas por CUP la tasa sale de los propios montos.
  bool get _rateFromExchange => _isExchange && _to!.currency == 'CUP';

  String? get _problem {
    if (evaluate(_expression) <= 0) return 'Escribe el monto';
    if (evaluate(_expression) > maxCents) return 'El monto es demasiado grande';
    if (_from == null) return 'Elige una billetera';
    if (_isTransfer) {
      if (_to == null) return 'Elige la billetera de destino';
      if (_to!.id == _from!.id) return 'Elige dos billeteras distintas';
      if ((_toAmount ?? 0) <= 0) return 'Escribe cuánto llega';
    } else {
      final category = _store.category(_categoryId);
      if (category == null || category.isIncome != (_type == TxType.income)) {
        return 'Elige una categoría';
      }
    }
    return null;
  }

  double? get _effectiveRate {
    final from = _from;
    if (from == null || from.currency == 'CUP') return null;
    final typed = parseNumber(_rate.text);
    if (typed != null && typed > 0) return typed;
    // Sin tocar la tasa, un movimiento editado conserva la suya.
    if (widget.tx?.currency == from.currency && !_rateEdited) {
      return widget.tx?.rate;
    }
    return _store.rateOf(from.currency);
  }

  Future<void> _save() async {
    if (_problem != null) {
      Haptics.play(Haptic.error);
      setState(() => _triedToSave = true);
      return;
    }
    var rate = _effectiveRate;
    if (_rateFromExchange) rate = _toAmount! / evaluate(_expression);
    final tx = Tx(
      id: widget.tx?.id ?? newId(),
      type: _type,
      amount: evaluate(_expression),
      accountId: _from!.id,
      currency: _from!.currency,
      date: _date,
      categoryId: _isTransfer ? null : _categoryId,
      toAccountId: _isTransfer ? _to!.id : null,
      toAmount: _isTransfer ? _toAmount : null,
      toCurrency: _isTransfer ? _to!.currency : null,
      rate: rate,
      note: _note.text.trim(),
    );
    Navigator.pop(context);
    // El movimiento ya cuenta en los totales antes de terminar de guardarse.
    final saving = _store.saveTx(tx);
    Haptics.play(_overBudget(tx) ? Haptic.warning : Haptic.success);
    await saving;
  }

  bool _overBudget(Tx tx) {
    if (tx.type != TxType.expense) return false;
    final limit = _store.data.budgets[tx.categoryId];
    return limit != null && _store.spentOn(tx.categoryId!, tx.date) > limit;
  }

  void _setDate(DateTime day) => setState(() {
    final time = _date;
    _date = DateTime(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
      time.second,
    );
  });

  void _openKeypad() {
    FocusScope.of(context).unfocus();
    setState(() => _keypad = true);
  }

  /// Permite escribir el monto con un teclado físico (Windows y web).
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent ||
        _noteFocus.hasFocus ||
        _receivedFocus.hasFocus ||
        _rateFocus.hasFocus) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final char = event.character;
    final String pressed;
    if (char != null && RegExp(r'^[\d.]$').hasMatch(char)) {
      pressed = char;
    } else if (char == ',') {
      pressed = '.';
    } else if (char == '+') {
      pressed = '+';
    } else if (char == '-') {
      pressed = '−';
    } else if (char == '*') {
      pressed = '×';
    } else if (key == LogicalKeyboardKey.backspace) {
      pressed = '⌫';
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _save();
      return KeyEventResult.handled;
    } else {
      return KeyEventResult.ignored;
    }
    setState(() => _expression = pressKey(_expression, pressed));
    return KeyEventResult.handled;
  }

  /// Categorías ordenadas por las que más se usan.
  List<Category> get _categories {
    final uses = <String, int>{};
    for (final t in _store.data.txs.take(200)) {
      if (t.categoryId != null) {
        uses[t.categoryId!] = (uses[t.categoryId!] ?? 0) + 1;
      }
    }
    final list = _store.categoriesOf(income: _type == TxType.income);
    final order = {for (final (i, c) in list.indexed) c.id: i};
    return list..sort((a, b) {
      final byUse = (uses[b.id] ?? 0).compareTo(uses[a.id] ?? 0);
      return byUse != 0 ? byUse : order[a.id]!.compareTo(order[b.id]!);
    });
  }

  Future<void> _pickCategory() async {
    FocusScope.of(context).unfocus();
    final id = await showSheet<String>(
      context,
      Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetTitle('Categoría'),
            LayoutBuilder(
              builder: (context, box) => Wrap(
                children: [
                  for (final c in _categories)
                    SizedBox(
                      width: box.maxWidth / 4,
                      child: _CategoryItem(
                        category: c,
                        selected: c.id == _categoryId,
                        onTap: () => Navigator.pop(context, c.id),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (id != null) setState(() => _categoryId = id);
  }

  Future<void> _pickAccount(
    String title,
    List<Account> accounts,
    String? selected,
    ValueChanged<String> onPicked,
  ) async {
    FocusScope.of(context).unfocus();
    final id = await showSheet<String>(
      context,
      Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitle(title),
            for (final a in accounts)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: IconBubble(accountIcon(a.kind), Color(a.color)),
                title: Text(a.name),
                subtitle: Text(
                  shown(context, money(_store.balanceOf(a.id), a.currency)),
                ),
                trailing: a.id == selected
                    ? Icon(AppIcons.check, color: context.colors.primary)
                    : null,
                onTap: () => Navigator.pop(context, a.id),
              ),
          ],
        ),
      ),
    );
    if (id != null) setState(() => onPicked(id));
  }

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final today = dayOf(_store.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final picked = await showSheet<DateTime>(
      context,
      Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetTitle('Fecha'),
            for (final (label, day) in [('Hoy', today), ('Ayer', yesterday)])
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                title: Text(label),
                subtitle: Text(fullDate(day)),
                trailing: dayOf(_date) == day
                    ? Icon(AppIcons.check, color: context.colors.primary)
                    : null,
                onTap: () => Navigator.pop(context, day),
              ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              leading: const Icon(AppIcons.calendar),
              title: const Text('Otra fecha'),
              onTap: () async {
                final day = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (context.mounted) Navigator.pop(context, day);
              },
            ),
          ],
        ),
      ),
    );
    if (picked != null) _setDate(picked);
  }

  @override
  Widget build(BuildContext context) {
    context.watch<Store>();
    final from = _from;
    final currency = from?.currency ?? 'CUP';
    final amount = evaluate(_expression);
    final accounts = [
      ..._store.accounts,
      // Una billetera archivada debe seguir visible al editar.
      for (final a in [from, _to])
        if (a != null && a.archived) a,
    ];
    final today = dayOf(_store.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final dateText = dayOf(_date) == today
        ? 'Hoy, ${shortDate(_date)}'
        : dayOf(_date) == yesterday
        ? 'Ayer, ${shortDate(_date)}'
        : fullDate(_date);
    final category = _store.category(_categoryId);

    Widget value(String? text, [String hint = 'Elegir']) => Text(
      text ?? hint,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontWeight: FontWeight.w600,
        color: text == null ? context.colors.primary : null,
      ),
    );

    void pickSource() => _pickAccount(
      _isTransfer ? 'Sale de' : 'Cuenta',
      accounts,
      _accountId,
      (id) {
        _accountId = id;
        _rate.clear();
        _received.clear();
        _rateEdited = true;
      },
    );

    /// Campo de texto sin caja, alineado con los demás valores.
    Widget inline({
      required TextEditingController controller,
      required FocusNode focus,
      required String hint,
      String? suffix,
      bool numeric = false,
    }) => TextField(
      controller: controller,
      focusNode: focus,
      textAlign: TextAlign.end,
      style: const TextStyle(fontWeight: FontWeight.w600),
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      textCapitalization: numeric
          ? TextCapitalization.none
          : TextCapitalization.sentences,
      inputFormatters: numeric ? [amountInput] : null,
      onChanged: (_) => setState(() {
        if (controller == _rate) _rateEdited = true;
      }),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: context.muted, fontWeight: FontWeight.w500),
        suffixText: suffix == null ? null : ' $suffix',
        filled: false,
        isDense: true,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
      ),
    );

    final rows = <Widget>[
      if (_isTransfer) ...[
        FieldRow('Sale de', onTap: pickSource, child: value(from?.name)),
        FieldRow(
          'Llega a',
          onTap: () => _pickAccount(
            'Llega a',
            accounts.where((a) => a.id != _accountId).toList(),
            _toId,
            (id) {
              _toId = id;
              _received.clear();
            },
          ),
          child: value(_to?.name),
        ),
        if (_to != null)
          FieldRow(
            'Monto que llega',
            child: inline(
              controller: _received,
              focus: _receivedFocus,
              hint: _suggested == null ? 'Escribir' : number(_suggested!),
              suffix: _to!.currency,
              numeric: true,
            ),
          ),
      ] else ...[
        FieldRow(
          'Categoría',
          onTap: _pickCategory,
          child: value(category?.name),
        ),
        FieldRow('Cuenta', onTap: pickSource, child: value(from?.name)),
      ],
      FieldRow('Fecha', onTap: _pickDate, child: value(dateText)),
      FieldRow(
        'Nota',
        child: inline(controller: _note, focus: _noteFocus, hint: 'Opcional'),
      ),
      if (currency != 'CUP' && !_rateFromExchange)
        FieldRow(
          'Tasa de ese día',
          child: inline(
            controller: _rate,
            focus: _rateFocus,
            hint: _effectiveRate == null
                ? 'Sin tasa'
                : rateText(_effectiveRate!),
            suffix: 'CUP',
            numeric: true,
          ),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.tx == null ? 'Nuevo movimiento' : 'Editar'),
        actions: [
          if (widget.tx != null)
            IconButton(
              tooltip: 'Eliminar',
              icon: const Icon(AppIcons.trash2),
              onPressed: () {
                deleteWithUndo(context, widget.tx!);
                Navigator.pop(context);
              },
            ),
        ],
      ),
      body: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: NotificationListener<UserScrollNotification>(
                  // Al desplazar el formulario se esconde el teclado numérico.
                  onNotification: (n) {
                    if (_keypad &&
                        n.metrics.axis == Axis.vertical &&
                        n.direction == ScrollDirection.reverse) {
                      setState(() => _keypad = false);
                    }
                    return false;
                  },
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      SegmentedButton<TxType>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: TxType.expense,
                            label: Text('Gasto'),
                          ),
                          ButtonSegment(
                            value: TxType.income,
                            label: Text('Ingreso'),
                          ),
                          ButtonSegment(
                            value: TxType.transfer,
                            label: Text('Transferir'),
                          ),
                        ],
                        selected: {_type},
                        onSelectionChanged: (s) {
                          Haptics.play(Haptic.select);
                          setState(() {
                            _type = s.first;
                            _categoryId = null;
                          });
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 14, 0, 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: _openKeypad,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _keypad
                                          ? 'Monto'
                                          : 'Monto · toca para escribir',
                                      style: TextStyle(
                                        color: context.muted,
                                        fontSize: 13,
                                      ),
                                    ),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        money(amount, currency),
                                        key: const Key('amount'),
                                        style: const TextStyle(
                                          fontSize: 40,
                                          height: 1.2,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (hasOperation(_expression))
                                      Text(
                                        _expression,
                                        style: TextStyle(color: context.muted),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (final (i, row) in rows.indexed) ...[
                              if (i > 0)
                                const Divider(indent: 16, endIndent: 16),
                              row,
                            ],
                          ],
                        ),
                      ),
                      if (_isTransfer && _to != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                          child: Text(
                            _exchangeHelp(amount) ?? '',
                            style: TextStyle(
                              color: context.muted,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (_keypad && MediaQuery.viewInsetsOf(context).bottom == 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
                  child: Keypad(
                    onKey: (k) =>
                        setState(() => _expression = pressKey(_expression, k)),
                    onClear: () => setState(() => _expression = ''),
                  ),
                ),
              // El aviso va encima del botón para no taparlo.
              if (_triedToSave && _problem != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _problem!,
                      style: TextStyle(
                        color: context.expenseColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _save,
                    child: Text(switch (_type) {
                      TxType.expense => 'Guardar gasto',
                      TxType.income => 'Guardar ingreso',
                      _ => 'Guardar transferencia',
                    }),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _exchangeHelp(int amount) {
    final from = _from!, to = _to!;
    final received = _toAmount;
    if (received == null || received <= 0 || amount <= 0) {
      return 'Escribe cuánto recibes';
    }
    if (from.currency != to.currency) {
      final high = received >= amount ? received / amount : amount / received;
      final base = received >= amount ? from.currency : to.currency;
      final other = received >= amount ? to.currency : from.currency;
      return 'Cambio a ${rateText(high)} $other por 1 $base';
    }
    final fee = amount - received;
    if (fee > 0) return 'Comisión: ${money(fee, from.currency)}';
    if (fee < 0) return 'Ganancia: ${money(-fee, from.currency)}';
    return 'Cámbialo si cobran comisión';
  }
}

class _CategoryItem extends StatelessWidget {
  const _CategoryItem({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final Category category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color(category.color);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.all(2),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              width: 2,
              color: selected ? color : Colors.transparent,
            ),
            color: selected ? color.withValues(alpha: 0.10) : null,
          ),
          child: Column(
            children: [
              IconBubble(iconFor(category.icon), color),
              const SizedBox(height: 4),
              Text(
                category.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
