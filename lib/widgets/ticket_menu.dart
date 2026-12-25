import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';
import 'ledger.dart';
import 'motion.dart';

/// Un renglón del menú.
class MenuOption<T> {
  const MenuOption(this.value, this.label, {this.icon, this.detail});

  final T value;
  final String label;
  final IconData? icon;

  /// A la derecha, por ejemplo el dinero de una billetera.
  final String? detail;
}

/// Botón que despliega un menú unido a él: los dos forman una sola pieza, con
/// el doble filete de un billete y los renglones separados por líneas de corte.
class MenuButton<T> extends StatelessWidget {
  const MenuButton({
    super.key,
    required this.label,
    required this.options,
    required this.onSelected,
    this.selected,
    this.icon,
    this.tooltip,
    this.active = false,
    this.caption,
    this.error,
  });

  final String label;
  final IconData? icon;
  final List<MenuOption<T>> options;
  final T? selected;
  final ValueChanged<T> onSelected;
  final String? tooltip;

  /// Hay algo elegido que está filtrando: el botón se rellena.
  final bool active;

  /// Con [caption] ocupa todo el ancho, como un campo de formulario.
  final String? caption;
  final String? error;

  bool get _field => caption != null;

  Widget _face(BuildContext context, {required bool open}) {
    final filled = active && !open;
    final color = filled
        ? context.colors.onPrimaryContainer
        : context.colors.onSurface;
    final accent = filled ? color : context.colors.primary;
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: _field ? 15 : 13,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13),
      child: Row(
        mainAxisSize: _field ? MainAxisSize.max : MainAxisSize.min,
        spacing: 8,
        children: [
          if (icon != null) Icon(icon, size: 18, color: accent),
          if (_field)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    caption!,
                    style: TextStyle(fontSize: 11.5, color: context.muted),
                  ),
                  text,
                ],
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: text,
            ),
          RotatedBox(
            quarterTurns: open ? 2 : 0,
            child: Icon(AppIcons.chevronDown, size: 14, color: accent),
          ),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    Haptics.play(Haptic.select);
    FocusScope.of(context).unfocus();
    final navigator = Navigator.of(context);
    final box = context.findRenderObject()! as RenderBox;
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    final anchor = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    final route = _TicketRoute<T>(
      anchor: anchor,
      face: _face(context, open: true),
      options: options,
      selected: selected,
      duration: motionOf(context),
    );
    final picked = await navigator.push(route);
    if (picked == null) return;
    // El botón cambia cuando el menú ya se fue: si cambia antes, asoma más
    // ancho por detrás de la pestaña y parece que se estira.
    await route.completed;
    Haptics.play(Haptic.tap);
    onSelected(picked.value);
  }

  @override
  Widget build(BuildContext context) {
    final fill = active
        ? context.colors.primaryContainer
        : context.colors.surfaceContainerLow;
    final edge = error != null
        ? context.expenseColor
        : active
        ? context.colors.primaryContainer
        : context.colors.outline;
    Widget button = Material(
      color: fill,
      shape: Banknote(
        inner: active ? Colors.transparent : edge,
        side: BorderSide(color: edge),
      ),
      clipBehavior: Clip.antiAlias,
      child: Builder(
        builder: (context) => InkWell(
          onTap: () => _open(context),
          child: SizedBox(
            height: _field ? 58 : 42,
            child: _face(context, open: false),
          ),
        ),
      ),
    );
    button = Semantics(button: true, child: button);
    if (tooltip != null) button = Tooltip(message: tooltip, child: button);
    if (error == null) return button;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        button,
        Text(
          error!,
          style: TextStyle(color: context.expenseColor, fontSize: 12),
        ),
      ],
    );
  }
}

/// Envuelve el valor para distinguir «no elegí nada» de un valor nulo.
class _Picked<T> {
  const _Picked(this.value);
  final T value;
}

class _TicketRoute<T> extends PopupRoute<_Picked<T>> {
  _TicketRoute({
    required this.anchor,
    required this.face,
    required this.options,
    required this.selected,
    required this.duration,
  });

  final Rect anchor;
  final Widget face;
  final List<MenuOption<T>> options;
  final T? selected;
  final Duration duration;

  static const _row = 52.0;
  static const _pad = 8.0;

  @override
  Color get barrierColor => const Color(0x80000000);

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Cerrar menú';

  @override
  Duration get transitionDuration => duration;

  @override
  Duration get reverseTransitionDuration =>
      duration == Duration.zero ? duration : const Duration(milliseconds: 110);

  @override
  Widget buildPage(BuildContext context, Animation<double> a, _) {
    final screen = MediaQuery.sizeOf(context);
    final safe = MediaQuery.viewPaddingOf(context);
    final width = math.min(math.max(anchor.width, 310.0), screen.width - 24);
    // Cuelga alineado con el borde izquierdo del botón; si no cabe, con el
    // derecho.
    final left = anchor.left + width <= screen.width - 12
        ? anchor.left
        : math.max(12.0, anchor.right - width);

    final wanted = options.length * _row + _pad * 2;
    final below = screen.height - safe.bottom - anchor.bottom - 12;
    final above = anchor.top - safe.top - 12;
    final up = below < math.min(wanted, 220) && above > below;
    final height = math.min(wanted, up ? above : below);

    final panel = Rect.fromLTWH(
      left,
      up ? anchor.top - height : anchor.bottom,
      width,
      height,
    );
    final curve = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);

    return AnimatedBuilder(
      animation: curve,
      builder: (context, _) {
        // Al abrir se despliega un poco desde el botón; al cerrar solo se
        // desvanece, sin encogerse.
        final closing = a.status == AnimationStatus.reverse;
        final open = closing ? height : height * (0.72 + 0.28 * curve.value);
        final shown = up
            ? Rect.fromLTRB(
                panel.left,
                anchor.top - open,
                panel.right,
                anchor.top,
              )
            : Rect.fromLTWH(panel.left, anchor.bottom, width, open);
        return Opacity(
          opacity: closing ? a.value : curve.value,
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _Ticket(
                      tab: anchor,
                      panel: shown,
                      up: up,
                      fill: context.colors.surfaceContainerLow,
                      edge: context.colors.primary,
                      inner: context.colors.outline,
                    ),
                  ),
                ),
              ),
              // Tocar la pestaña vuelve a cerrar.
              Positioned.fromRect(
                rect: anchor,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: () => Navigator.pop(context),
                    child: face,
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: shown,
                child: ClipRect(
                  child: OverflowBox(
                    alignment: up
                        ? Alignment.bottomCenter
                        : Alignment.topCenter,
                    minHeight: height,
                    maxHeight: height,
                    child: Material(
                      type: MaterialType.transparency,
                      child: _list(context),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _list(BuildContext context) => ListView.builder(
    padding: const EdgeInsets.all(_pad),
    itemExtent: _row,
    itemCount: options.length,
    itemBuilder: (context, i) {
      final o = options[i];
      final on = o.value == selected;
      return CustomPaint(
        foregroundPainter: i == 0 ? null : _Cut(context.line),
        child: Semantics(
          selected: on,
          button: true,
          child: Ink(
            decoration: BoxDecoration(
              color: on
                  ? context.colors.primaryContainer.withValues(alpha: 0.28)
                  : null,
              borderRadius: BorderRadius.circular(4),
            ),
            child: InkWell(
              onTap: () => Navigator.pop(context, _Picked(o.value)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  spacing: 10,
                  children: [
                    SizedBox(
                      width: 18,
                      child: on
                          ? Icon(
                              AppIcons.check,
                              size: 18,
                              color: context.colors.primary,
                            )
                          : null,
                    ),
                    if (o.icon != null)
                      Icon(
                        o.icon,
                        size: 19,
                        color: on ? context.colors.primary : context.muted,
                      ),
                    Expanded(
                      child: Text(
                        o.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: on ? FontWeight.w800 : FontWeight.w500,
                        ),
                      ),
                    ),
                    if (o.detail != null)
                      Text(
                        o.detail!,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: on ? context.colors.onSurface : context.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// El contorno de la pestaña y el panel como una sola figura.
class _Ticket extends CustomPainter {
  const _Ticket({
    required this.tab,
    required this.panel,
    required this.up,
    required this.fill,
    required this.edge,
    required this.inner,
  });

  final Rect tab, panel;
  final bool up;
  final Color fill, edge, inner;

  static const _r = 8.0;

  Path _shape(double inset) {
    final r = Radius.circular(math.max(1, _r - inset * 0.8));
    // Donde el borde de la pestaña sigue en el del panel, no hay esquina.
    final flushLeft = (tab.left - panel.left).abs() < 1;
    final flushRight = (tab.right - panel.right).abs() < 1;
    final t = tab.deflate(inset);
    final p = panel.deflate(inset);
    // La pestaña se mete en el panel para que se fundan en una figura.
    final neck = up
        ? Rect.fromLTRB(t.left, p.bottom - _r, t.right, t.bottom)
        : Rect.fromLTRB(t.left, t.top, t.right, p.top + _r);
    final tabPath = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          neck,
          topLeft: up ? Radius.zero : r,
          topRight: up ? Radius.zero : r,
          bottomLeft: up ? r : Radius.zero,
          bottomRight: up ? r : Radius.zero,
        ),
      );
    final panelPath = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          p,
          topLeft: !up && flushLeft ? Radius.zero : r,
          topRight: !up && flushRight ? Radius.zero : r,
          bottomLeft: up && flushLeft ? Radius.zero : r,
          bottomRight: up && flushRight ? Radius.zero : r,
        ),
      );
    return Path.combine(PathOperation.union, tabPath, panelPath);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final outer = _shape(0.5);
    canvas
      ..drawShadow(outer, Colors.black, 14, false)
      ..drawPath(outer, Paint()..color = fill);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas
      ..drawPath(outer, line..color = edge)
      ..drawPath(_shape(4), line..color = inner);
  }

  @override
  bool shouldRepaint(_Ticket old) =>
      tab != old.tab || panel != old.panel || fill != old.fill;
}

/// Línea de corte entre dos renglones.
class _Cut extends CustomPainter {
  const _Cut(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    for (var x = 8.0; x < size.width - 8; x += 8) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_Cut old) => color != old.color;
}
