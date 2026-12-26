// El estilo "libro de cuentas": rayas en vez de cajas, subrayados en vez de
// botones rellenos, y arriba las líneas finas del papel de un cheque.
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'motion.dart';

/// El fondo de todas las pantallas. Va detrás de cada página, opaco.
class Paper extends StatelessWidget {
  const Paper({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.colors.surface,
    child: CustomPaint(
      painter: _Lines(
        context.colors.onSurface.withValues(
          alpha: context.isDark ? 0.17 : 0.15,
        ),
      ),
      child: child,
    ),
  );
}

/// Las mismas líneas finas, para la cabecera de algo más pequeño.
CustomPainter fineLines(Color color, {required double height}) =>
    _Lines(color, height: height);

/// Haces de líneas que se cruzan y se apagan hacia abajo.
class _Lines extends CustomPainter {
  const _Lines(this.color, {this.height = 330});

  final Color color;
  final double height;

  @override
  void paint(Canvas canvas, Size size) {
    final clear = color.withValues(alpha: 0);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, height),
        [color, color, clear],
        [0, 0.4, 1],
      );
    final path = Path();
    for (var i = 0; i < 34; i++) {
      final y = i * 9 - 60.0;
      path
        ..moveTo(-10, y)
        ..cubicTo(80, y + 46, 170, y - 30, 260, y + 26)
        ..cubicTo(350, y + 82, 380, y + 60, 410, y + 20);
    }
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, size.width, height))
      // Dibujadas para 390 de ancho; se estiran al de la pantalla.
      ..scale(size.width / 390, 1)
      ..drawPath(path, paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_Lines old) => color != old.color || height != old.height;
}

/// El borde de un billete: un marco y, un poco más adentro, un filete.
class Banknote extends OutlinedBorder {
  const Banknote({required this.inner, this.radius = 6, super.side});

  final Color inner;
  final double radius;

  RRect _frame(Rect rect, double inset) => RRect.fromRectAndRadius(
    rect.deflate(inset),
    Radius.circular(radius > inset * 0.8 ? radius - inset * 0.8 : 0),
  );

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(_frame(rect, side.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRRect(_frame(rect, 0));

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = inner;
    canvas.drawRRect(_frame(rect, 3.5), line);
    if (side.style == BorderStyle.none) return;
    canvas.drawRRect(
      _frame(rect, side.width / 2),
      line
        ..strokeWidth = side.width
        ..color = side.color,
    );
  }

  @override
  Banknote copyWith({BorderSide? side}) =>
      Banknote(inner: inner, radius: radius, side: side ?? this.side);

  @override
  ShapeBorder scale(double t) =>
      Banknote(inner: inner, radius: radius, side: side.scale(t));

  @override
  bool operator ==(Object other) =>
      other is Banknote &&
      other.inner == inner &&
      other.radius == radius &&
      other.side == side;

  @override
  int get hashCode => Object.hash(inner, radius, side);
}

/// Línea de corte, como las de un boleto: arriba de lo que se pinta o, de pie,
/// a su izquierda.
class CutLine extends CustomPainter {
  const CutLine(this.color, {this.vertical = false});

  final Color color;
  final bool vertical;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    final length = vertical ? size.height : size.width;
    Offset at(double d) => vertical ? Offset(0, d) : Offset(d, 0);
    for (var d = 8.0; d < length - 8; d += 8) {
      canvas.drawLine(at(d), at(d + 4), paint);
    }
  }

  @override
  bool shouldRepaint(CutLine old) =>
      color != old.color || vertical != old.vertical;
}

/// Raya solo abajo. Con un grosor de 3 o más es doble, como en contabilidad.
class Underline extends OutlinedBorder {
  const Underline({super.side});

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.only(bottom: side.width);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRect(rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      Path()..addRect(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    final paint = Paint()..color = side.color;
    void rule(double up, double thick) => canvas.drawRect(
      Rect.fromLTWH(rect.left, rect.bottom - up - thick, rect.width, thick),
      paint,
    );
    if (side.width >= 3) {
      rule(0, 1);
      rule(2, 1);
    } else {
      rule(0, side.width);
    }
  }

  @override
  Underline copyWith({BorderSide? side}) => Underline(side: side ?? this.side);

  @override
  ShapeBorder scale(double t) => Underline(side: side.scale(t));
}

/// Doble raya bajo una cifra que cierra una cuenta.
class DoubleRule extends StatelessWidget {
  const DoubleRule({super.key, required this.child, this.color});

  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      shape: Underline(
        side: BorderSide(color: color ?? context.colors.onSurface, width: 3),
      ),
    ),
    child: Padding(padding: const EdgeInsets.only(bottom: 4), child: child),
  );
}

/// Elegir una entre pocas: palabras con una raya gruesa bajo la elegida.
class Segments<T> extends StatelessWidget {
  const Segments({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.ruled = true,
  });

  /// Sin raya bajo las no elegidas, cuando ya hay una debajo.
  final bool ruled;

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      for (final (option, label) in options)
        Expanded(
          child: Semantics(
            button: true,
            selected: option == value,
            inMutuallyExclusiveGroup: true,
            child: InkWell(
              onTap: option == value ? null : () => onChanged(option),
              child: AnimatedContainer(
                duration: motionOf(context),
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: option == value
                          ? context.colors.primary
                          : ruled
                          ? context.line
                          : Colors.transparent,
                      width: option == value ? 3 : 1,
                    ),
                  ),
                ),
                // En un teléfono angosto se achica en vez de partirse.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: option == value
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: option == value ? null : context.muted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Un bloque sólido con el doble filete: lo que va sobre las ondas y tiene que
/// leerse sin que se le transparenten.
class Framed extends StatelessWidget {
  const Framed({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(4),
    this.edge,
  });

  final Widget child;
  final EdgeInsets padding;

  /// Color del marco exterior, para señalar el foco.
  final Color? edge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      shape: Banknote(
        inner: edge ?? scheme.outline,
        side: BorderSide(color: edge ?? scheme.outline),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
