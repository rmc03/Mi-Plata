import 'package:material_ui/material_ui.dart';

import '../theme.dart';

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
                        : context.colors.primary.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => onKey(key),
                      onLongPress: key == '⌫' ? onClear : null,
                      child: SizedBox(
                        height: 46,
                        child: Center(
                          child: key == '⌫'
                              ? const Icon(
                                  Icons.backspace_outlined,
                                  semanticLabel: 'Borrar',
                                )
                              : Text(
                                  key,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w700,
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
