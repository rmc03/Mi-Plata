import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../theme.dart';
import 'motion.dart';

/// El icono de la app, del color del tema. Los trazos son los de
/// design/icono.svg.
class AppLogo extends StatelessWidget {
  const AppLogo(this.size, {super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context.watch<Store>().settings.palette);
    Widget colored(Color end, Widget Function(Color color) build) =>
        TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: end),
          duration: motionOf(context),
          builder: (context, color, _) => build(color ?? end),
        );
    return colored(
      palette.icon,
      (background) => colored(
        palette.iconAccent,
        (accent) => CustomPaint(
          size: Size.square(size),
          painter: _Logo(background, accent),
        ),
      ),
    );
  }
}

class _Logo extends CustomPainter {
  const _Logo(this.background, this.accent);

  final Color background, accent;

  static const _paper = Color(0xFFF5F3EC);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 108);
    canvas.drawRRect(
      RRect.fromLTRBR(3, 3, 105, 105, const Radius.circular(24)),
      Paint()..color = background,
    );
    canvas.translate(1.5, -1);
    Paint stroke(Color color, [double width = 9]) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // La M, el palo de la P y su barriga, que es una moneda.
    canvas.drawPath(
      Path()
        ..moveTo(22, 76)
        ..lineTo(22, 34)
        ..lineTo(38, 55)
        ..lineTo(54, 34),
      stroke(_paper),
    );
    canvas.drawLine(const Offset(54, 34), const Offset(54, 76), stroke(accent));
    canvas.drawCircle(const Offset(69, 48), 18.5, Paint()..color = accent);
    canvas.drawPath(
      Path()
        ..moveTo(73.2, 43.3)
        ..cubicTo(70.1, 40.1, 63.8, 41.7, 64.3, 45.4)
        ..cubicTo(64.8, 48.5, 73.7, 47.5, 73.7, 51.2)
        ..cubicTo(73.7, 55.4, 66.4, 55.9, 64.3, 52.7)
        ..moveTo(69, 38.5)
        ..lineTo(69, 41.7)
        ..moveTo(69, 54.3)
        ..lineTo(69, 57.5),
      stroke(background, 3.3),
    );
  }

  @override
  bool shouldRepaint(_Logo old) =>
      background != old.background || accent != old.accent;
}
