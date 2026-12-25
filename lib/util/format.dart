import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

String _group(String digits) {
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) b.write(',');
    b.write(digits[i]);
  }
  return b.toString();
}

/// 123456789 centavos → "1,234,567.89". Sin decimales si son cero.
String number(int cents) {
  final negative = cents < 0;
  final abs = cents.abs();
  final whole = _group('${abs ~/ 100}');
  final rest = abs % 100;
  final text = rest == 0 ? whole : '$whole.${rest.toString().padLeft(2, '0')}';
  return negative ? '−$text' : text;
}

String money(int cents, String currency) => '${number(cents)} $currency';

/// Versión corta para gráficos: 12.5k, 1.2M.
String compact(int cents) {
  final v = cents / 100;
  String trim(double d) =>
      d.toStringAsFixed(d.abs() < 10 ? 1 : 0).replaceAll(RegExp(r'\.0$'), '');
  if (v.abs() >= 1000000) return '${trim(v / 1000000)}M';
  if (v.abs() >= 1000) return '${trim(v / 1000)}k';
  return trim(v);
}

String rateText(double v) {
  final fixed = v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2);
  final parts = fixed.split('.');
  return parts.length == 1
      ? _group(parts[0])
      : '${_group(parts[0])}.${parts[1]}';
}

/// Entiende "1500", "1,500", "1.500", "1,500.50", "1.500,50" y "12,5".
double? parseNumber(String input) {
  var s = input.replaceAll(RegExp(r'[\s\u00A0]'), '');
  if (s.isEmpty || !RegExp(r'^\d*([.,]\d*)*$').hasMatch(s)) return null;
  final lastComma = s.lastIndexOf(',');
  final lastDot = s.lastIndexOf('.');
  final last = lastComma > lastDot ? lastComma : lastDot;
  if (last >= 0) {
    final separator = s[last];
    final decimals = s.length - last - 1;
    final mixed = lastComma >= 0 && lastDot >= 0;
    final repeated = separator.allMatches(s).length > 1;
    // Un único separador seguido de tres cifras es de miles.
    final isDecimal =
        !repeated && (mixed || decimals != 3 || s.startsWith('0'));
    final whole = s.substring(0, last).replaceAll(RegExp(r'[.,]'), '');
    s = isDecimal
        ? '$whole.${s.substring(last + 1)}'
        : '$whole${s.substring(last + 1)}';
  }
  return double.tryParse(s);
}

/// Límite para que los centavos sigan siendo exactos.
const maxCents = 100000000000000;

int? parseCents(String input) {
  final v = parseNumber(input);
  if (v == null || v * 100 > maxCents) return null;
  return (v * 100).round();
}

final amountInput = FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'));

String capitalize(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String monthName(DateTime d) =>
    capitalize(DateFormat.yMMMM('es').format(d).replaceAll(' de ', ' '));

/// El mes a secas, en minúsculas.
String bareMonth(DateTime d) => DateFormat('MMMM', 'es').format(d);

String shortMonth(DateTime d) =>
    capitalize(DateFormat.MMM('es').format(d).replaceAll('.', ''));

String shortDate(DateTime d) => DateFormat('d MMM', 'es').format(d);

String fullDate(DateTime d) => DateFormat('d MMM y', 'es').format(d);

String dayLabel(DateTime d, DateTime now) {
  final a = DateTime.utc(now.year, now.month, now.day);
  final b = DateTime.utc(d.year, d.month, d.day);
  return switch (a.difference(b).inDays) {
    0 => 'Hoy',
    1 => 'Ayer',
    -1 => 'Mañana',
    _ => capitalize(
      DateFormat(d.year == now.year ? 'EEEE d MMM' : 'd MMM y', 'es').format(d),
    ),
  };
}
