import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../widgets/cheque.dart';
import '../widgets/common.dart';
import '../widgets/discount.dart';
import 'categories.dart';
import '../widgets/motion.dart';
import '../widgets/ledger.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';
import 'plan.dart';

Future<void> openTxForm(
  BuildContext context, {
  Tx? tx,
  TxType type = TxType.expense,
  String? accountId,
  int? amount,
  String note = '',
}) {
  // Lo de otra persona se puede ver, no cambiar.
  if (tx != null && context.read<Store>().isLocked(tx)) {
    return showSheet<void>(context, _TheirSheet(tx));
  }
  // Los préstamos y ajustes no se editan: solo se pueden borrar.
  if (tx != null && (tx.type == TxType.moneyIn || tx.type == TxType.moneyOut)) {
    return showSheet<void>(context, _NeutralSheet(tx));
  }
  return Navigator.push(
    context,
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => TxFormScreen(
        tx: tx,
        initialType: type,
        accountId: accountId,
        amount: amount,
        note: note,
      ),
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
      OutlinedButton.icon(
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

class _TheirSheet extends StatelessWidget {
  const _TheirSheet(this.tx);
  final Tx tx;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SheetTitle('Detalle'),
      TxTile(tx, showDate: true),
      const SizedBox(height: 8),
      Text(
        'Lo anotó ${tx.author}. Solo ${tx.author} puede cambiarlo o borrarlo.',
        style: TextStyle(color: context.muted),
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
    this.amount,
    this.note = '',
  });

  final Tx? tx;
  final TxType initialType;
  final String? accountId;

  /// Lo que ya se sabe de un movimiento nuevo.
  final int? amount;
  final String note;

  @override
  State<TxFormScreen> createState() => _TxFormScreenState();
}

class _TxFormScreenState extends State<TxFormScreen> {
  late final Store _store = context.read<Store>();
  late TxType _type = widget.tx?.type ?? widget.initialType;
  late final _amount = TextEditingController(
    text: switch (widget.tx == null
        ? widget.amount
        : widget.tx!.amount + widget.tx!.discount) {
      null => '',
      final cents => number(cents).replaceAll(',', ''),
    },
  );
  late String? _accountId = widget.tx?.accountId ?? _defaultAccount();
  late String? _toId = widget.tx?.toAccountId;
  late String? _categoryId = widget.tx?.categoryId;
  late DateTime _date = widget.tx?.date ?? _store.now();
  late final _note = TextEditingController(
    text: widget.tx?.note ?? widget.note,
  );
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
  late final _discount = DiscountInput(
    widget.tx == null
        ? 0
        : percentOf(
            widget.tx!.discount,
            widget.tx!.amount + widget.tx!.discount,
          ),
  );
  var _rateEdited = false;
  var _triedToSave = false;

  /// La billetera sin dinero que se pasó de origen a destino.
  String? _flipped;

  @override
  void initState() {
    super.initState();
    _aimTransfer();
  }

  /// De una billetera sin dinero no se puede pasar nada: en una transferencia
  /// nueva es a la que llega, y sale de la que más tiene.
  void _aimTransfer() {
    if (widget.tx != null) return;
    if (!_isTransfer) {
      if (_flipped != null && _toId == _flipped) {
        _accountId = _flipped;
        _toId = null;
      }
      _flipped = null;
      return;
    }
    final from = _from;
    if (from == null || _toId != null || _store.balanceOf(from.id) > 0) return;
    final funded = [
      for (final a in _store.accounts)
        if (a.id != from.id && _store.balanceOf(a.id) > 0) a,
    ]..sort((a, b) => _store.balanceOf(b.id) - _store.balanceOf(a.id));
    // Mejor de su misma moneda, para no hacer un cambio sin querer.
    final source =
        funded.where((a) => a.currency == from.currency).firstOrNull ??
        funded.firstOrNull;
    if (source == null) return;
    _flipped = _toId = from.id;
    _accountId = source.id;
  }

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
  void dispose() {
    _note.dispose();
    _received.dispose();
    _rate.dispose();
    _amount.dispose();
    _discount.dispose();
    super.dispose();
  }

  bool get _isTransfer => _type == TxType.transfer;

  /// El monto escrito, en centavos.
  int get _cents => parseCents(_amount.text) ?? 0;

  Account? get _from => _store.account(_accountId);
  Account? get _to => _store.account(_toId);

  /// Se pregunta en los gastos por transferencia, y siempre en el que ya tiene
  /// un descuento, para poder verlo o quitarlo.
  bool get _asksDiscount =>
      _type == TxType.expense &&
      ((_from?.kind.takesDiscount ?? false) || (widget.tx?.discount ?? 0) > 0);

  /// Lo que se descuenta del monto escrito, en centavos.
  int get _off => _asksDiscount && _discount.isValid
      ? discountOf(_cents, _discount.percent)
      : 0;

  bool get _isExchange =>
      _isTransfer && _to != null && _to!.currency != _from?.currency;

  /// Lo que llegaría según las tasas, para sugerirlo.
  int? get _suggested {
    final from = _from, to = _to;
    if (from == null || to == null) return null;
    final amount = _cents;
    // Recargar el móvil es peso por peso, valga lo que valga después el saldo.
    if (from.currency == 'CUP' && to.currency == 'Saldo') return amount;
    return _store.convert(amount, from.currency, to.currency);
  }

  int? get _toAmount =>
      _received.text.trim().isEmpty ? _suggested : parseCents(_received.text);

  /// Al cambiar divisas por CUP la tasa sale de los propios montos.
  bool get _rateFromExchange => _isExchange && _to!.currency == 'CUP';

  String? get _problem {
    if ((parseNumber(_amount.text) ?? 0) * 100 > maxCents) {
      return 'El monto es demasiado grande';
    }
    if (_cents <= 0) return 'Escribe el monto';
    if (_from == null) return 'Elige una billetera';
    if (_asksDiscount && !_discount.isValid) {
      return 'Escribe el porciento del descuento';
    }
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
    if (_rateFromExchange) rate = _toAmount! / _cents;
    final tx = Tx(
      id: widget.tx?.id ?? newId(),
      type: _type,
      amount: _cents - _off,
      discount: _off,
      accountId: _from!.id,
      currency: _from!.currency,
      date: _date,
      categoryId: _isTransfer ? null : _categoryId,
      toAccountId: _isTransfer ? _to!.id : null,
      toAmount: _isTransfer ? _toAmount : null,
      toCurrency: _isTransfer ? _to!.currency : null,
      rate: rate,
      note: _note.text.trim(),
      recurringId: widget.tx?.recurringId,
      ref: widget.tx?.ref,
      refId: widget.tx?.refId,
    );
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Anotar a mano un pago fijo no debe dejarlo pendiente ni duplicarlo.
    final pending = widget.tx == null ? _store.pendingFor(tx) : null;
    Recurring? fixed;
    if (pending != null) {
      FocusScope.of(context).unfocus();
      final same = await showDialog<bool>(
        context: context,
        builder: (_) => _SameAsFixed(pending, _store.now()),
      );
      // Cerrado sin contestar: no se anota nada todavía.
      if (same == null || !mounted) return;
      if (same) {
        fixed = pending;
        tx.recurringId = pending.id;
      }
    }
    navigator.pop();
    // El movimiento ya cuenta en los totales antes de terminar de guardarse.
    final saving = _store.saveTx(tx);
    // Ya está anotado: solo pasa a la próxima fecha.
    if (fixed != null) _store.skipRecurring(fixed);
    Haptics.play(_overBudget(tx) ? Haptic.warning : Haptic.success);
    // Un cobro nuevo se puede repartir desde el aviso, sin preguntar nada.
    if (widget.tx == null) {
      final split = splitAction(
        _store,
        navigator,
        type: tx.type,
        amount: tx.amount,
        accountId: tx.accountId,
      );
      if (split != null) {
        announce(
          messenger,
          _store.settings.hideBalances
              ? 'Ingreso anotado'
              : 'Ingreso anotado: +${money(tx.amount, tx.currency)}',
          split,
        );
      }
    }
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

  /// En el orden elegido en la pantalla de categorías.
  List<Category> get _categories => _store.visibleCategories(
    income: _type == TxType.income,
    keep: _categoryId,
  );

  Future<void> _pickCategory() async {
    FocusScope.of(context).unfocus();
    const create = '+', arrange = '*';
    final income = _type == TxType.income;
    final id = await showSheet<String>(
      context,
      Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
            const SizedBox(height: 14),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context, create),
                    icon: const Icon(AppIcons.plus, size: 18),
                    label: const Text('Nueva'),
                  ),
                ),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context, arrange),
                    icon: const Icon(AppIcons.slidersHorizontal, size: 18),
                    label: const Text('Organizar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (id == null || !mounted) return;
    if (id == arrange) {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => CategoriesScreen(income: income),
        ),
      );
      if (mounted) setState(() {});
      return;
    }
    final chosen = id == create
        ? await editCategory(context, income: income)
        : id;
    if (chosen != null && mounted) setState(() => _categoryId = chosen);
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
                leading: IconBubble(accountIcon(a.kind, a.currency)),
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
    final amount = _cents;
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
      required String hint,
      String? suffix,
      bool numeric = false,
    }) => TextField(
      controller: controller,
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
        // Si no, la moneda solo sale al tocar el campo.
        floatingLabelBehavior: FloatingLabelBehavior.always,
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
        child: inline(controller: _note, hint: 'Opcional'),
      ),
      if (currency != 'CUP' && !_rateFromExchange)
        FieldRow(
          'Tasa de ese día',
          child: inline(
            controller: _rate,
            hint: _effectiveRate == null
                ? 'Sin tasa'
                : rateText(_effectiveRate!),
            suffix: 'CUP',
            numeric: true,
          ),
        ),
    ];

    // En una computadora, Enter guarda; en el teléfono solo cierra el teclado.
    final desktop = const {
      TargetPlatform.windows,
      TargetPlatform.linux,
      TargetPlatform.macOS,
    }.contains(defaultTargetPlatform);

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
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  Segments<TxType>(
                    options: const [
                      (TxType.expense, 'Gasto'),
                      (TxType.income, 'Ingreso'),
                      (TxType.transfer, 'Transferir'),
                    ],
                    value: _type,
                    onChanged: (type) {
                      Haptics.play(Haptic.select);
                      setState(() {
                        _type = type;
                        _categoryId = null;
                        _aimTransfer();
                      });
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 14, 4, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Monto',
                          style: TextStyle(color: context.muted, fontSize: 13),
                        ),
                        TextField(
                          key: const Key('amount'),
                          controller: _amount,
                          autofocus: widget.tx == null,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.done,
                          inputFormatters: [amountInput],
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) {
                            if (desktop && _problem == null) _save();
                          },
                          style: const TextStyle(
                            fontSize: 40,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: InputDecoration(
                            hintText: '0',
                            hintStyle: TextStyle(color: context.muted),
                            suffixText: currency,
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                            suffixStyle: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: context.muted,
                            ),
                            filled: false,
                            isDense: true,
                            contentPadding: const EdgeInsets.only(bottom: 4),
                            border: UnderlineInputBorder(
                              borderSide: BorderSide(color: context.line),
                            ),
                            enabledBorder: UnderlineInputBorder(
                              borderSide: BorderSide(color: context.line),
                            ),
                            focusedBorder: UnderlineInputBorder(
                              borderSide: BorderSide(
                                color: context.colors.primary,
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Resize(
                      child: Column(
                        children: [
                          for (final (i, row) in rows.indexed) ...[
                            if (i > 0) const Divider(indent: 16, endIndent: 16),
                            row,
                          ],
                        ],
                      ),
                    ),
                  ),
                  Reveal(
                    visible: _asksDiscount,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 8,
                          children: [
                            DiscountPicker(
                              input: _discount,
                              onChanged: () => setState(() {}),
                              error: _triedToSave && !_discount.isValid
                                  ? 'Entre 0 y 100'
                                  : null,
                            ),
                            if (_off > 0) ...[
                              Text(
                                'Te ahorras ${money(_off, currency)}',
                                style: TextStyle(color: context.incomeColor),
                              ),
                              NetAmount(money(amount - _off, currency)),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  Reveal(
                    visible: _isTransfer && _to != null,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                      child: Text(
                        _isTransfer && _to != null
                            ? _exchangeHelp(amount) ?? ''
                            : '',
                        style: TextStyle(color: context.muted, fontSize: 12.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // El aviso va encima del botón para no taparlo.
            Reveal(
              visible: _triedToSave && _problem != null,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _triedToSave ? _problem ?? '' : '',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.expenseColor,
                      fontWeight: FontWeight.w700,
                    ),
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
                    TxType.expense when _off > 0 =>
                      'Guardar ${money(_cents - _off, currency)}',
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

/// ¿Lo que se va a guardar es ese pago fijo?
class _SameAsFixed extends StatelessWidget {
  const _SameAsFixed(this.item, this.now);

  final Recurring item;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final kind = item.isIncome ? 'cobro' : 'pago';
    return ChequeDialog(
      label: '$kind fijo',
      stamp: item.name,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(
            '¿Es el $kind de ${item.name}?',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          Text(
            'Fecha: ${dayLabel(item.nextDate, now).toLowerCase()}. Si es ese, '
            'queda hecho y pasa al próximo.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted, fontSize: 13.5),
          ),
        ],
      ),
      actions: Row(
        spacing: 10,
        children: [
          Expanded(
            child: TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No, es otro'),
            ),
          ),
          Expanded(
            child: FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sí, es ese'),
            ),
          ),
        ],
      ),
    );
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
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          padding: const EdgeInsets.only(top: 6, bottom: 6),
          decoration: ShapeDecoration(
            shape: Underline(
              side: BorderSide(
                color: selected ? context.colors.primary : context.line,
                width: selected ? 3 : 1,
              ),
            ),
          ),
          child: Column(
            children: [
              IconBubble(iconFor(category.icon)),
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
