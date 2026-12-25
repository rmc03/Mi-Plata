// La tasa en el Resumen, sin ocupar sitio.
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/format.dart';
import 'motion.dart';
import 'rate_change.dart';

const _openTime = Duration(milliseconds: 450);
const _closeTime = Duration(milliseconds: 300);

/// Las monedas bajo el dinero total: al tocar una, el total pasa a ella y al
/// lado dice a cómo está. La flecha del final despliega todas las tasas.
class RateStrip extends StatelessWidget {
  const RateStrip({
    super.key,
    required this.codes,
    required this.selected,
    required this.onSeeAll,
  });

  /// CUP y las que tienen tasa, en el orden en que salen.
  final List<String> codes;
  final String selected;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final open = store.settings.ratesOpen;
    // Solo se marca que subió o bajó lo que pone elTOQUE.
    double? change(String c) =>
        store.isAutoRate(c) ? store.data.feed!.changeOf(c) : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final c in codes)
                      _CurrencyTab(
                        key: ValueKey(c),
                        code: c,
                        rate: c == 'CUP' ? null : store.rateOf(c),
                        change: change(c),
                        selected: c == selected,
                        onTap: () =>
                            store.updateSettings((s) => s.displayCurrency = c),
                      ),
                  ],
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: context.line)),
              ),
              child: IconButton(
                tooltip: open ? 'Ocultar las tasas' : 'Ver las tasas',
                onPressed: () =>
                    store.updateSettings((s) => s.ratesOpen = !s.ratesOpen),
                icon: AnimatedRotation(
                  turns: open ? 0.5 : 0,
                  duration: motionOf(context, open ? _openTime : _closeTime),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    AppIcons.chevronDown,
                    size: 20,
                    color: context.colors.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
        _Unfold(
          open: open,
          builder: (context, step) => _AllRates(
            codes: codes.where((c) => c != 'CUP').toList(),
            change: change,
            step: step,
            onSeeAll: onSeeAll,
          ),
        ),
      ],
    );
  }
}

class _CurrencyTab extends StatefulWidget {
  const _CurrencyTab({
    super.key,
    required this.code,
    required this.rate,
    required this.change,
    required this.selected,
    required this.onTap,
  });

  final String code;

  /// A cuánto está en CUP; null en el propio CUP.
  final double? rate;
  final double? change;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_CurrencyTab> createState() => _CurrencyTabState();
}

class _CurrencyTabState extends State<_CurrencyTab>
    with SingleTickerProviderStateMixin {
  /// Abre el hueco de la tasa al lado del código.
  late final _rate = AnimationController(
    vsync: this,
    duration: motionFast,
    value: widget.selected ? 1 : 0,
  );

  @override
  void initState() {
    super.initState();
    if (widget.selected) _bringIntoView();
  }

  @override
  void didUpdateWidget(_CurrencyTab old) {
    super.didUpdateWidget(old);
    if (old.selected == widget.selected) return;
    _rate.duration = motionOf(context);
    if (widget.selected) {
      _rate.forward().then((_) => _bringIntoView());
    } else {
      _rate.reverse();
    }
  }

  /// Que la elegida quede entera a la vista, con su tasa.
  void _bringIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Solo se mueve la fila, no la pantalla.
      final row = Scrollable.maybeOf(context, axis: Axis.horizontal)?.position;
      final box = context.findRenderObject();
      if (row == null || box == null) return;
      for (final policy in [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        row.ensureVisible(
          box,
          alignmentPolicy: policy,
          duration: motionOf(context),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _rate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.selected;
    final rate = widget.rate;
    final change = widget.change;
    final curve = _rate.drive(CurveTween(curve: Curves.easeOutCubic));
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: motionOf(context),
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          padding: const EdgeInsets.fromLTRB(8, 3, 8, 0),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: on ? context.colors.primary : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                widget.code,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: on ? context.colors.onSurface : context.muted,
                ),
              ),
              if (rate != null)
                AnimatedBuilder(
                  animation: _rate,
                  builder: (context, child) => _rate.isDismissed
                      ? const SizedBox.shrink()
                      : SizeTransition(
                          axis: Axis.horizontal,
                          alignment: Alignment.centerLeft,
                          sizeFactor: curve,
                          child: FadeTransition(opacity: curve, child: child),
                        ),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text(
                      '${rateText(rate)} CUP',
                      style: TextStyle(fontSize: 12, color: context.muted),
                    ),
                  ),
                ),
              if (change != null && change != 0)
                Padding(
                  padding: const EdgeInsets.only(left: 3),
                  child: Semantics(
                    label: change > 0 ? 'subió' : 'bajó',
                    child: RateArrow(change, size: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Se despliega hacia abajo y lo de dentro va entrando fila por fila; al
/// cerrarse, se recoge en orden inverso.
class _Unfold extends StatefulWidget {
  const _Unfold({required this.open, required this.builder});

  final bool open;

  /// [step] envuelve la fila que va en ese puesto para que entre a su turno.
  final Widget Function(
    BuildContext context,
    Widget Function(int place, Widget row) step,
  )
  builder;

  @override
  State<_Unfold> createState() => _UnfoldState();
}

class _UnfoldState extends State<_Unfold> with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    value: widget.open ? 1 : 0,
  );

  @override
  void didUpdateWidget(_Unfold old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    _animation
      ..duration = motionOf(context, _openTime)
      ..reverseDuration = motionOf(context, _closeTime);
    widget.open ? _animation.forward() : _animation.reverse();
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  Widget _step(int place, Widget row) {
    final start = min(0.15 + place * 0.1, 0.55);
    final turn = _animation.drive(
      CurveTween(curve: Interval(start, start + 0.45, curve: Curves.easeOut)),
    );
    return FadeTransition(
      opacity: turn,
      child: SlideTransition(
        position: turn.drive(
          Tween(begin: const Offset(0, -0.35), end: Offset.zero),
        ),
        child: row,
      ),
    );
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
            child: widget.builder(context, _step),
          ),
  );
}

/// Todas las tasas, en dos columnas si caben.
class _AllRates extends StatelessWidget {
  const _AllRates({
    required this.codes,
    required this.change,
    required this.step,
    required this.onSeeAll,
  });

  final List<String> codes;
  final double? Function(String code) change;
  final Widget Function(int place, Widget row) step;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final feed = store.data.feed;
    final scaler = MediaQuery.textScalerOf(context);
    final muted = TextStyle(color: context.muted, fontSize: 12);

    Widget cell(String code) {
      final moved = change(code);
      return Container(
        constraints: const BoxConstraints(minHeight: 40),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.line)),
        ),
        child: Row(
          spacing: 6,
          children: [
            SizedBox(
              width: scaler.scale(52),
              child: Text(
                code,
                maxLines: 1,
                style: TextStyle(
                  color: context.muted,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  rateText(store.rateOf(code)!),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (moved != null) RateChange(moved, short: true),
          ],
        ),
      );
    }

    final when = feed != null && codes.any(store.isAutoRate)
        ? ' · elTOQUE, '
              '${dayLabel(feed.takenAt, store.now()).toLowerCase()} '
              '${TimeOfDay.fromDateTime(feed.takenAt).format(context)}'
        : '';

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 0),
          child: LayoutBuilder(
            builder: (context, box) {
              // Con la letra grande, una sola columna.
              final columns = box.maxWidth / scaler.scale(1) >= 280 ? 2 : 1;
              final rows = (codes.length / columns).ceil();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var r = 0; r < rows; r++)
                    step(
                      r,
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Row(
                          spacing: 20,
                          children: [
                            for (var c = 0; c < columns; c++)
                              Expanded(
                                child: r * columns + c < codes.length
                                    ? cell(codes[r * columns + c])
                                    : const SizedBox.shrink(),
                              ),
                          ],
                        ),
                      ),
                    ),
                  step(
                    rows,
                    Row(
                      children: [
                        Expanded(child: Text('En CUP$when', style: muted)),
                        TextButton(
                          onPressed: onSeeAll,
                          child: const Text('Ver todas'),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
