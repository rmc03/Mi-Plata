// Las acciones del Resumen, guardadas tras tres puntos.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../util/haptics.dart';
import 'ledger.dart';
import 'motion.dart';

class MenuAction {
  const MenuAction({
    required this.icon,
    required this.label,
    required this.detail,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;

  /// Para qué sirve, en pocas palabras.
  final String detail;
  final Color color;

  /// Null: todavía no se puede.
  final VoidCallback? onTap;
}

/// Los botones de la cabecera: más estrechos que los de siempre, para que la
/// fecha, el ojo y los tres puntos queden a la misma distancia.
final headerButton = IconButton.styleFrom(
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  fixedSize: const Size(36, 48),
  minimumSize: const Size(36, 48),
  padding: EdgeInsets.zero,
);

/// Tres puntos sin marco. Al tocarlos se acuestan y el menú crece desde ellos.
class ActionsMenuButton extends StatefulWidget {
  const ActionsMenuButton({super.key, required this.actions});

  final List<MenuAction> actions;

  @override
  State<ActionsMenuButton> createState() => _ActionsMenuButtonState();
}

class _ActionsMenuButtonState extends State<ActionsMenuButton> {
  var _open = false;

  Future<void> _show() async {
    Haptics.play(Haptic.select);
    FocusScope.of(context).unfocus();
    final navigator = Navigator.of(context);
    final box = context.findRenderObject()! as RenderBox;
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    final anchor = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    setState(() => _open = true);
    final picked = await navigator.push(
      _ActionsRoute(
        anchor: anchor,
        actions: widget.actions,
        duration: motionOf(context, const Duration(milliseconds: 320)),
      ),
    );
    if (mounted) setState(() => _open = false);
    if (picked == null) return;
    Haptics.play(Haptic.tap);
    picked.onTap?.call();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Más acciones',
    style: headerButton,
    onPressed: _show,
    icon: AnimatedRotation(
      turns: _open ? 0.25 : 0,
      duration: motionOf(context, const Duration(milliseconds: 260)),
      curve: Curves.easeOutBack,
      child: _Dots(_open ? context.colors.primary : context.colors.onSurface),
    ),
  );
}

class _Dots extends StatelessWidget {
  const _Dots(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 20,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 3,
      children: [
        for (var i = 0; i < 3; i++)
          Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
      ],
    ),
  );
}

class _ActionsRoute extends PopupRoute<MenuAction> {
  _ActionsRoute({
    required this.anchor,
    required this.actions,
    required this.duration,
  });

  final Rect anchor;
  final List<MenuAction> actions;
  final Duration duration;

  @override
  Color get barrierColor => const Color(0x73000000);

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => 'Cerrar menú';

  @override
  Duration get transitionDuration => duration;

  @override
  Duration get reverseTransitionDuration =>
      duration == Duration.zero ? duration : const Duration(milliseconds: 160);

  @override
  Widget buildPage(BuildContext context, Animation<double> animation, _) {
    final screen = MediaQuery.sizeOf(context);
    final safe = MediaQuery.viewPaddingOf(context);
    final top = anchor.bottom;
    final scheme = context.colors;
    final grow = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return Stack(
      children: [
        Positioned(
          top: top,
          right: max(12, screen.width - anchor.right),
          width: min(262, screen.width - 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: screen.height - safe.bottom - top - 12,
            ),
            child: FadeTransition(
              opacity: grow,
              child: ScaleTransition(
                alignment: Alignment.topRight,
                scale: grow.drive(Tween(begin: 0.82, end: 1)),
                child: Material(
                  color: scheme.surfaceContainerLow,
                  elevation: 12,
                  shadowColor: Colors.black,
                  shape: Banknote(
                    inner: scheme.outline,
                    side: BorderSide(color: scheme.outline),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(7),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, action) in actions.indexed)
                          _entering(animation, i, _row(context, i, action)),
                      ],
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

  /// Cada renglón entra un poco después que el de arriba.
  Widget _entering(Animation<double> animation, int place, Widget row) {
    final start = min(0.15 + place * 0.12, 0.55);
    final turn = animation.drive(
      CurveTween(curve: Interval(start, start + 0.45, curve: Curves.easeOut)),
    );
    // Al cerrar se va todo junto, sin deshilacharse.
    return AnimatedBuilder(
      animation: animation,
      child: row,
      builder: (context, child) {
        final value = animation.status == AnimationStatus.reverse
            ? 1.0
            : turn.value;
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(14 * (1 - value), 0),
            child: child,
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, int place, MenuAction action) {
    final enabled = action.onTap != null;
    return CustomPaint(
      foregroundPainter: place == 0 ? null : CutLine(context.line),
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: InkWell(
          borderRadius: BorderRadius.circular(4),
          onTap: enabled ? () => Navigator.pop(context, action) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                spacing: 14,
                children: [
                  Icon(action.icon, size: 20, color: action.color),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          action.label,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          action.detail,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: context.muted,
                          ),
                        ),
                      ],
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
