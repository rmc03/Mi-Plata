// Todo el movimiento de la app, para que se sienta igual en todas partes.
import 'package:material_ui/material_ui.dart';

import 'ledger.dart';

const motionFast = Duration(milliseconds: 220);
const motionSlow = Duration(milliseconds: 650);

/// Cuánto dura algo, o nada si el teléfono pide no animar.
Duration motionOf(BuildContext context, [Duration duration = motionFast]) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false
    ? Duration.zero
    : duration;

/// Las pantallas entran deslizándose; las de anotar, desde abajo.
class SlideFadeTransitions extends PageTransitionsBuilder {
  const SlideFadeTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curve = CurveTween(curve: Curves.easeOutCubic);
    return SlideTransition(
      // La de atrás se aparta un poco.
      position: secondaryAnimation.drive(
        Tween(
          begin: Offset.zero,
          end: route.fullscreenDialog ? Offset.zero : const Offset(-0.06, 0),
        ).chain(curve),
      ),
      child: SlideTransition(
        position: animation.drive(
          Tween(
            begin: route.fullscreenDialog
                ? const Offset(0, 0.10)
                : const Offset(0.16, 0),
            end: Offset.zero,
          ).chain(curve),
        ),
        child: FadeTransition(
          opacity: animation.drive(curve),
          child: Paper(child: child),
        ),
      ),
    );
  }
}

/// Aparece y desaparece abriendo o cerrando su hueco.
class Reveal extends StatelessWidget {
  const Reveal({
    super.key,
    required this.visible,
    required this.child,
    this.duration = motionFast,
  });

  final bool visible;
  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: motionOf(context, duration),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    transitionBuilder: (child, animation) => SizeTransition(
      sizeFactor: animation,
      alignment: Alignment.topCenter,
      child: FadeTransition(opacity: animation, child: child),
    ),
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      children: [...previous, ?current],
    ),
    // Sin claves distintas, el cambio no se animaría: serían la misma caja.
    child: visible
        ? SizedBox(
            key: const ValueKey(true),
            width: double.infinity,
            child: child,
          )
        : const SizedBox(key: ValueKey(false), width: double.infinity),
  );
}

/// Cambia una cosa por otra sin que se monten: la vieja termina de irse antes
/// de que asome la nueva. La nueva necesita su propia clave.
class FadeThrough extends StatelessWidget {
  const FadeThrough({
    super.key,
    required this.child,
    this.alignment = Alignment.center,
    this.from = Offset.zero,
    this.layoutBuilder,
  });

  final Widget child;
  final AlignmentGeometry alignment;

  /// Desde dónde entra la nueva, en fracciones de su tamaño.
  final Offset from;
  final AnimatedSwitcherLayoutBuilder? layoutBuilder;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: motionOf(context, const Duration(milliseconds: 280)),
    switchInCurve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
    // Se recorre al revés: se apaga en el primer tercio.
    switchOutCurve: const Interval(0.65, 1),
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: from == Offset.zero
          ? child
          : SlideTransition(
              position: animation.drive(Tween(begin: from, end: Offset.zero)),
              child: child,
            ),
    ),
    layoutBuilder:
        layoutBuilder ??
        (current, previous) =>
            Stack(alignment: alignment, children: [...previous, ?current]),
    child: child,
  );
}

/// Una lista que se pliega y se despliega: abre su hueco y las filas entran una
/// detrás de otra. Plegada no construye nada.
class Fold extends StatefulWidget {
  const Fold({super.key, required this.open, required this.children});

  final bool open;
  final List<Widget> children;

  @override
  State<Fold> createState() => _FoldState();
}

class _FoldState extends State<Fold> with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    value: widget.open ? 1 : 0,
  );

  @override
  void didUpdateWidget(Fold old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    _animation
      ..duration = motionOf(context, const Duration(milliseconds: 520))
      ..reverseDuration = motionOf(context, const Duration(milliseconds: 320));
    widget.open ? _animation.forward() : _animation.reverse();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  Widget _entering(int place, Widget child) {
    final start = place < 6 ? place * 0.07 : 0.42;
    final turn = _animation.drive(
      CurveTween(curve: Interval(start, start + 0.55, curve: Curves.easeOut)),
    );
    return FadeTransition(
      key: child.key,
      opacity: turn,
      child: SlideTransition(
        position: turn.drive(
          Tween(begin: const Offset(0.08, 0), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _animation,
    builder: (context, _) => _animation.isDismissed
        ? const SizedBox(width: double.infinity)
        : SizeTransition(
            alignment: Alignment.topCenter,
            sizeFactor: _animation.drive(
              CurveTween(curve: Curves.easeInOutCubicEmphasized),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, child) in widget.children.indexed)
                  _entering(i, child),
              ],
            ),
          ),
  );
}

/// Crece o se encoge con suavidad cuando cambia lo de dentro.
class Resize extends StatelessWidget {
  const Resize({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: motionOf(context),
    curve: Curves.easeOutCubic,
    alignment: Alignment.topCenter,
    child: child,
  );
}

/// Cuántas veces se ha entrado en la sección: las cifras vuelven a contar.
class ScreenEntry extends InheritedWidget {
  const ScreenEntry({super.key, required this.count, required super.child});

  final int count;

  static int of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ScreenEntry>()?.count ?? 0;

  @override
  bool updateShouldNotify(ScreenEntry old) => count != old.count;
}

/// Las secciones de la barra, vivas todas y con entrada animada.
class TabStack extends StatefulWidget {
  const TabStack({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  State<TabStack> createState() => _TabStackState();
}

class _TabStackState extends State<TabStack>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: motionFast,
    value: 1,
  );
  late final _entries = List.filled(widget.children.length, 0);
  var _from = 1.0;

  @override
  void didUpdateWidget(TabStack old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    _entries[widget.index]++;
    // Entra por el lado hacia el que se va.
    _from = widget.index > old.index ? 1 : -1;
    _animation.duration = motionOf(context);
    _animation.forward(from: 0);
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = _animation.drive(CurveTween(curve: Curves.easeOutCubic));
    final slide = curve.drive(
      Tween(begin: Offset(0.06 * _from, 0), end: Offset.zero),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final (i, child) in widget.children.indexed)
          Offstage(
            offstage: i != widget.index,
            child: TickerMode(
              enabled: i == widget.index,
              child: FadeTransition(
                opacity: i == widget.index ? curve : kAlwaysCompleteAnimation,
                child: SlideTransition(
                  position: i == widget.index
                      ? slide
                      : const AlwaysStoppedAnimation(Offset.zero),
                  child: ScreenEntry(count: _entries[i], child: child),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Una cifra que cuenta desde cero al aparecer y sube o baja al cambiar.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, required this.builder});

  /// En centavos.
  final int value;
  final Widget Function(BuildContext context, int value) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(ScreenEntry.of(context)),
    tween: Tween(begin: 0, end: value.toDouble()),
    duration: motionOf(context, motionSlow),
    curve: Curves.easeOutCubic,
    builder: (context, v, _) {
      // Sin céntimos que parpadeen si la cifra final no los tiene.
      final shown = v == value
          ? value
          : value % 100 == 0
          ? (v / 100).round() * 100
          : v.round();
      return builder(context, shown);
    },
  );
}
