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
        'Este movimiento cambia el saldo pero no cuenta como ingreso ni gasto.',
        style: TextStyle(color: context.muted),
      ),
      const SizedBox(height: 16),
      FilledButton.tonalIcon(
        onPressed: () {
          deleteWithUndo(context, tx);
          Navigator.pop(context);
        },
        icon: const Icon(Icons.delete_outline_rounded),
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
    await _store.saveTx(tx);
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

  @override
  Widget build(BuildContext context) {
    context.watch<Store>();
    final from = _from;
    final currency = from?.currency ?? 'CUP';
    final amount = evaluate(_expression);
    final color = switch (_type) {
      TxType.income => context.incomeColor,
      TxType.expense => context.expenseColor,
      _ => context.colors.primary,
    };
    final today = dayOf(_store.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final otherDay = dayOf(_date) != today && dayOf(_date) != yesterday;
    final accounts = [
      ..._store.accounts,
      // Una billetera archivada debe seguir visible al editar.
      for (final a in [from, _to])
        if (a != null && a.archived) a,
    ];

    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(
        text,
        style: TextStyle(color: context.muted, fontWeight: FontWeight.w600),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.tx == null ? 'Nuevo movimiento' : 'Editar'),
        actions: [
          if (widget.tx != null)
            IconButton(
              tooltip: 'Eliminar',
              icon: const Icon(Icons.delete_outline_rounded),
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
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
                        onSelectionChanged: (s) => setState(() {
                          _type = s.first;
                          _categoryId = null;
                        }),
                      ),
                      InkWell(
                        onTap: _openKeypad,
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Column(
                            children: [
                              FittedBox(
                                child: Text(
                                  money(amount, currency),
                                  key: const Key('amount'),
                                  style: TextStyle(
                                    fontSize: 40,
                                    fontWeight: FontWeight.w800,
                                    color: color,
                                  ),
                                ),
                              ),
                              if (!_keypad)
                                Text(
                                  'Toca el monto para escribir',
                                  style: TextStyle(
                                    color: context.muted,
                                    fontSize: 12,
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
                      label(_isTransfer ? 'Sale de' : 'Billetera'),
                      AccountPicker(
                        accounts: accounts,
                        value: _accountId,
                        onChanged: (id) => setState(() {
                          _accountId = id;
                          _rate.clear();
                          _received.clear();
                          _rateEdited = true;
                        }),
                      ),
                      if (_isTransfer) ...[
                        label('Llega a'),
                        AccountPicker(
                          accounts: accounts
                              .where((a) => a.id != _accountId)
                              .toList(),
                          value: _toId,
                          onChanged: (id) => setState(() {
                            _toId = id;
                            _received.clear();
                          }),
                        ),
                        if (_to != null) ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _received,
                            focusNode: _receivedFocus,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [amountInput],
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Monto que llega',
                              suffixText: _to!.currency,
                              hintText: _suggested == null
                                  ? null
                                  : number(_suggested!),
                              floatingLabelBehavior:
                                  FloatingLabelBehavior.always,
                              helperText: _exchangeHelp(amount),
                              helperMaxLines: 2,
                            ),
                          ),
                        ],
                      ] else ...[
                        label('Categoría'),
                        LayoutBuilder(
                          builder: (context, box) => Wrap(
                            children: [
                              for (final c in _categories)
                                SizedBox(
                                  width: box.maxWidth / 4,
                                  child: _CategoryItem(
                                    category: c,
                                    selected: c.id == _categoryId,
                                    onTap: () =>
                                        setState(() => _categoryId = c.id),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                      label('Fecha'),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('Hoy'),
                            selected: dayOf(_date) == today,
                            onSelected: (_) => _setDate(today),
                          ),
                          ChoiceChip(
                            label: const Text('Ayer'),
                            selected: dayOf(_date) == yesterday,
                            onSelected: (_) => _setDate(yesterday),
                          ),
                          ChoiceChip(
                            avatar: const Icon(Icons.event_rounded, size: 18),
                            showCheckmark: false,
                            label: Text(otherDay ? fullDate(_date) : 'Otra'),
                            selected: otherDay,
                            onSelected: (_) async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _date,
                                firstDate: DateTime(2000),
                                lastDate: DateTime(2100),
                              );
                              if (picked != null) _setDate(picked);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _note,
                        focusNode: _noteFocus,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Nota (opcional)',
                          prefixIcon: Icon(Icons.edit_note_rounded),
                        ),
                      ),
                      if (currency != 'CUP' && !_rateFromExchange) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _rate,
                          focusNode: _rateFocus,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [amountInput],
                          onChanged: (_) => setState(() => _rateEdited = true),
                          decoration: InputDecoration(
                            labelText: 'Tasa de ese día (1 $currency en CUP)',
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                            hintText: _effectiveRate == null
                                ? 'Sin tasa definida'
                                : rateText(_effectiveRate!),
                            suffixText: 'CUP',
                          ),
                        ),
                      ],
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
                    child: const Text('Guardar'),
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
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.all(2),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              width: 2,
              color: selected ? color : Colors.transparent,
            ),
            color: selected ? color.withValues(alpha: 0.10) : null,
          ),
          child: Column(
            children: [
              IconBubble(iconFor(category.icon), color, size: 40),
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
