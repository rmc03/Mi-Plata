import 'models.dart';

/// Categorías que no se pueden borrar porque la app las usa como respaldo.
const otherExpenseId = 'other_expense';
const otherIncomeId = 'other_income';
const feesId = 'fees';
const protectedCategories = {otherExpenseId, otherIncomeId, feesId};

/// Colores disponibles para billeteras, categorías y metas.
const palette = <int>[
  0xFF4C9A7D, 0xFF5B8DC9, 0xFF8B82C4, 0xFFB97C9C, 0xFFC08063, //
  0xFFB89752, 0xFF809B5C, 0xFF4E98A0, 0xFF7F8B9B, 0xFFA9746A,
];

List<Category> defaultCategories() {
  Category out(String id, String name, String icon, int color) =>
      Category(id: id, name: name, isIncome: false, icon: icon, color: color);
  Category inc(String id, String name, String icon, int color) =>
      Category(id: id, name: name, isIncome: true, icon: icon, color: color);

  return [
    out('food', 'Comida', 'food', 0xFFC08063),
    out('agro', 'Agro', 'agro', 0xFF809B5C),
    out('bodega', 'Bodega', 'bodega', 0xFFB89752),
    out('mipyme', 'Mipyme', 'store', 0xFF5B8DC9),
    out('transport', 'Transporte', 'transport', 0xFF4E98A0),
    out('power', 'Electricidad', 'power', 0xFFB89752),
    out('water_gas', 'Agua y gas', 'gas', 0xFF5B8DC9),
    out('phone', 'Móvil y datos', 'phone', 0xFF8B82C4),
    out('home', 'Casa', 'home', 0xFFA9746A),
    out('health', 'Salud', 'health', 0xFFB97C9C),
    out('hygiene', 'Aseo', 'soap', 0xFF4E98A0),
    out('clothes', 'Ropa', 'clothes', 0xFF8B82C4),
    out('family', 'Familia', 'family', 0xFFB97C9C),
    out('education', 'Estudios', 'school', 0xFF5B8DC9),
    out('leisure', 'Ocio', 'leisure', 0xFF4C9A7D),
    out('taxes', 'Impuestos', 'tax', 0xFF7F8B9B),
    out(feesId, 'Comisiones', 'percent', 0xFF7F8B9B),
    out(otherExpenseId, 'Otros gastos', 'other', 0xFF7F8B9B),
    inc('salary', 'Salario', 'work', 0xFF4C9A7D),
    inc('business', 'Negocio', 'store', 0xFF5B8DC9),
    inc('remittance', 'Remesa', 'gift', 0xFF8B82C4),
    inc('extra', 'Trabajo extra', 'tools', 0xFFC08063),
    inc('sales', 'Ventas', 'sell', 0xFFB89752),
    inc('pension', 'Jubilación', 'elderly', 0xFF4E98A0),
    inc(otherIncomeId, 'Otros ingresos', 'other', 0xFF7F8B9B),
  ];
}
