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
        context.colors.primary.withValues(alpha: context.isDark ? 0.17 : 0.13),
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
        side: BorderSide(color: color ?? context.colors.primary, width: 3),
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
  });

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
                          : context.line,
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
