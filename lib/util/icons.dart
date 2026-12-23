import 'package:material_ui/material_ui.dart';

import '../data/models.dart';

/// Iconos que se pueden elegir. Son constantes para que Flutter incluya solo
/// los necesarios en la app.
const categoryIcons = <String, IconData>{
  'food': Icons.restaurant_rounded,
  'agro': Icons.eco_rounded,
  'bodega': Icons.shopping_basket_rounded,
  'store': Icons.storefront_rounded,
  'transport': Icons.directions_bus_rounded,
  'car': Icons.directions_car_rounded,
  'bike': Icons.two_wheeler_rounded,
  'fuel': Icons.local_gas_station_rounded,
  'power': Icons.bolt_rounded,
  'gas': Icons.local_fire_department_rounded,
  'water': Icons.water_drop_rounded,
  'phone': Icons.smartphone_rounded,
  'wifi': Icons.wifi_rounded,
  'home': Icons.home_rounded,
  'health': Icons.medical_services_rounded,
  'soap': Icons.soap_rounded,
  'clothes': Icons.checkroom_rounded,
  'family': Icons.family_restroom_rounded,
  'child': Icons.child_care_rounded,
  'pet': Icons.pets_rounded,
  'school': Icons.school_rounded,
  'leisure': Icons.celebration_rounded,
  'coffee': Icons.local_cafe_rounded,
  'drink': Icons.local_bar_rounded,
  'travel': Icons.flight_rounded,
  'tax': Icons.account_balance_rounded,
  'percent': Icons.percent_rounded,
  'tools': Icons.handyman_rounded,
  'work': Icons.work_rounded,
  'gift': Icons.redeem_rounded,
  'sell': Icons.sell_rounded,
  'elderly': Icons.elderly_rounded,
  'savings': Icons.savings_rounded,
  'device': Icons.devices_rounded,
  'other': Icons.category_rounded,
};

IconData iconFor(String? key) => categoryIcons[key] ?? Icons.category_rounded;

IconData accountIcon(AccountKind kind) => switch (kind) {
  AccountKind.cash => Icons.payments_rounded,
  AccountKind.card => Icons.credit_card_rounded,
  AccountKind.bank => Icons.account_balance_rounded,
  AccountKind.wallet => Icons.account_balance_wallet_rounded,
};
