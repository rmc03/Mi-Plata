import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../data/device.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'about.dart';
import 'accounts.dart';
import 'backup.dart';
import 'afford.dart';
import 'budgets.dart';
import 'plan.dart';
import 'categories.dart';
import 'debts.dart';
import 'goals.dart';
import 'home.dart';
import 'install_guide.dart';
import 'rates.dart';
import 'recurring.dart';
import 'reminders.dart';
import 'settings.dart';
import 'shared.dart';
import 'tools.dart';
import '../util/app_icons.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget item(
      IconData icon,
      String title,
      String subtitle,
      Widget Function() screen,
    ) => ListTile(
      leading: Icon(icon, color: context.muted),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: TextStyle(color: context.muted)),
      trailing: Icon(AppIcons.chevronRight, size: 18, color: context.muted),
      onTap: () => push(context, screen()),
    );

    Widget group(String title, List<Widget> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Section(
          title: title,
          child: Column(children: items),
        ),
      ],
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Text(
          'Más',
          style: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        group('Planificar', [
          item(
            AppIcons.help,
            '¿Me da?',
            'Antes de comprar algo',
            () => const AffordScreen(),
          ),
          item(
            AppIcons.split,
            'Reparto',
            'Dale destino a tu dinero',
            () => const PlanScreen(),
          ),
          item(
            AppIcons.gauge,
            'Presupuestos',
            'Ponle límite a tus gastos',
            () => const BudgetsScreen(),
          ),
          item(
            AppIcons.flag,
            'Metas de ahorro',
            'Junta para lo que quieres',
            () => const GoalsScreen(),
          ),
          item(
            AppIcons.handshake,
            'Deudas',
            'Pagos y cobros pendientes',
            () => const DebtsScreen(),
          ),
          item(
            AppIcons.calendarClock,
            'Pagos fijos',
            'Corriente, internet, salario…',
            () => const RecurringScreen(),
          ),
        ]),
        group('Dinero', [
          item(
            AppIcons.wallet,
            'Billeteras',
            'Efectivo, tarjetas y cuentas',
            () => const AccountsScreen(),
          ),
          item(
            AppIcons.users,
            'Compartir',
            'Billeteras con tu pareja o amistades',
            () => const SharedScreen(),
          ),
          item(
            AppIcons.shapes,
            'Categorías',
            'Organiza a tu manera',
            () => const CategoriesScreen(),
          ),
          item(
            AppIcons.trendingUp,
            'Tasas de cambio',
            'USD, Clásica, EUR…',
            () => const RatesScreen(),
          ),
        ]),
        group('Herramientas', [
          item(
            AppIcons.calculator,
            'Convertidor',
            'Calcula entre monedas',
            () => const ConverterScreen(),
          ),
          item(
            AppIcons.banknote,
            'Contador de efectivo',
            'Cuenta tus billetes',
            () => const CashCounterScreen(),
          ),
        ]),
        group('Datos y ajustes', [
          item(
            AppIcons.bell,
            Device.vibrates ? 'Avisos y vibración' : 'Avisos',
            'Recordatorios de pago',
            () => const RemindersScreen(),
          ),
          if (kIsWeb)
            item(
              AppIcons.smartphone,
              'Instalar en iPhone',
              'Para usarla sin internet',
              () => const InstallGuideScreen(),
            ),
          item(
            AppIcons.databaseBackup,
            'Respaldo y exportar',
            'No pierdas tu información',
            () => const BackupScreen(),
          ),
          item(
            AppIcons.settings,
            'Ajustes',
            'PIN, tema y más',
            () => const SettingsScreen(),
          ),
          item(
            AppIcons.info,
            'Acerca de',
            'Versión y autor',
            () => const AboutScreen(),
          ),
        ]),
      ],
    );
  }
}
