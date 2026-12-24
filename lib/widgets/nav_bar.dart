import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';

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
            borderRadius: BorderRadius.circular(10),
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
              ],
            ),
          ),
        ),
      );
    }

    return Material(
      color: context.colors.surfaceContainerLow,
      shape: Border(top: BorderSide(color: context.line)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: SizedBox(
            // Crece con el tamaño de letra del teléfono.
            height: 38 + MediaQuery.textScalerOf(context).scale(18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                item(0),
                item(1),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Center(
                    child: IconButton.filled(
                      tooltip: 'Anotar movimiento',
                      onPressed: () {
                        Haptics.play(Haptic.select);
                        onAdd();
                      },
                      style: IconButton.styleFrom(
                        fixedSize: const Size(52, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: Icon(
                        AppIcons.plus,
                        size: 26,
                        color: context.colors.onPrimary,
                      ),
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
