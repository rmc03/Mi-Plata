// La tasa en el Resumen, sin ocupar sitio.
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/format.dart';
import '../util/haptics.dart';
import 'common.dart';
import 'motion.dart';
import 'rate_change.dart';

const _openTime = Duration(milliseconds: 450);
const _closeTime = Duration(milliseconds: 300);

/// Debajo del total: cuánto es eso en otra moneda y, al desplegar, todas las
/// tasas.
class RateLine extends StatelessWidget {
  const RateLine({
    super.key,
    required this.total,
    required this.currency,
    required this.onSeeAll,
  });

  /// El total que se está viendo, en centavos de [currency].
  final int total;
  final String currency;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    // El saldo siempre tiene tasa: solo se enseña a quien lo usa.
    final saldo = store.accounts.any((a) => a.currency == 'Saldo');
    final known = [
      for (final c in Currency.all.skip(1))
        if (store.rateOf(c.code) != null && (c.code != 'Saldo' || saldo))
          c.code,
    ];
    // Primero las que pone elTOQUE.
    final rated = [
      ...known.where(store.isAutoRate),
      ...known.where((c) => !store.isAutoRate(c)),
    ];
    // Solo se marca que subió o bajó lo que pone elTOQUE.
    double? change(String c) =>
        store.isAutoRate(c) ? store.data.feed!.changeOf(c) : null;
    final open = store.settings.ratesOpen && rated.isNotEmpty;
    // El total no se traduce a saldo: no se piensa el dinero en él.
    final units = [...rated.where((c) => c != 'Saldo')];

    var text = '';
    String? rateFor;
    VoidCallback? onTap;
    String? tooltip;
    Color color = context.muted;
    var edits = false;
    if (currency == 'CUP') {
      if (units.isNotEmpty) {
        // Un toque pasa a la siguiente moneda, y la app se acuerda.
        final unit = units.contains(store.settings.displayCurrency)
            ? store.settings.displayCurrency
            : units.first;
        final next = units[(units.indexOf(unit) + 1) % units.length];
        rateFor = unit;
        text = money(store.convert(total, 'CUP', unit)!, unit);
        if (units.length > 1) {
          tooltip = 'Ver en otra moneda';
          onTap = () {
            Haptics.play(Haptic.select);
            store.updateSettings((s) => s.displayCurrency = next);
          };
        }
      }
    } else if (store.rateOf(currency) != null) {
      rateFor = currency;
      text = money(store.convert(total, currency, 'CUP')!, 'CUP');
      // La que pones tú se cambia aquí mismo.
      if (!store.isAutoRate(currency)) {
        edits = true;
        tooltip = 'Cambiar la tasa';
        onTap = () => editRate(context, currency);
      }
    } else {
      text = 'Sin tasa: no entra en el total';
      color = context.warningColor;
      onTap = onSeeAll;
    }
    if (rateFor != null) {
      text =
          '≈ ${shown(context, text)} · a ${rateText(store.rateOf(rateFor)!)}';
    }
    final moved = rateFor == null ? null : change(rateFor);

    Widget line = FadeThrough(
      alignment: Alignment.centerLeft,
      from: const Offset(0, 0.4),
      child: Row(
        // Cambia al cambiar de moneda, no de cifra.
        key: ValueKey((currency, rateFor)),
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (edits)
            Padding(
              padding: const EdgeInsets.only(left: 3),
              child: Icon(AppIcons.pencil, size: 13, color: context.muted),
            ),
          if (moved != null && moved != 0)
            Semantics(
              label: moved > 0 ? 'subió' : 'bajó',
              child: RateArrow(moved, size: 13),
            ),
        ],
      ),
    );
    line = InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Align(
          alignment: Alignment.centerLeft,
          heightFactor: 1,
          child: line,
        ),
      ),
    );
    if (tooltip != null) line = Tooltip(message: tooltip, child: line);

    final toggle = rated.isEmpty
        ? TextButton(onPressed: onSeeAll, child: const Text('Definir tasas'))
        : Tooltip(
            message: open ? 'Ocultar las tasas' : 'Ver las tasas',
            child: TextButton(
              onPressed: () {
                Haptics.play(Haptic.select);
                store.updateSettings((s) => s.ratesOpen = !s.ratesOpen);
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  const Text('Tasas'),
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: motionOf(context, open ? _openTime : _closeTime),
                    curve: Curves.easeOutCubic,
                    child: const Icon(AppIcons.chevronDown, size: 16),
                  ),
                ],
              ),
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Align(alignment: Alignment.centerLeft, child: line),
            ),
            toggle,
          ],
        ),
        _Unfold(
          open: open,
          builder: (context, step) => _AllRates(
            codes: rated,
            change: change,
            step: step,
            onSeeAll: onSeeAll,
          ),
        ),
      ],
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
