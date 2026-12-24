import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../widgets/motion.dart';
import 'home.dart';
import 'more.dart';
import 'movements.dart';
import 'reports.dart';
import 'tx_form.dart';
import '../widgets/nav_bar.dart';

/// Navegación principal.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  var _tab = 0;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _tab == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) setState(() => _tab = 0);
    },
    child: Scaffold(
      body: SafeArea(
        bottom: false,
        child: TabStack(
          index: _tab,
          children: [
            HomeScreen(onSeeAll: () => setState(() => _tab = 1)),
            const MovementsScreen(),
            const ReportsScreen(),
            const MoreScreen(),
          ],
        ),
      ),
      bottomNavigationBar: AppNavBar(
        selected: _tab,
        onSelected: (i) => setState(() => _tab = i),
        onAdd: () {
          if (context.read<Store>().accounts.isEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Primero crea una billetera en "Más".'),
              ),
            );
          } else {
            openTxForm(context);
          }
        },
      ),
    ),
  );
}
