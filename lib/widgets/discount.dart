import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../util/format.dart';
import 'ledger.dart';

/// Un porciento sin ceros de más: 10, 2.5.
String percentText(double percent) =>
    percent.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

/// El descuento que se está escribiendo: uno de los de siempre u otro.
class DiscountInput {
  DiscountInput([double percent = 0])
    : choice = _usual.contains(percent) ? percent.toInt() : other,
      text = TextEditingController(
        text: _usual.contains(percent) ? '' : percentText(percent),
      );

  static const other = -1;
  static const _usual = [0, 5, 10];

  int choice;

  /// El porciento escrito a mano.
  final TextEditingController text;

  double get percent =>
      choice == other ? parseNumber(text.text) ?? 0 : choice.toDouble();

  /// Con «Otro» hace falta un porciento que deje algo por pagar.
  bool get isValid => choice != other || percent > 0 && percent < 100;

  void dispose() => text.dispose();
}

/// «¿Tuvo descuento?»: No, 5 %, 10 % u otro porciento.
class DiscountPicker extends StatelessWidget {
  const DiscountPicker({
    super.key,
    required this.input,
    required this.onChanged,
    this.title = '¿Tuvo descuento?',
    this.error,
  });

  final DiscountInput input;
  final VoidCallback onChanged;
  final String title;
  final String? error;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      Segments<int>(
        options: const [
          (0, 'No'),
          (5, '5 %'),
          (10, '10 %'),
          (DiscountInput.other, 'Otro'),
        ],
        value: input.choice,
        onChanged: (choice) {
          input.choice = choice;
          onChanged();
        },
      ),
      if (input.choice == DiscountInput.other)
        TextField(
          key: const Key('percent'),
          controller: input.text,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [amountInput],
          onChanged: (_) => onChanged(),
          decoration: InputDecoration(
            labelText: 'Porciento',
            suffixText: '%',
            errorText: error,
          ),
        ),
    ],
  );
}

/// Lo que de verdad sale de la billetera, bien grande.
class NetAmount extends StatelessWidget {
  const NetAmount(this.amount, {super.key});

  /// Ya escrito.
  final String amount;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(
        'Sale de tu cuenta',
        style: TextStyle(color: context.muted, fontWeight: FontWeight.w700),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            amount,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    ],
  );
}
