import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../widgets/common.dart';
import 'accounts.dart';
import 'backup.dart';
import 'budgets.dart';
import 'categories.dart';
import 'debts.dart';
import 'goals.dart';
import 'home.dart';
import 'rates.dart';
import 'recurring.dart';
import 'settings.dart';
import 'tools.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget item(
      IconData icon,
      int color,
      String title,
      String subtitle,
      Widget Function() screen,
    ) => ListTile(
      leading: IconBubble(icon, Color(color), size: 40),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => push(context, screen()),
    );

    Widget group(String title, List<Widget> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(title),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: items),
        ),
      ],
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Text(
          'Más',
          style: context.text.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        group('Planificar', [
          item(
            Icons.speed_rounded,
            0xFFE4683F,
            'Presupuestos',
            'Ponle límite a tus gastos',
            () => const BudgetsScreen(),
          ),
          item(
            Icons.flag_rounded,
            0xFF0F9D76,
            'Metas de ahorro',
            'Junta para lo que quieres',
            () => const GoalsScreen(),
          ),
          item(
            Icons.handshake_rounded,
            0xFF7C5CD6,
            'Deudas',
            'Lo que debes y lo que te deben',
            () => const DebtsScreen(),
          ),
          item(
            Icons.event_repeat_rounded,
            0xFFE09B1A,
            'Pagos fijos',
            'Corriente, internet, salario…',
            () => const RecurringScreen(),
          ),
        ]),
        group('Mi dinero', [
          item(
            Icons.account_balance_wallet_rounded,
            0xFF2E7DD1,
            'Billeteras',
            'Efectivo, tarjetas y cuentas',
            () => const AccountsScreen(),
          ),
          item(
            Icons.category_rounded,
            0xFFD6568B,
            'Categorías',
            'Organiza a tu manera',
            () => const CategoriesScreen(),
          ),
          item(
            Icons.trending_up_rounded,
            0xFF12979E,
            'Tasas de cambio',
            'USD, MLC, EUR…',
            () => const RatesScreen(),
          ),
        ]),
        group('Herramientas', [
          item(
            Icons.calculate_rounded,
            0xFF6B9E2F,
            'Convertidor',
            'Calcula entre monedas',
            () => const ConverterScreen(),
          ),
          item(
            Icons.payments_rounded,
            0xFF0F9D76,
            'Contador de efectivo',
            'Cuenta tus billetes',
            () => const CashCounterScreen(),
          ),
        ]),
        group('Datos y ajustes', [
          item(
            Icons.backup_rounded,
            0xFF2E7DD1,
            'Respaldo y exportar',
            'No pierdas tu información',
            () => const BackupScreen(),
          ),
          item(
            Icons.settings_rounded,
            0xFF5B6B82,
            'Ajustes',
            'PIN, tema y más',
            () => const SettingsScreen(),
          ),
        ]),
      ],
    );
  }
}
