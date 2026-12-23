/// Pequeña calculadora para el teclado de montos: + − × con precedencia.
library;

const operators = ['+', '−', '×'];

String pressKey(String expression, String key) {
  final endsWithOperator =
      expression.isNotEmpty &&
      operators.contains(expression[expression.length - 1]);
  if (key == '⌫') {
    return expression.isEmpty
        ? ''
        : expression.substring(0, expression.length - 1);
  }
  if (operators.contains(key)) {
    if (expression.isEmpty) return '';
    final base = endsWithOperator || expression.endsWith('.')
        ? expression.substring(0, expression.length - 1)
        : expression;
    return '$base$key';
  }

  final current = expression.split(RegExp('[+−×]')).last;
  if (key == '.') {
    if (current.contains('.')) return expression;
    return current.isEmpty ? '${expression}0.' : '$expression.';
  }

  // Dígitos y "000".
  if (current.contains('.')) {
    final room = 2 - current.split('.')[1].length;
    if (room <= 0) return expression;
    return '$expression${key.length > room ? key.substring(0, room) : key}';
  }
  if (current == '0') {
    if (key == '0' || key == '000') return expression;
    return '${expression.substring(0, expression.length - 1)}$key';
  }
  if (current.isEmpty && key == '000') return expression;
  if (current.length + key.length > 11) return expression;
  return '$expression$key';
}

/// Resultado en centavos. Un operador al final se ignora.
int evaluate(String expression) {
  var e = expression;
  while (e.isNotEmpty && (operators.contains(e[e.length - 1]))) {
    e = e.substring(0, e.length - 1);
  }
  if (e.isEmpty) return 0;

  double total = 0;
  var sign = 1.0;
  var start = 0;
  for (var i = 0; i <= e.length; i++) {
    if (i == e.length || e[i] == '+' || e[i] == '−') {
      final product = e
          .substring(start, i)
          .split('×')
          .map((n) => double.tryParse(n) ?? 0)
          .reduce((a, b) => a * b);
      total += sign * product;
      if (i < e.length) sign = e[i] == '+' ? 1 : -1;
      start = i + 1;
    }
  }
  return (total * 100).round();
}

bool hasOperation(String expression) => operators.any(expression.contains);
