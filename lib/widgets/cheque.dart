/// El modal de la app: un cheque, con el doble marco de un billete, líneas finas
/// arriba y una línea de corte antes de los botones.
library;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'ledger.dart';
import 'motion.dart';

class ChequeDialog extends StatelessWidget {
  const ChequeDialog({
    super.key,
    required this.label,
    required this.body,
    required this.actions,
    this.stamp,
    this.stampColor,
  });

  /// Qué clase de cheque es, arriba a la izquierda.
  final String label;

  /// El sello de arriba a la derecha y su tinta.
  final String? stamp;
  final Color? stampColor;

  final Widget body;
  final Widget actions;

  @override
  Widget build(BuildContext context) {
    final ink = stampColor ?? context.colors.primary;
    // Sube y se asienta al abrirse; el fundido lo pone el propio diálogo.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: motionOf(context, const Duration(milliseconds: 320)),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Transform.translate(
        offset: Offset(0, 14 * (1 - t)),
        child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
      ),
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
        clipBehavior: Clip.antiAlias,
        shape: Banknote(
          inner: context.line,
          side: BorderSide(color: context.colors.outline),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: CustomPaint(
            painter: fineLines(
              context.colors.onSurface.withValues(alpha: 0.16),
              height: 92,
            ),
            // Con poco sitio se desplaza lo de arriba; los botones se quedan.
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          spacing: 12,
                          children: [
                            Expanded(
                              child: Text(
                                label.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.8,
                                  color: context.muted,
                                ),
                              ),
                            ),
                            if (stamp case final stamp?) _Stamp(stamp, ink),
                          ],
                        ),
                        const SizedBox(height: 20),
                        body,
                      ],
                    ),
                  ),
                ),
                CustomPaint(
                  painter: CutLine(context.colors.outline),
                  child: const SizedBox(height: 1),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: actions,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp(this.text, this.ink);

  final String text;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 150),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: ShapeDecoration(
      shape: Banknote(
        inner: ink,
        radius: 4,
        side: BorderSide(color: ink),
      ),
    ),
    child: Text(
      text.toUpperCase(),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
        color: ink,
      ),
    ),
  );
}

/// La doble raya bajo la cifra de un cheque, que se traza al abrirlo.
class ChequeRule extends StatelessWidget {
  const ChequeRule({super.key});

  @override
  Widget build(BuildContext context) {
    final line = SizedBox(
      height: 1,
      width: double.infinity,
      child: ColoredBox(color: context.colors.onSurface),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: motionOf(context, const Duration(milliseconds: 560)),
      curve: const Interval(0.3, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) =>
          FractionallySizedBox(widthFactor: 0.82 * t, child: child),
      child: Column(spacing: 2, children: [line, line]),
    );
  }
}
