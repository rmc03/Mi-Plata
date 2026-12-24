import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';

/// Teclado numérico con sumas, restas y multiplicación.
class Keypad extends StatelessWidget {
  const Keypad({super.key, required this.onKey, required this.onClear});

  final ValueChanged<String> onKey;
  final VoidCallback onClear;

  static const _rows = [
    ['7', '8', '9', '⌫'],
    ['4', '5', '6', '×'],
    ['1', '2', '3', '−'],
    ['.', '0', '000', '+'],
  ];

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final row in _rows)
        Row(
          children: [
            for (final key in row)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: Material(
                    color: RegExp(r'^[\d.]').hasMatch(key)
                        ? context.colors.surfaceContainerLow
                        : context.colors.surfaceContainerHighest,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: context.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        Haptics.play(Haptic.tap);
                        onKey(key);
                      },
                      onLongPress: key == '⌫'
                          ? () {
                              Haptics.play(Haptic.tap);
                              onClear();
                            }
                          : null,
                      child: SizedBox(
                        height: 44,
                        child: Center(
                          child: key == '⌫'
                              ? const Icon(
                                  AppIcons.delete,
                                  semanticLabel: 'Borrar',
                                )
                              : Text(
                                  key,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
    ],
  );
}
