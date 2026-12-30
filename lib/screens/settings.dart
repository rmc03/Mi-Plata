import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'lock.dart';
import '../util/app_icons.dart';

/// Pantalla completa para escribir un PIN. Devuelve el PIN o null.
Future<String?> _askPin(
  BuildContext context,
  String title, {
  bool Function(String)? check,
}) => Navigator.push<String>(
  context,
  MaterialPageRoute(
    builder: (context) => Scaffold(
      appBar: AppBar(),
      body: PinPad(
        title: title,
        check: check,
        onDone: (pin) => Navigator.pop(context, pin),
      ),
    ),
  ),
);

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _setPin(BuildContext context) async {
    final store = context.read<Store>();
    final messenger = ScaffoldMessenger.of(context);
    if (store.settings.hasPin) {
      final old = await _askPin(context, 'PIN actual', check: store.checkPin);
      if (old == null || !context.mounted) return;
    }
    final pin = await _askPin(context, 'Nuevo PIN');
    if (pin == null || !context.mounted) return;
    final again = await _askPin(context, 'Repite el PIN');
    if (again == null) return;
    if (again != pin) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Los PIN no coinciden')),
      );
      return;
    }
    await store.setPin(pin);
    messenger.showSnackBar(
      const SnackBar(content: Text('PIN activado. No lo olvides.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final settings = store.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(AppIcons.user),
              title: const Text('Nombre'),
              subtitle: Text(
                settings.name.isEmpty ? 'Sin definir' : settings.name,
              ),
              onTap: () async {
                final name = await showDialog<String>(
                  context: context,
                  builder: (_) => _NameDialog(settings.name),
                );
                if (name != null) {
                  await store.updateSettings((s) => s.name = name.trim());
                }
              },
            ),
          ),
          const ThemePicker(),
          Section(
            title: 'Mostrar en el Resumen',
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Ingresos del mes'),
                  value: settings.showIncome,
                  onChanged: (v) =>
                      store.updateSettings((s) => s.showIncome = v),
                ),
                SwitchListTile(
                  title: const Text('Gastos del mes'),
                  value: settings.showExpense,
                  onChanged: (v) =>
                      store.updateSettings((s) => s.showExpense = v),
                ),
                SwitchListTile(
                  title: const Text('Por día'),
                  subtitle: const Text('Cuánto puedes gastar cada día'),
                  value: settings.showDaily,
                  onChanged: (v) =>
                      store.updateSettings((s) => s.showDaily = v),
                ),
                SwitchListTile(
                  title: const Text('Cierre del mes'),
                  subtitle: const Text('Con cuánto se llega a fin de mes'),
                  value: settings.showOutlook,
                  onChanged: (v) =>
                      store.updateSettings((s) => s.showOutlook = v),
                ),
              ],
            ),
          ),
          Section(
            title: 'Reparto',
            child: SwitchListTile(
              title: const Text('Botón «Repartir» al cobrar'),
              subtitle: const Text('En el aviso de abajo, que se va solo'),
              value: settings.offerPlan,
              onChanged: (v) => store.updateSettings((s) => s.offerPlan = v),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              'Deja el dedo sobre una cifra del Resumen para ver qué es.',
              style: TextStyle(color: context.muted, fontSize: 12.5),
            ),
          ),
          Section(
            title: 'Privacidad',
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(AppIcons.eyeOff),
                  title: const Text('Ocultar cantidades'),
                  value: settings.hideBalances,
                  onChanged: (v) =>
                      store.updateSettings((s) => s.hideBalances = v),
                ),
                ListTile(
                  leading: const Icon(AppIcons.lock),
                  title: Text(
                    settings.hasPin ? 'Cambiar PIN' : 'Proteger con PIN',
                  ),
                  subtitle: const Text(
                    'Si lo olvidas tendrás que reinstalar y restaurar un '
                    'respaldo',
                  ),
                  onTap: () => _setPin(context),
                ),
                if (settings.hasPin)
                  ListTile(
                    leading: const Icon(AppIcons.lockOpen),
                    title: const Text('Quitar PIN'),
                    onTap: () async {
                      final old = await _askPin(
                        context,
                        'PIN actual',
                        check: store.checkPin,
                      );
                      if (old != null) await store.setPin(null);
                    },
                  ),
              ],
            ),
          ),
          Section(
            title: 'Zona de peligro',
            child: ListTile(
              leading: Icon(AppIcons.trash2, color: context.expenseColor),
              title: const Text('Borrar todos los datos'),
              onTap: () async {
                if (settings.hasPin) {
                  final pin = await _askPin(
                    context,
                    'PIN actual',
                    check: store.checkPin,
                  );
                  if (pin == null || !context.mounted) return;
                }
                final navigator = Navigator.of(context);
                final ok = await confirm(
                  context,
                  '¿Borrar todo?',
                  'Billeteras, movimientos, metas y deudas se perderán para '
                      'siempre. Haz un respaldo antes.',
                  action: 'Borrar todo',
                );
                if (!ok) return;
                navigator.popUntil((r) => r.isFirst);
                await store.wipe();
              },
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Funciona sin internet y sin anuncios. Tus datos solo salen del '
            'teléfono si compartes una billetera.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog(this.initial);
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nombre'),
    content: TextField(controller: _controller, autofocus: true),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('Guardar'),
      ),
    ],
  );
}
