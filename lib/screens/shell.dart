import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../widgets/motion.dart';
import '../widgets/selection.dart';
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
  final _selection = TxSelection();

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  void _go(int tab) {
    _selection.clear();
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: _selection,
    child: ListenableBuilder(listenable: _selection, builder: _shell),
  );

  Widget _shell(BuildContext context, Widget? _) => PopScope(
    // Atrás suelta primero lo marcado y después vuelve al Resumen.
    canPop: _tab == 0 && !_selection.active,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) return;
      if (_selection.active) {
        _selection.clear();
      } else {
        _go(0);
      }
    },
    child: Scaffold(
      body: SafeArea(
        bottom: false,
        child: TabStack(
          index: _tab,
          children: [
            HomeScreen(onSeeAll: () => _go(1)),
            const MovementsScreen(),
            const ReportsScreen(),
            const MoreScreen(),
          ],
        ),
      ),
      bottomNavigationBar: _selection.active
          ? SelectionBar(selection: _selection)
          : AppNavBar(
              selected: _tab,
              onSelected: _go,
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
