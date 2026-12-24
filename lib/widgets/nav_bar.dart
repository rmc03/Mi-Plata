import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';
import 'motion.dart';

/// Barra inferior: cuatro secciones y el botón de anotar en el centro.
class AppNavBar extends StatelessWidget {
  const AppNavBar({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.onAdd,
  });

  final int selected;
  final ValueChanged<int> onSelected;
  final VoidCallback onAdd;

  static const _items = [
    (AppIcons.house, 'Resumen'),
    (AppIcons.list, 'Movimientos'),
    (AppIcons.chartColumn, 'Informes'),
    (AppIcons.ellipsis, 'Más'),
  ];

  @override
  Widget build(BuildContext context) {
    Widget item(int i) {
      final (icon, label) = _items[i];
      final active = i == selected;
      final color = active ? context.colors.primary : context.muted;
      return Expanded(
        child: Semantics(
          button: true,
          selected: active,
          child: InkWell(
            onTap: () {
              Haptics.play(Haptic.select);
              onSelected(i);
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: color),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
                // La raya bajo la sección en la que estás.
                AnimatedContainer(
                  duration: motionOf(context),
                  margin: const EdgeInsets.only(top: 2),
                  width: active ? 28 : 0,
                  height: 3,
                  color: context.colors.primary,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: context.colors.surface,
      shape: Border(top: BorderSide(color: context.colors.outline)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: SizedBox(
            // Crece con el tamaño de letra del teléfono.
            height: 42 + MediaQuery.textScalerOf(context).scale(18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                item(0),
                item(1),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Center(
                    child: _Coin(
                      onPressed: () {
                        Haptics.play(Haptic.select);
                        onAdd();
                      },
                    ),
                  ),
                ),
                item(2),
                item(3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// El botón de anotar: una moneda, con su filete por dentro.
class _Coin extends StatelessWidget {
  const _Coin({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton.filled(
    tooltip: 'Anotar movimiento',
    onPressed: onPressed,
    padding: EdgeInsets.zero,
    style: IconButton.styleFrom(
      fixedSize: const Size(56, 56),
      shape: const CircleBorder(),
      backgroundColor: context.colors.primaryContainer,
      foregroundColor: context.colors.onPrimaryContainer,
    ),
    icon: Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: context.colors.onPrimaryContainer,
          width: 1.5,
        ),
      ),
      child: Icon(
        AppIcons.plus,
        size: 26,
        color: context.colors.onPrimaryContainer,
      ),
    ),
  );
}
