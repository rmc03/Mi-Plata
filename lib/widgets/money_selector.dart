// El selector del Resumen: un billete por moneda, en una fila que se desliza, y
// debajo cómo se reparte la elegida. Cada nombre lleva su icono al lado.
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/money_filter.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/format.dart';
import '../util/haptics.dart';
import '../util/icons.dart';
import 'common.dart';
import 'ledger.dart';
import 'motion.dart';

const _pickTime = Duration(milliseconds: 380);
const _barTime = Duration(milliseconds: 560);
const _openTime = Duration(milliseconds: 460);
const _closeTime = Duration(milliseconds: 300);

/// El color de cada forma de tener el dinero; sin ninguna, el del tema.
Color kindColor(BuildContext context, MoneyKind? kind) => switch (kind) {
  MoneyKind.cash => context.cashColor,
  MoneyKind.transfer => context.wireColor,
  MoneyKind.mobile => context.muted,
  MoneyKind.wallet || null => context.colors.primary,
};

/// La tinta de cada billete, como en los de verdad: cada uno la suya, sacada
/// del tema.
Color currencyColor(BuildContext context, String? code) {
  Color mix(Color a, Color b) => Color.lerp(a, b, 0.5)!;
  final green = context.colors.primary;
  return switch (code) {
    null => context.colors.onSurface,
    'CUP' => context.cashColor,
    'USD' => green,
    'EUR' => context.wireColor,
    'Clásica' => context.warningColor,
    'USDT' => mix(green, context.wireColor),
    'Zelle' => mix(context.wireColor, context.warningColor),
    'CAD' => mix(context.cashColor, context.warningColor),
    _ => mix(context.cashColor, green),
  };
}

IconData _kindIcon(MoneyKind kind) => switch (kind) {
  MoneyKind.cash => AppIcons.banknote,
  MoneyKind.transfer => AppIcons.creditCard,
  MoneyKind.wallet => AppIcons.wallet,
  MoneyKind.mobile => AppIcons.smartphone,
};

class MoneySelector extends StatelessWidget {
  const MoneySelector({
    super.key,
    required this.accounts,
    required this.filter,
    required this.onChanged,
  });

  final List<Account> accounts;
  final MoneyFilter filter;
  final ValueChanged<MoneyFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final currencies = MoneyFilter.currenciesOf(accounts);
    // Con una sola moneda sobran los billetes.
    final single = currencies.length == 1;
    final current = single ? currencies.first : filter.currency;
    final kinds = current == null
        ? const <MoneyKind>[]
        : MoneyFilter.kindsOf(accounts, current);
    final split = kinds.length > 1;
    if (currencies.isEmpty || (single && !split)) {
      return const SizedBox.shrink();
    }

    void pick(MoneyFilter next) {
      Haptics.play(Haptic.select);
      onChanged(next);
    }

    int held(Iterable<Account> of) =>
        of.fold(0, (sum, a) => sum + store.balanceOf(a.id));
    final byCurrency = {
      for (final c in currencies)
        c: held(accounts.where((a) => a.currency == c)),
    };
    // Sumado por monedas y convertido una vez, como el total de arriba.
    var all = 0;
    for (final e in byCurrency.entries) {
      all += store.convert(e.value, e.key, 'CUP') ?? 0;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!single)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              // Que asome el siguiente hasta el borde de la pantalla.
              clipBehavior: Clip.none,
              child: Row(
                spacing: 8,
                children: [
                  for (final code in <String?>[null, ...currencies])
                    _Note(
                      key: ValueKey(code),
                      code: code,
                      amount: shown(
                        context,
                        number(code == null ? all : byCurrency[code]!),
                      ),
                      selected: filter.currency == code,
                      onTap: () => pick(MoneyFilter(currency: code)),
                    ),
                ],
              ),
            ),
          _Expand(
            builder: !split
                ? null
                : (entry) => _Split(
                    currency: current!,
                    sums: {
                      for (final kind in kinds)
                        kind: held(
                          accounts.where(
                            (a) =>
                                a.currency == current &&
                                MoneyKind.of(a.kind) == kind,
                          ),
                        ),
                    },
                    selected: filter.kind,
                    entry: entry,
                    hidden: store.settings.hideBalances,
                    onTap: (kind) => pick(
                      MoneyFilter(
                        currency: single ? null : current,
                        // Otro toque en la misma vuelve a enseñarlo todo.
                        kind: filter.kind == kind && filter.accountId == null
                            ? null
                            : kind,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Una moneda dibujada como un billete: el doble filete, las líneas grabadas,
/// el nombre con su sello y la cifra.
class _Note extends StatefulWidget {
  const _Note({
    super.key,
    required this.code,
    required this.amount,
    required this.selected,
    required this.onTap,
  });

  /// Null: todo junto, en CUP.
  final String? code;
  final String amount;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> {
  var _pressed = false;

  @override
  void initState() {
    super.initState();
    if (widget.selected) _bringIntoView();
  }

  @override
  void didUpdateWidget(_Note old) {
    super.didUpdateWidget(old);
    if (widget.selected && !old.selected) _bringIntoView();
  }

  /// El elegido se centra. Solo se mueve la fila, no la pantalla.
  void _bringIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = context.findRenderObject();
      final row = Scrollable.maybeOf(context, axis: Axis.horizontal);
      if (box == null) return;
      row?.position.ensureVisible(
        box,
        alignment: 0.5,
        duration: motionOf(context, _pickTime),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final ink = currencyColor(context, widget.code);
    final scheme = context.colors;
    // Con letra grande el billete crece con ella.
    final grow = max(1.0, MediaQuery.textScalerOf(context).scale(14) / 14);
    final paper = scheme.surfaceContainerLow;
    final tinted = Color.alphaBlend(
      ink.withValues(alpha: context.isDark ? 0.14 : 0.10),
      paper,
    );

    return Semantics(
      button: true,
      selected: widget.selected,
      inMutuallyExclusiveGroup: true,
      // Se hunde al tocarlo.
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1,
        duration: motionOf(context, const Duration(milliseconds: 120)),
        curve: Curves.easeOut,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: widget.selected ? 1 : 0),
          duration: motionOf(context, _pickTime),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => Material(
            color: Color.lerp(paper, tinted, t),
            shape: Banknote(
              radius: 3,
              inner: Color.lerp(
                scheme.outline,
                ink.withValues(alpha: 0.75),
                t,
              )!,
              side: BorderSide(
                color: Color.lerp(scheme.outline, ink, t)!,
                width: 1 + t * 0.6,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (down) => setState(() => _pressed = down),
              child: SizedBox(
                width: 116 * (1 + (grow - 1) * 0.6),
                height: 60 * grow,
                child: CustomPaint(
                  painter: _Engraving(ink, t),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(11, 8, 9, 8),
                    child: _figures(context, ink, t),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _figures(BuildContext context, Color ink, double t) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Text(
              (widget.code ?? 'Todo').toUpperCase(),
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                height: 1.2,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w800,
                color: Color.lerp(context.muted, ink, t),
              ),
            ),
            // Al elegirlo, el sello da un saltito.
            Transform.scale(
              scale: 1 + 0.25 * sin(pi * t),
              child: _Seal(currencyIcon(widget.code), ink, strength: t),
            ),
          ],
        ),
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          widget.amount,
          maxLines: 1,
          style: const TextStyle(
            fontSize: 16.5,
            height: 1.2,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ],
  );
}

/// El sello redondo con un signo, que va pegado a su nombre.
class _Seal extends StatelessWidget {
  const _Seal(this.icon, this.ink, {required this.strength});

  final IconData icon;
  final Color ink;

  /// De 0 a 1: cuánto está elegido.
  final double strength;

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: ink.withValues(alpha: 0.1 + 0.12 * strength),
      border: Border.all(color: ink.withValues(alpha: 0.4 + 0.5 * strength)),
    ),
    child: Icon(
      icon,
      size: 12.5,
      color: Color.lerp(ink.withValues(alpha: 0.85), ink, strength),
    ),
  );
}

/// Las ondas finas del fondo de un billete. Al elegirlo corren un poco.
class _Engraving extends CustomPainter {
  const _Engraving(this.ink, this.t);

  final Color ink;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = ink.withValues(alpha: 0.11 + 0.11 * t);
    canvas
      ..save()
      ..clipRect((Offset.zero & size).deflate(4.5));
    for (var i = 0; i < 9; i++) {
      final y = i * size.height / 8;
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= size.width; x += 4) {
        path.lineTo(x, y + 4 * sin(x / 17 + i * 0.7 + t * pi));
      }
      canvas.drawPath(path, line);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Engraving old) => ink != old.ink || t != old.t;
}

/// Cómo se reparte una moneda: una barra por tramos y, debajo, cuánto hay en
/// cada forma. Tocar una se queda con ella.
class _Split extends StatelessWidget {
  const _Split({
    required this.currency,
    required this.sums,
    required this.selected,
    required this.entry,
    required this.hidden,
    required this.onTap,
  });

  final String currency;
  final Map<MoneyKind, int> sums;
  final MoneyKind? selected;

  /// Lo que lleva desplegada: la barra crece con ella.
  final Animation<double> entry;
  final bool hidden;
  final ValueChanged<MoneyKind> onTap;

  @override
  Widget build(BuildContext context) {
    final total = sums.values.fold<int>(0, (s, v) => s + max(0, v));
    // Con las cifras ocultas, o sin nada, partes iguales.
    double share(MoneyKind kind) => !sums.containsKey(kind)
        ? 0
        : hidden || total == 0
        ? 1 / sums.length
        : max(0, sums[kind]!) / total;
    final bar = _BarData(
      [for (final kind in MoneyKind.values) share(kind)],
      [
        for (final kind in MoneyKind.values)
          kindColor(
            context,
            kind,
          ).withValues(alpha: selected == null || selected == kind ? 1 : 0.25),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TweenAnimationBuilder<_BarData>(
            tween: _BarTween(end: bar),
            duration: motionOf(context, _barTime),
            curve: Curves.easeInOutCubicEmphasized,
            builder: (context, data, _) => AnimatedBuilder(
              animation: entry,
              builder: (context, _) => CustomPaint(
                size: const Size.fromHeight(7),
                painter: _Bar(data, Curves.easeOutCubic.transform(entry.value)),
              ),
            ),
          ),
          const SizedBox(height: 4),
          FadeThrough(
            child: Row(
              key: ValueKey(currency),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, kind) in sums.keys.indexed)
                  Expanded(
                    // «Transferencia» pide más sitio que «Saldo».
                    flex: 6 + kind.label.length,
                    child: _Part(
                      kind: kind,
                      amount: hidden ? '••••' : number(sums[kind]!),
                      selected: selected == kind,
                      align: i == 0
                          ? Alignment.centerLeft
                          : i == sums.length - 1
                          ? Alignment.centerRight
                          : Alignment.center,
                      onTap: () => onTap(kind),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Part extends StatelessWidget {
  const _Part({
    required this.kind,
    required this.amount,
    required this.selected,
    required this.align,
    required this.onTap,
  });

  final MoneyKind kind;
  final String amount;
  final bool selected;
  final Alignment align;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = kindColor(context, kind);
    final time = motionOf(context, _pickTime);
    return Semantics(
      button: true,
      selected: selected,
      child: Align(
        alignment: align,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(3),
          child: AnimatedContainer(
            duration: time,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: selected ? 0.15 : 0),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: align == Alignment.centerRight
                  ? CrossAxisAlignment.end
                  : align == Alignment.center
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 5,
                    children: [
                      Text(
                        kind.label,
                        maxLines: 1,
                        style: TextStyle(color: context.muted, fontSize: 12.5),
                      ),
                      _Seal(_kindIcon(kind), color, strength: selected ? 1 : 0),
                    ],
                  ),
                ),
                // La doble raya de una cuenta cerrada, bajo la elegida.
                TweenAnimationBuilder<Color?>(
                  tween: ColorTween(
                    end: selected ? color : color.withValues(alpha: 0),
                  ),
                  duration: time,
                  builder: (context, line, child) => DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: Underline(
                        side: BorderSide(color: line!, width: 3),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: child,
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      amount,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 14.5,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                      ),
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
}

/// Un tramo por cada forma, en su orden: así la barra se transforma al pasar de
/// una moneda a otra en vez de volver a empezar.
@immutable
class _BarData {
  const _BarData(this.shares, this.colors);

  final List<double> shares;
  final List<Color> colors;

  @override
  bool operator ==(Object other) =>
      other is _BarData &&
      listEquals(other.shares, shares) &&
      listEquals(other.colors, colors);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(shares), Object.hashAll(colors));
}

class _BarTween extends Tween<_BarData> {
  _BarTween({super.end});

  @override
  _BarData lerp(double t) => _BarData(
    [
      for (final (i, from) in begin!.shares.indexed)
        from + (end!.shares[i] - from) * t,
    ],
    [
      for (final (i, from) in begin!.colors.indexed)
        Color.lerp(from, end!.colors[i], t)!,
    ],
  );
}

class _Bar extends CustomPainter {
  const _Bar(this.data, this.grown);

  final _BarData data;

  /// De 0 a 1: hasta dónde ha llegado.
  final double grown;

  static const _gap = 2.0;
  static const _least = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    // Cuánto «está» cada tramo, para que aparezca y se vaya sin saltos. Por
    // poco que sea, lo que hay se ve.
    final there = [for (final s in data.shares) (s * 2000).clamp(0.0, 1.0)];
    final count = there.fold<double>(0, (a, b) => a + b);
    if (count == 0) return;
    final sum = data.shares.fold<double>(0, (a, b) => a + max(0, b));
    final free = size.width - _gap * max(0, count - 1) - _least * count;
    var x = 0.0;
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width * grown, size.height),
          const Radius.circular(2),
        ),
      );
    for (final (i, share) in data.shares.indexed) {
      if (there[i] == 0) continue;
      final width = _least * there[i] + free * max(0, share) / sum;
      canvas.drawRect(
        Rect.fromLTWH(x, 0, width, size.height),
        Paint()..color = data.colors[i],
      );
      x += width + _gap * there[i];
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Bar old) => data != old.data || grown != old.grown;
}

/// El reparto: se despliega y se recoge. Al cerrarse sigue pintando lo último
/// que tuvo.
class _Expand extends StatefulWidget {
  const _Expand({required this.builder});

  /// Null: cerrado.
  final Widget Function(Animation<double> entry)? builder;

  @override
  State<_Expand> createState() => _ExpandState();
}

class _ExpandState extends State<_Expand> with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    value: widget.builder == null ? 0 : 1,
  );
  late var _builder = widget.builder;

  @override
  void didUpdateWidget(_Expand old) {
    super.didUpdateWidget(old);
    _builder = widget.builder ?? _builder;
    if ((old.builder == null) == (widget.builder == null)) return;
    _animation
      ..duration = motionOf(context, _openTime)
      ..reverseDuration = motionOf(context, _closeTime);
    widget.builder == null ? _animation.reverse() : _animation.forward();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _animation,
    // Cerrado no se construye nada.
    builder: (context, _) => _animation.isDismissed
        ? const SizedBox.shrink()
        : SizeTransition(
            alignment: Alignment.topCenter,
            sizeFactor: _animation.drive(
              CurveTween(curve: Curves.easeInOutCubicEmphasized),
            ),
            child: FadeTransition(
              opacity: _animation.drive(
                CurveTween(curve: const Interval(0.3, 1)),
              ),
              child: _builder!(_animation),
            ),
          ),
  );
}
