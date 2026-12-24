// El estilo "libro de cuentas": rayas en vez de cajas, subrayados en vez de
// botones rellenos, y arriba las líneas finas del papel de un cheque.
import 'dart:math' show cos, pi, sin;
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

/// Haces de líneas que se cruzan y se apagan hacia abajo.
class _Lines extends CustomPainter {
  const _Lines(this.color);

  final Color color;

  static const height = 330.0;

  @override
  void paint(Canvas canvas, Size size) {
    final clear = color.withValues(alpha: 0);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..shader = ui.Gradient.linear(
        Offset.zero,
        const Offset(0, height),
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
  bool shouldRepaint(_Lines old) => color != old.color;
}

/// Las rosetas entrelazadas de un billete, como en la web: una grande con el
/// centro a la altura [top] y otra que asoma por la esquina de abajo. Se quedan
/// quietas mientras el contenido pasa por encima.
class Guilloche extends StatelessWidget {
  const Guilloche({super.key, required this.top, required this.child});

  final double top;
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.colors.surface,
    child: CustomPaint(
      painter: _Rosettes(
        context.colors.onSurface.withValues(
          alpha: context.isDark ? 0.19 : 0.17,
        ),
        top,
      ),
      // Aparte, para que al desplazar no se vuelvan a dibujar las rosetas.
      child: RepaintBoundary(child: child),
    ),
  );
}

class _Rosettes extends CustomPainter {
  const _Rosettes(this.color, this.top);

  final Color color;
  final double top;

  /// Radio, ondulación, picos y cuántas veces se repite cada anillo.
  static const _rings = [
    (210.0, 22.0, 12, 9),
    (150.0, 27.0, 9, 8),
    (96.0, 19.0, 7, 7),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    _rosette(canvas, Offset(size.width / 2, top), 1, color);
    _rosette(
      canvas,
      Offset(size.width, size.height),
      0.85,
      color.withValues(alpha: color.a * 0.7),
    );
  }

  void _rosette(Canvas canvas, Offset center, double scale, Color color) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      // Se apaga hacia fuera.
      ..shader = ui.Gradient.radial(
        center,
        250 * scale,
        [color, color, color.withValues(alpha: 0)],
        [0, 0.4, 1],
      );
    for (final (radius, depth, waves, copies) in _rings) {
      for (var i = 0; i < copies; i++) {
        final path = Path();
        for (var step = 0; step <= 180; step++) {
          final angle = 2 * pi * step / 180;
          final r =
              (radius + depth * sin(waves * angle + 2 * pi * i / copies)) *
              scale;
          final point = center + Offset(cos(angle), sin(angle)) * r;
          step == 0
              ? path.moveTo(point.dx, point.dy)
              : path.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Rosettes old) => color != old.color || top != old.top;
}

/// El borde de un billete: un marco y, un poco más adentro, un filete.
class Banknote extends OutlinedBorder {
  const Banknote({required this.inner, super.side});

  final Color inner;

  static const _radius = 6.0;

  RRect _frame(Rect rect, double inset) => RRect.fromRectAndRadius(
    rect.deflate(inset),
    Radius.circular(_radius - inset * 0.8),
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
      Banknote(inner: inner, side: side ?? this.side);

  @override
  ShapeBorder scale(double t) => Banknote(inner: inner, side: side.scale(t));

  @override
  bool operator ==(Object other) =>
      other is Banknote && other.inner == inner && other.side == side;

  @override
  int get hashCode => Object.hash(inner, side);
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
