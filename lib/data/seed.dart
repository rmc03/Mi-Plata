import 'models.dart';

/// Categorías que no se pueden borrar porque la app las usa como respaldo.
const otherExpenseId = 'other_expense';
const otherIncomeId = 'other_income';
const feesId = 'fees';
const protectedCategories = {otherExpenseId, otherIncomeId, feesId};

/// Colores disponibles para billeteras, categorías y metas.
const palette = <int>[
  0xFF0F9D76, 0xFF2E7DD1, 0xFF7C5CD6, 0xFFD6568B, 0xFFE4683F, //
  0xFFE09B1A, 0xFF6B9E2F, 0xFF12979E, 0xFF5B6B82, 0xFFB5543B,
];

List<Category> defaultCategories() {
  Category out(String id, String name, String icon, int color) =>
      Category(id: id, name: name, isIncome: false, icon: icon, color: color);
  Category inc(String id, String name, String icon, int color) =>
      Category(id: id, name: name, isIncome: true, icon: icon, color: color);

  return [
    out('food', 'Comida', 'food', 0xFFE4683F),
    out('agro', 'Agro', 'agro', 0xFF6B9E2F),
    out('bodega', 'Bodega', 'bodega', 0xFFE09B1A),
    out('mipyme', 'Mipyme', 'store', 0xFF2E7DD1),
    out('transport', 'Transporte', 'transport', 0xFF12979E),
    out('power', 'Electricidad', 'power', 0xFFE09B1A),
    out('water_gas', 'Agua y gas', 'gas', 0xFF2E7DD1),
    out('phone', 'Móvil y datos', 'phone', 0xFF7C5CD6),
    out('home', 'Casa', 'home', 0xFFB5543B),
    out('health', 'Salud', 'health', 0xFFD6568B),
    out('hygiene', 'Aseo', 'soap', 0xFF12979E),
    out('clothes', 'Ropa', 'clothes', 0xFF7C5CD6),
    out('family', 'Familia', 'family', 0xFFD6568B),
    out('education', 'Estudios', 'school', 0xFF2E7DD1),
    out('leisure', 'Ocio', 'leisure', 0xFF0F9D76),
    out('taxes', 'Impuestos', 'tax', 0xFF5B6B82),
    out(feesId, 'Comisiones', 'percent', 0xFF5B6B82),
    out(otherExpenseId, 'Otros gastos', 'other', 0xFF5B6B82),
    inc('salary', 'Salario', 'work', 0xFF0F9D76),
    inc('business', 'Negocio', 'store', 0xFF2E7DD1),
    inc('remittance', 'Remesa', 'gift', 0xFF7C5CD6),
    inc('extra', 'Trabajo extra', 'tools', 0xFFE4683F),
    inc('sales', 'Ventas', 'sell', 0xFFE09B1A),
    inc('pension', 'Jubilación', 'elderly', 0xFF12979E),
    inc(otherIncomeId, 'Otros ingresos', 'other', 0xFF5B6B82),
  ];
}
