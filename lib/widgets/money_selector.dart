// El selector del Resumen: qué dinero se está mirando.
import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/money_filter.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';
import 'ledger.dart';
import 'motion.dart';

/// Lo que tarda el fondo en ir de una opción a otra.
const _glideTime = Duration(milliseconds: 380);
const _openTime = Duration(milliseconds: 460);
const _closeTime = Duration(milliseconds: 300);

/// El color de cada forma de tener el dinero; sin ninguna, el del tema.
Color kindColor(BuildContext context, MoneyKind? kind) => switch (kind) {
  MoneyKind.cash => context.cashColor,
  MoneyKind.transfer => context.wireColor,
  MoneyKind.mobile => context.muted,
  MoneyKind.wallet || null => context.colors.primary,
};

IconData _kindIcon(MoneyKind? kind) => switch (kind) {
  null => AppIcons.layers,
  MoneyKind.cash => AppIcons.banknote,
  MoneyKind.transfer => AppIcons.creditCard,
  MoneyKind.wallet => AppIcons.wallet,
  MoneyKind.mobile => AppIcons.smartphone,
};

class _Option {
  const _Option(
    this.label,
    this.color,
    this.selected,
    this.onTap, {
    this.icon,
    this.flex = 1,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  /// Cuánto sitio pide frente a las otras de su fila.
  final int flex;
}

/// Las monedas en una fila y, debajo de la elegida, cómo se tiene: efectivo,
/// transferencia… La segunda fila solo sale si hay de qué elegir.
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
    final currencies = MoneyFilter.currenciesOf(accounts);
    // Con una sola moneda sobra la fila de monedas.
    final single = currencies.length == 1;
    final current = single ? currencies.first : filter.currency;
    final kinds = current == null
        ? const <MoneyKind>[]
        : MoneyFilter.kindsOf(accounts, current);

    void pick(MoneyFilter next) {
      Haptics.play(Haptic.select);
      onChanged(next);
    }

    final accent = context.colors.primary;
    final top = [
      if (currencies.length > 1) ...[
        _Option(
          'Todo',
          accent,
          filter.currency == null,
          () => pick(MoneyFilter.all),
        ),
        for (final c in currencies)
          _Option(
            c,
            accent,
            filter.currency == c,
            () => pick(MoneyFilter(currency: c)),
          ),
      ],
    ];
    final sub = [
      if (kinds.length > 1)
        for (final kind in <MoneyKind?>[null, ...kinds])
          _Option(
            kind?.label ?? 'Todo',
            kindColor(context, kind),
            filter.kind == kind,
            () => pick(
              MoneyFilter(currency: single ? null : current, kind: kind),
            ),
            icon: _kindIcon(kind),
            flex: 8 + (kind?.label.length ?? 4),
          ),
    ];
    if (top.isEmpty && sub.isEmpty) return const SizedBox.shrink();

    final scheme = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: Banknote(
          inner: scheme.outline,
          side: BorderSide(color: scheme.outline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (top.isNotEmpty) _Segments(options: top),
                _Expand(
                  builder: sub.isEmpty
                      ? null
                      : (entry) => _Segments(
                          key: ValueKey(current),
                          options: sub,
                          cut: top.isNotEmpty,
                          entry: entry,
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

/// Una fila de opciones, con un fondo que resbala hasta la elegida.
class _Segments extends StatelessWidget {
  const _Segments({
    super.key,
    required this.options,
    this.cut = false,
    this.entry,
  });

  final List<_Option> options;

  /// Con una raya de corte arriba.
  final bool cut;

  /// Para que las opciones entren una detrás de otra.
  final Animation<double>? entry;

  static const _height = 44.0;

  /// Con muchas monedas la fila se desliza en vez de apretarlas.
  static const _narrowest = 62.0;

  @override
  Widget build(BuildContext context) {
    final selected = max(0, options.indexWhere((o) => o.selected));
    final total = options.fold<int>(0, (sum, o) => sum + o.flex);
    final before = options
        .take(selected)
        .fold<int>(0, (sum, o) => sum + o.flex);
    final row = SizedBox(
      height: _height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          FadeTransition(
            opacity: entry == null
                ? kAlwaysCompleteAnimation
                : entry!.drive(CurveTween(curve: const Interval(0.3, 0.8))),
            child: _Glide(
              left: before / total,
              right: (before + options[selected].flex) / total,
              color: options[selected].color.withValues(
                alpha: context.isDark ? 0.17 : 0.13,
              ),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, option) in options.indexed)
                  Expanded(
                    flex: option.flex,
                    child: _entering(i, _segment(context, i, option)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    final fitted = LayoutBuilder(
      builder: (context, box) {
        final needed = options.length * _narrowest;
        return needed <= box.maxWidth
            ? row
            : SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(width: needed, child: row),
              );
      },
    );
    if (!cut) return fitted;
    return CustomPaint(
      foregroundPainter: CutLine(context.colors.outline),
      child: fitted,
    );
  }

  Widget _entering(int place, Widget child) {
    final animation = entry;
    if (animation == null) return child;
    final start = min(0.2 + place * 0.12, 0.5);
    final turn = animation.drive(
      CurveTween(curve: Interval(start, start + 0.5, curve: Curves.easeOut)),
    );
    return FadeTransition(
      opacity: turn,
      child: SlideTransition(
        position: turn.drive(
          Tween(begin: const Offset(0, -0.45), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }

  Widget _segment(BuildContext context, int place, _Option option) {
    final time = motionOf(context, _glideTime);
    final style = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontSize: 13.5,
        height: 1.2,
        fontWeight: option.selected ? FontWeight.w700 : FontWeight.w500,
        color: option.selected ? context.colors.onSurface : context.muted,
      ),
    );
    return Semantics(
      button: true,
      selected: option.selected,
      inMutuallyExclusiveGroup: true,
      child: Builder(
        builder: (context) => InkWell(
          onTap: () {
            option.onTap();
            // Solo se mueve la fila, no la pantalla.
            final box = context.findRenderObject();
            final row = Scrollable.maybeOf(context, axis: Axis.horizontal);
            if (box != null) {
              row?.position.ensureVisible(
                box,
                alignment: 0.5,
                duration: time,
                curve: Curves.easeOutCubic,
              );
            }
          },
          child: CustomPaint(
            foregroundPainter: place == 0
                ? null
                : CutLine(context.colors.outline, vertical: true),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      if (option.icon != null)
                        Icon(option.icon, size: 16, color: option.color),
                      // La doble raya de una cuenta cerrada, bajo la elegida.
                      TweenAnimationBuilder<Color?>(
                        tween: ColorTween(
                          end: option.selected
                              ? option.color
                              : option.color.withValues(alpha: 0),
                        ),
                        duration: time,
                        builder: (context, color, child) => DecoratedBox(
                          decoration: ShapeDecoration(
                            shape: Underline(
                              side: BorderSide(color: color!, width: 3),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: child,
                          ),
                        ),
                        child: AnimatedDefaultTextStyle(
                          duration: time,
                          style: style,
                          child: Text(option.label, maxLines: 1),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// El fondo de la opción elegida. Al cambiar, el borde que va delante sale
/// primero y el otro lo alcanza: se estira y se recoge.
class _Glide extends StatefulWidget {
  const _Glide({required this.left, required this.right, required this.color});

  /// Fracciones del ancho de la fila.
  final double left, right;
  final Color color;

  @override
  State<_Glide> createState() => _GlideState();
}

class _GlideState extends State<_Glide> with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(vsync: this, value: 1);
  late var _fromLeft = widget.left, _fromRight = widget.right;
  late var _fromColor = widget.color;
  late var _toLeft = widget.left, _toRight = widget.right;
  late var _toColor = widget.color;

  double _at(double from, double to, bool leads) => lerpDouble(
    from,
    to,
    (leads ? Curves.easeOutCubic : Curves.easeInOutCubic).transform(
      _animation.value,
    ),
  )!;

  bool get _rightwards => _toLeft + _toRight > _fromLeft + _fromRight;
  double get _left => _at(_fromLeft, _toLeft, !_rightwards);
  double get _right => _at(_fromRight, _toRight, _rightwards);
  Color get _color => Color.lerp(_fromColor, _toColor, _animation.value)!;

  @override
  void didUpdateWidget(_Glide old) {
    super.didUpdateWidget(old);
    if (widget.left == _toLeft &&
        widget.right == _toRight &&
        widget.color == _toColor) {
      return;
    }
    final left = _left, right = _right, color = _color;
    _fromLeft = left;
    _fromRight = right;
    _fromColor = color;
    _toLeft = widget.left;
    _toRight = widget.right;
    _toColor = widget.color;
    _animation.duration = motionOf(context, _glideTime);
    _animation.forward(from: 0);
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _animation,
    builder: (context, _) => CustomPaint(
      painter: _Pill(_left, _right, _color),
      child: const SizedBox.expand(),
    ),
  );
}

class _Pill extends CustomPainter {
  const _Pill(this.left, this.right, this.color);

  final double left, right;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromLTRBR(
      left * size.width,
      0,
      right * size.width,
      size.height,
      const Radius.circular(3),
    ),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_Pill old) =>
      left != old.left || right != old.right || color != old.color;
}

/// La segunda fila: se despliega y se recoge. Al cerrarse sigue pintando lo
/// último que tuvo, y al cambiar de moneda funde una fila con la otra.
class _Expand extends StatefulWidget {
  const _Expand({required this.builder});

  /// Null: cerrada.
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
    // Cerrada no se construye nada.
    builder: (context, _) => _animation.isDismissed
        ? const SizedBox.shrink()
        : SizeTransition(
            alignment: Alignment.topCenter,
            sizeFactor: _animation.drive(
              CurveTween(curve: Curves.easeInOutCubicEmphasized),
            ),
            child: FadeThrough(child: _builder!(_animation)),
          ),
  );
}
