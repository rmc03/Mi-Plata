import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import 'app_icons.dart';

/// Iconos que se pueden elegir. Son constantes para que Flutter incluya solo
/// los necesarios en la app.
const categoryIcons = <String, IconData>{
  'food': AppIcons.utensils,
  'agro': AppIcons.sprout,
  'bodega': AppIcons.shoppingBasket,
  'store': AppIcons.store,
  'transport': AppIcons.bus,
  'car': AppIcons.car,
  'bike': AppIcons.bike,
  'fuel': AppIcons.fuel,
  'power': AppIcons.zap,
  'gas': AppIcons.flame,
  'water': AppIcons.droplet,
  'phone': AppIcons.smartphone,
  'wifi': AppIcons.wifi,
  'home': AppIcons.house,
  'health': AppIcons.briefcaseMedical,
  'soap': AppIcons.sprayCan,
  'clothes': AppIcons.shirt,
  'family': AppIcons.users,
  'child': AppIcons.baby,
  'pet': AppIcons.pawPrint,
  'school': AppIcons.graduationCap,
  'leisure': AppIcons.partyPopper,
  'coffee': AppIcons.coffee,
  'drink': AppIcons.wine,
  'travel': AppIcons.plane,
  'tax': AppIcons.landmark,
  'percent': AppIcons.percent,
  'tools': AppIcons.wrench,
  'work': AppIcons.briefcase,
  'gift': AppIcons.gift,
  'sell': AppIcons.tag,
  'elderly': AppIcons.accessibility,
  'savings': AppIcons.piggyBank,
  'device': AppIcons.monitorSmartphone,
  'other': AppIcons.shapes,
};

IconData iconFor(String? key) => categoryIcons[key] ?? AppIcons.shapes;

IconData accountIcon(AccountKind kind) => switch (kind) {
  AccountKind.cash => AppIcons.banknote,
  AccountKind.card => AppIcons.creditCard,
  AccountKind.bank => AppIcons.landmark,
  AccountKind.wallet => AppIcons.wallet,
  AccountKind.mobile => AppIcons.smartphone,
};
