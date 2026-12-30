import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../screens/tx_form.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';
import 'common.dart';

/// Los movimientos marcados con una pulsación larga.
class TxSelection extends ChangeNotifier {
  final _ids = <String>{};
  Iterable<String> Function() _scope = () => const [];

  bool get active => _ids.isNotEmpty;
  int get count => _ids.length;
  bool has(String id) => _ids.contains(id);
  Set<String> get ids => {..._ids};

  /// Ya está marcado todo lo que muestra la lista donde se empezó.
  bool get allSelected => _scope().every(_ids.contains);

  /// [scope] dice qué muestra la lista, para «Todos».
  void start(String id, Iterable<String> Function() scope) {
    _scope = scope;
    _ids.add(id);
    Haptics.play(Haptic.select);
    notifyListeners();
  }

  void toggle(String id) {
    if (!_ids.remove(id)) _ids.add(id);
    Haptics.play(Haptic.tap);
    notifyListeners();
  }

  /// Marca todos o, si ya lo están, ninguno.
  void toggleAll() {
    if (allSelected) {
      _ids.clear();
    } else {
      _ids.addAll(_scope());
    }
    Haptics.play(Haptic.select);
    notifyListeners();
  }

  void clear() {
    if (_ids.isEmpty) return;
    _ids.clear();
    notifyListeners();
  }
}

/// Un movimiento que se abre al tocarlo y se marca al mantenerlo pulsado.
class SelectableTx extends StatelessWidget {
  const SelectableTx(
    this.tx, {
    super.key,
    required this.scope,
    this.showDate = false,
  });

  final Tx tx;
  final Iterable<String> Function() scope;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final selection = context.watch<TxSelection>();
    return TxTile(
      tx,
      showDate: showDate,
      selected: selection.active ? selection.has(tx.id) : null,
      onTap: () => selection.active
          ? selection.toggle(tx.id)
          : openTxForm(context, tx: tx),
      onLongPress: () => selection.active
          ? selection.toggle(tx.id)
          : selection.start(tx.id, scope),
    );
  }
}

/// Ocupa el sitio de la barra de navegación mientras hay algo marcado.
class SelectionBar extends StatelessWidget {
  const SelectionBar({super.key, required this.selection});

  final TxSelection selection;

  Future<void> _delete(BuildContext context) async {
    final store = context.read<Store>();
    final messenger = ScaffoldMessenger.of(context);
    final ids = selection.ids;
    final txs = store.data.txs
        .where((t) => ids.contains(t.id) && !store.isLocked(t))
        .toList();
    if (txs.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Solo puede borrarlos quien los anotó')),
      );
      return;
    }
    final what = txs.length == 1 ? '1 movimiento' : '${txs.length} movimientos';
    final ok = await confirm(
      context,
      'Borrar $what',
      'Justo después podrás deshacerlo.',
      action: 'Borrar',
    );
    if (!ok) return;
    selection.clear();
    store.deleteTxs(txs);
    Haptics.play(Haptic.delete);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$what ${txs.length == 1 ? 'borrado' : 'borrados'}'),
          persist: false,
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () => store.restoreTxs(txs),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surface,
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: ListenableBuilder(
            listenable: selection,
            builder: (context, _) => Row(
              children: [
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'Cancelar selección',
                  onPressed: selection.clear,
                  icon: const Icon(AppIcons.x),
                ),
                Expanded(
                  child: Text(
                    '${selection.count}',
                    style: context.text.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: selection.toggleAll,
                  icon: const Icon(AppIcons.checkAll, size: 20),
                  label: Text(selection.allSelected ? 'Ninguno' : 'Todos'),
                ),
                TextButton.icon(
                  onPressed: () => _delete(context),
                  style: TextButton.styleFrom(
                    foregroundColor: context.expenseColor,
                  ),
                  icon: const Icon(AppIcons.trash2, size: 20),
                  label: const Text('Borrar'),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
