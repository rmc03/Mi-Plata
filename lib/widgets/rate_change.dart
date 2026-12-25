import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../util/app_icons.dart';
import '../util/format.dart';

/// Hacia arriba a la derecha si subió; girada, si bajó. Es un icono porque la
/// letra de la app no trae flechas de texto.
class RateArrow extends StatelessWidget {
  const RateArrow(this.change, {super.key, this.size = 16});

  final double change;
  final double size;

  @override
  Widget build(BuildContext context) => RotatedBox(
    quarterTurns: change > 0 ? 0 : 1,
    child: Icon(
      AppIcons.arrowUpRight,
      size: size,
      color: change > 0 ? context.warningColor : context.downColor,
    ),
  );
}

/// Cuánto se movió una tasa: flecha y cifra, para no depender solo del color.
class RateChange extends StatelessWidget {
  const RateChange(this.change, {super.key, this.short = false});

  /// Null si no se sabe a cuánto estaba ayer.
  final double? change;

  /// Para donde no cabe «igual».
  final bool short;

  @override
  Widget build(BuildContext context) {
    final c = change;
    final (text, label, color) = switch (c) {
      null => ('—', 'sin dato de ayer', context.muted),
      0 => (short ? '=' : '= igual', 'igual que ayer', context.muted),
      > 0 => (rateText(c), 'subió ${rateText(c)}', context.warningColor),
      _ => (rateText(-c), 'bajó ${rateText(-c)}', context.downColor),
    };
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          if (c != null && c != 0) RateArrow(c),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
