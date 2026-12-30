import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import 'motion.dart';
import 'ledger.dart';
import 'discount.dart';
import '../util/icons.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';
import 'cheque.dart';
import 'money_selector.dart' show currencyColor;

/// Texto de dinero que se oculta con el modo "ocultar cantidades".
String shown(BuildContext context, String text) =>
    context.read<Store>().settings.hideBalances ? '••••' : text;

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    // Sin caja: una raya arriba y el margen de color, como en un libro.
    decoration: BoxDecoration(
      color: color,
      border: Border(
        top: BorderSide(color: context.colors.outline),
        left: BorderSide(color: context.colors.outline, width: 2),
      ),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// El título de un bloque, por dentro, con su raya debajo.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 12),
    padding: const EdgeInsets.only(left: 4),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: context.line)),
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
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
        ?trailing,
      ],
    ),
  );
}

/// Un bloque con su título dentro, como las páginas de un libro de cuentas.
class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.padding = EdgeInsets.zero,
  });

  final String title;
  final Widget child;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title, trailing: trailing),
          Padding(padding: padding, child: child),
        ],
      ),
    ),
  );
}

/// El icono suelto, con un toque del color de su elemento.
class IconBubble extends StatelessWidget {
  const IconBubble(this.icon, {super.key, this.size = 40});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Icon(icon, size: size * 0.56, color: context.muted),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconBubble(icon, size: 72),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: context.text.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.muted),
        ),
        if (action != null) ...[
          const SizedBox(height: 20),
          OutlinedButton(onPressed: onAction, child: Text(action!)),
        ],
      ],
    ),
  );
}

class ProgressBar extends StatelessWidget {
  const ProgressBar(this.value, this.color, {super.key, this.height = 3});

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: TweenAnimationBuilder<double>(
      key: ValueKey(ScreenEntry.of(context)),
      tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
      duration: motionOf(context, motionSlow),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => LinearProgressIndicator(
        value: value,
        minHeight: height,
        color: color,
        backgroundColor: color.withValues(alpha: 0.16),
      ),
    ),
  );
}

/// Un importe que cuenta hasta su valor, o puntos si está oculto.
class Amount extends StatelessWidget {
  const Amount(
    this.cents, {
    super.key,
    this.currency,
    this.sign = '',
    this.style,
    this.textAlign,
  });

  final int cents;

  /// Sin moneda se escribe solo el número.
  final String? currency;
  final String sign;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    String text(int v) =>
        '$sign${currency == null ? number(v) : money(v, currency!)}';
    if (context.read<Store>().settings.hideBalances) {
      return Text(shown(context, ''), style: style, textAlign: textAlign);
    }
    return CountUp(
      cents,
      builder: (context, v) =>
          Text(text(v), style: style, textAlign: textAlign),
    );
  }
}

/// Barra "‹ Diciembre 2026 ›".
class MonthSelector extends StatelessWidget {
  const MonthSelector({
    super.key,
    required this.label,
    required this.onPrevious,
    required this.onNext,
  });

  final String label;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        tooltip: 'Anterior',
        onPressed: onPrevious,
        icon: const Icon(AppIcons.chevronLeft),
      ),
      SizedBox(
        width: 170,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      IconButton(
        tooltip: 'Siguiente',
        onPressed: onNext,
        icon: const Icon(AppIcons.chevronRight),
      ),
    ],
  );
}

/// La casilla que sustituye al icono mientras se seleccionan movimientos.
class _Mark extends StatelessWidget {
  const _Mark(this.checked);
  final bool checked;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: checked,
    child: SizedBox.square(
      dimension: 40,
      child: Center(
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: checked ? context.colors.primary : null,
            border: Border.all(
              color: checked ? context.colors.primary : context.muted,
              width: 1.6,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: checked
              ? Icon(AppIcons.check, size: 18, color: context.colors.onPrimary)
              : null,
        ),
      ),
    ),
  );
}

class TxTile extends StatelessWidget {
  const TxTile(
    this.tx, {
    super.key,
    this.onTap,
    this.onLongPress,
    this.selected,
    this.showDate = false,
    this.inAccount,
  });

  final Tx tx;

  /// Dentro de una billetera no hace falta repetir su nombre.
  final String? inAccount;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Null fuera del modo de selección.
  final bool? selected;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final account = store.account(tx.accountId);
    final target = store.account(tx.toAccountId);
    final category = store.category(tx.categoryId);

    late final String title;
    late final IconData icon;
    var subtitle = tx.accountId == inAccount ? '' : account?.name ?? '';
    var sign = '';
    Color? amountColor;

    switch (tx.type) {
      case TxType.income || TxType.expense:
        final income = tx.type == TxType.income;
        title = category?.name ?? (income ? 'Ingreso' : 'Gasto');
        icon = iconFor(category?.icon);
        sign = income ? '+' : '−';
        amountColor = income ? context.incomeColor : null;
      case TxType.transfer:
        title = tx.toCurrency != tx.currency
            ? 'Cambio de moneda'
            : 'Transferencia';
        icon = AppIcons.arrowLeftRight;
        subtitle = '${account?.name ?? '?'} → ${target?.name ?? '?'}';
      case TxType.moneyIn || TxType.moneyOut:
        final incoming = tx.type == TxType.moneyIn;
        title = switch (tx.ref) {
          TxRef.move => incoming ? 'Dinero que entró' : 'Dinero que salió',
          TxRef.adjustment => 'Ajuste de dinero',
          TxRef.debtPayment => incoming ? 'Cobro de deuda' : 'Pago de deuda',
          _ => incoming ? 'Préstamo recibido' : 'Préstamo entregado',
        };
        icon = switch (tx.ref) {
          TxRef.adjustment => AppIcons.slidersHorizontal,
          TxRef.move => AppIcons.arrowLeftRight,
          _ => AppIcons.handshake,
        };
        sign = incoming ? '+' : '−';
    }

    final details = [
      subtitle,
      // En una compartida interesa primero quién fue.
      ?tx.author,
      if (tx.note.isNotEmpty && tx.ref != TxRef.adjustment) tx.note,
      if (showDate) shortDate(tx.date),
    ].where((s) => s.isNotEmpty).join(' · ');

    final cup = tx.currency == 'CUP' ? null : store.cupValue(tx);
    final second = tx.type == TxType.transfer && tx.toCurrency != tx.currency
        ? '→ ${money(tx.toAmount ?? 0, tx.toCurrency ?? '')}'
        : cup != null
        ? '≈ ${money(cup, 'CUP')}'
        : null;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        color: selected == true
            ? context.colors.primary.withValues(alpha: 0.16)
            : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            if (selected == null) IconBubble(icon) else _Mark(selected!),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    details,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.muted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  shown(context, '$sign${money(tx.amount, tx.currency)}'),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: amountColor,
                  ),
                ),
                if (second != null)
                  Text(
                    shown(context, second),
                    style: TextStyle(color: context.muted, fontSize: 12),
                  ),
                if (tx.discount > 0)
                  Text(
                    shown(
                      context,
                      '−${percentText(percentOf(tx.discount, tx.amount + tx.discount))} % '
                      'de ${number(tx.amount + tx.discount)}',
                    ),
                    style: TextStyle(color: context.muted, fontSize: 12),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<T?> showSheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: child,
        ),
      ),
    );

class SheetTitle extends StatelessWidget {
  const SheetTitle(this.title, {super.key, this.onDelete});

  final String title;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: context.text.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (onDelete != null)
          IconButton(
            tooltip: 'Eliminar',
            onPressed: onDelete,
            icon: Icon(AppIcons.trash2, color: context.expenseColor),
          ),
      ],
    ),
  );
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String message, {
  String action = 'Eliminar',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              // Solo vibra si lo que se confirma borra algo.
              if (action == 'Eliminar' || action.startsWith('Borrar')) {
                Haptics.play(Haptic.delete);
              }
              Navigator.pop(context, true);
            },
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// Pide un monto. Devuelve centavos, o null si se cancela. [preview] dice en
/// el momento qué cambia con lo escrito; sin ella, o si no dice nada, debajo va
/// [message].
Future<int?> askAmount(
  BuildContext context, {
  required String title,
  required String currency,
  String? message,
  int? initial,
  bool allowZero = false,
  String label = 'Monto',
  String? stamp,
  Color? stampColor,
  String? Function(int cents)? preview,
}) => showDialog<int>(
  context: context,
  builder: (_) => _AmountDialog(
    title: title,
    currency: currency,
    message: message,
    initial: initial,
    allowZero: allowZero,
    label: label,
    stamp: stamp,
    stampColor: stampColor,
    preview: preview,
  ),
);

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({
    required this.title,
    required this.currency,
    required this.message,
    required this.initial,
    required this.allowZero,
    required this.label,
    required this.stamp,
    required this.stampColor,
    required this.preview,
  });

  final String title;
  final String currency;
  final String? message;
  final int? initial;
  final bool allowZero;
  final String label;
  final String? stamp;
  final Color? stampColor;
  final String? Function(int cents)? preview;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  late final _controller = TextEditingController(
    text: widget.initial == null
        ? ''
        : number(widget.initial!).replaceAll(',', ''),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = parseCents(_controller.text);
    if (value == null || (value == 0 && !widget.allowZero)) {
      Haptics.play(Haptic.error);
      setState(() => _error = 'Escribe un monto válido');
    } else {
      Navigator.pop(context, value);
    }
  }

  /// La cifra, grande y centrada, con su moneda al lado.
  Widget _figure(BuildContext context) {
    // Con muchas cifras se achica para que quepan.
    final size = switch (_controller.text.length) {
      > 10 => 28.0,
      > 8 => 34.0,
      _ => 46.0,
    };
    const none = InputBorder.none;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      spacing: 8,
      children: [
        Flexible(
          child: IntrinsicWidth(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 72),
              child: Semantics(
                label: 'Monto',
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [amountInput],
                  onChanged: (_) => setState(() => _error = null),
                  onSubmitted: (_) => _submit(),
                  style: TextStyle(
                    fontSize: size,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    color: context.colors.onSurface,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    border: none,
                    enabledBorder: none,
                    focusedBorder: none,
                  ),
                ),
              ),
            ),
          ),
        ),
        Text(
          widget.currency,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.muted,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cents = parseCents(_controller.text);
    final below =
        _error ??
        (cents == null ? null : widget.preview?.call(cents)) ??
        widget.message;
    return ChequeDialog(
      label: widget.label,
      stamp: widget.stamp,
      stampColor: widget.stampColor,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Text(
            widget.title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: context.muted,
            ),
          ),
          _figure(context),
          const ChequeRule(),
          Resize(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: AnimatedSwitcher(
                duration: motionOf(context),
                // Solo se funde al entrar o salir el error, no en cada tecla.
                child: Text(
                  below ?? '',
                  key: ValueKey(_error != null),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _error != null
                        ? context.expenseColor
                        : context.muted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      actions: Row(
        spacing: 10,
        children: [
          Expanded(
            flex: 2,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
          ),
          Expanded(
            flex: 3,
            child: FilledButton(
              onPressed: _submit,
              child: const Text('Guardar'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Abre el enlace en el navegador; si no se puede, lo deja copiado.
Future<void> openLink(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    // Sin navegador que lo abra: se copia abajo.
  }
  if (opened) return;
  await Clipboard.setData(ClipboardData(text: url));
  messenger.showSnackBar(const SnackBar(content: Text('Enlace copiado')));
}

class MoneyField extends StatelessWidget {
  const MoneyField({
    super.key,
    required this.controller,
    required this.currency,
    this.label = 'Monto',
    this.error,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String currency;
  final String label;
  final String? error;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: autofocus,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [amountInput],
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    decoration: InputDecoration(
      labelText: label,
      suffixText: currency,
      errorText: error,
    ),
  );
}

/// Pide a cuántos CUP se toma [currency] y lo guarda.
Future<void> editRate(BuildContext context, String currency) async {
  final store = context.read<Store>();
  final current = store.rateOf(currency);
  // Cuánto hay en esa moneda, para decir en qué se queda.
  var held = 0;
  for (final a in store.accounts) {
    if (a.currency == currency) held += store.balanceOf(a.id);
  }
  final shown = held > 0 && !store.settings.hideBalances;
  final value = await askAmount(
    context,
    title: '1 $currency equivale a',
    currency: 'CUP',
    initial: current == null ? null : (current * 100).round(),
    label: 'Tasa de cambio',
    stamp: currency,
    stampColor: currencyColor(context, currency),
    preview: !shown
        ? null
        : (cents) =>
              'Tus ${money(held, currency)} = '
              '${money((held * cents / 100).round(), 'CUP')}',
  );
  if (value != null) await store.setRate(currency, value / 100);
}

class CurrencyPicker extends StatelessWidget {
  const CurrencyPicker({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.saldo = true,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final bool enabled;

  /// Si se ofrece el saldo del móvil.
  final bool saldo;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final c in Currency.all)
        if (saldo || c.code != 'Saldo')
          ChoiceChip(
            label: Text(c.code),
            selected: value == c.code,
            onSelected: enabled ? (_) => onChanged(c.code) : null,
          ),
    ],
  );
}

class AccountPicker extends StatelessWidget {
  const AccountPicker({
    super.key,
    required this.accounts,
    required this.value,
    required this.onChanged,
  });

  final List<Account> accounts;
  final String? value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      spacing: 8,
      children: [
        for (final a in accounts)
          ChoiceChip(
            avatar: Icon(
              accountIcon(a.kind, a.currency),
              size: 18,
              color: context.muted,
            ),
            showCheckmark: false,
            label: Text(a.name),
            selected: value == a.id,
            onSelected: (_) => onChanged(a.id),
          ),
      ],
    ),
  );
}

class IconChooser extends StatefulWidget {
  const IconChooser({super.key, required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<IconChooser> createState() => _IconChooserState();
}

class _IconChooserState extends State<IconChooser> {
  late var _group = iconGroups.keys.firstWhere(
    (g) => iconGroups[g]!.contains(widget.value),
    orElse: () => iconGroups.keys.first,
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: 6,
          children: [
            for (final g in iconGroups.keys)
              ChoiceChip(
                label: Text(g),
                selected: g == _group,
                onSelected: (_) => setState(() => _group = g),
              ),
          ],
        ),
      ),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final key in iconGroups[_group]!)
            InkWell(
              key: ValueKey('icono-$key'),
              onTap: () => widget.onChanged(key),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 3,
                      color: widget.value == key
                          ? context.colors.primary
                          : Colors.transparent,
                    ),
                  ),
                ),
                child: IconBubble(iconFor(key), size: 40),
              ),
            ),
        ],
      ),
    ],
  );
}

/// Botón que muestra una fecha y abre el calendario.
class DateButton extends StatelessWidget {
  const DateButton({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.clearable = false,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool clearable;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () async {
      final picked = await showDatePicker(
        context: context,
        initialDate: value ?? DateTime.now(),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );
      if (picked != null) onChanged(picked);
    },
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: clearable && value != null
            ? IconButton(
                tooltip: 'Quitar fecha',
                onPressed: () => onChanged(null),
                icon: const Icon(AppIcons.x),
              )
            : const Icon(AppIcons.calendar, size: 20),
      ),
      child: Text(value == null ? 'Sin fecha' : fullDate(value!)),
    ),
  );
}

/// Fila de formulario "Etiqueta ...... valor ›".
class FieldRow extends StatelessWidget {
  const FieldRow(this.label, {super.key, required this.child, this.onTap});

  final String label;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 50),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Text(label, style: TextStyle(color: context.muted)),
            const SizedBox(width: 12),
            Expanded(
              child: Align(alignment: Alignment.centerRight, child: child),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 6),
              Icon(AppIcons.chevronRight, size: 18, color: context.muted),
            ],
          ],
        ),
      ),
    ),
  );
}

/// La suma de las tarjetas y cuentas de una moneda.
class TransferHeader extends StatelessWidget {
  const TransferHeader(this.group, {super.key});
  final List<Account> group;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final currency = group.first.currency;
    final total = store.totalOf(group);
    final cards = group.every((a) => a.kind == AccountKind.card);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Row(
        children: [
          IconBubble(AppIcons.arrowLeftRight),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  currency == 'CUP'
                      ? 'Transferencia CUP'
                      : 'Tarjetas $currency',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${group.length} ${cards ? 'tarjetas' : 'cuentas'}',
                  style: TextStyle(color: context.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Amount(
            total,
            currency: currency,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: total < 0 ? context.expenseColor : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Automático, claro u oscuro.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key, this.compact = false});

  /// En una sola fila, para la bienvenida.
  final bool compact;

  static const _modes = [
    ('system', 'Automático', AppIcons.sunMoon),
    ('light', 'Claro', AppIcons.sun),
    ('dark', 'Oscuro', AppIcons.moon),
  ];

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final brightness = Theme.of(context).brightness;
    final chosen = paletteOf(store.settings.palette);
    void mode(String id) => store.updateSettings((s) => s.theme = id);

    Widget dot(AppPalette palette) {
      final selected = palette.id == chosen.id;
      final color = palette.of(brightness).accent;
      return Tooltip(
        message: palette.name,
        child: Semantics(
          button: true,
          selected: selected,
          child: InkResponse(
            radius: 24,
            onTap: () {
              Haptics.play(Haptic.select);
              store.updateSettings((s) => s.palette = palette.id);
            },
            child: AnimatedContainer(
              duration: motionOf(context),
              width: compact ? 34 : 42,
              height: compact ? 34 : 42,
              padding: EdgeInsets.all(selected ? 4 : 7),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  width: 2,
                  color: selected ? color : Colors.transparent,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              ),
            ),
          ),
        ),
      );
    }

    if (compact) {
      // Una sola fila: colores a un lado, claro u oscuro al otro.
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            for (final p in palettes) dot(p),
            Container(
              width: 1,
              height: 22,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              color: context.line,
            ),
            for (final (id, label, icon) in _modes)
              IconButton(
                tooltip: label,
                visualDensity: VisualDensity.compact,
                isSelected: store.settings.theme == id,
                style: IconButton.styleFrom(
                  shape: Underline(
                    side: BorderSide(
                      width: 3,
                      color: store.settings.theme == id
                          ? context.colors.primary
                          : Colors.transparent,
                    ),
                  ),
                ),
                onPressed: () => mode(id),
                icon: Icon(
                  icon,
                  size: 19,
                  color: store.settings.theme == id
                      ? context.colors.primary
                      : context.muted,
                ),
              ),
          ],
        ),
      );
    }

    return Section(
      title: 'Apariencia',
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Row(
            children: [
              for (final p in palettes)
                Expanded(
                  child: Column(
                    spacing: 2,
                    children: [
                      dot(p),
                      Text(
                        p.name,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: p.id == chosen.id
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: p.id == chosen.id ? null : context.muted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          Segments<String>(
            options: [for (final (id, label, _) in _modes) (id, label)],
            value: store.settings.theme,
            onChanged: mode,
          ),
        ],
      ),
    );
  }
}

/// Un atajo con marco de billete, para una fila de ellos.
class ActionTile extends StatelessWidget {
  const ActionTile(
    this.icon,
    this.label,
    this.onTap, {
    super.key,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// El atajo principal de la fila, relleno.
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final frame = Banknote(
      inner: primary ? scheme.onPrimaryContainer : scheme.outline,
      side: BorderSide(
        color: primary ? scheme.primaryContainer : scheme.outline,
      ),
    );
    return Expanded(
      child: Opacity(
        opacity: onTap == null ? 0.45 : 1,
        child: Material(
          color: primary ? scheme.primaryContainer : scheme.surfaceContainerLow,
          shape: frame,
          child: InkWell(
            onTap: onTap,
            customBorder: frame,
            child: Container(
              constraints: const BoxConstraints(minHeight: 70),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 22,
                    color: primary ? scheme.onPrimaryContainer : scheme.primary,
                  ),
                  const SizedBox(height: 5),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: primary ? scheme.onPrimaryContainer : null,
                      ),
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

/// Un renglón de una cuenta: el concepto, quizá con una nota, y la cifra.
class LedgerLine extends StatelessWidget {
  const LedgerLine(
    this.label,
    this.value, {
    super.key,
    this.detail,
    this.color,
  });

  final String label;

  /// Ya escrito; se oculta si las cantidades están ocultas.
  final String value;
  final String? detail;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 42),
    padding: const EdgeInsets.symmetric(vertical: 6),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: context.line)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label),
              if (detail != null)
                Text(
                  detail!,
                  style: TextStyle(color: context.muted, fontSize: 12),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          shown(context, value),
          style: TextStyle(fontWeight: FontWeight.w700, color: color),
        ),
      ],
    ),
  );
}

/// Una respuesta que se ve de un vistazo.
class Verdict extends StatelessWidget {
  const Verdict({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Framed(
    padding: const EdgeInsets.all(14),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 2),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: color,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(text, style: const TextStyle(fontSize: 13)),
            ],
          ),
        ),
      ],
    ),
  );
}
