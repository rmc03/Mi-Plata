import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/seed.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';
import '../util/icons.dart';
import '../widgets/common.dart';

/// Crea o edita una categoría. Devuelve su id si se guardó.
Future<String?> editCategory(
  BuildContext context, {
  Category? category,
  required bool income,
}) => showSheet<String>(context, _CategoryForm(category, income));

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key, this.income = false});

  /// Abrir en la pestaña de ingresos.
  final bool income;

  Future<void> _reset(BuildContext context) async {
    final store = context.read<Store>();
    final ok = await confirm(
      context,
      'Restablecer categorías',
      'Gastos e ingresos vuelven a los nombres, iconos y orden de la app. '
          'Las que creaste quedan ocultas; no se pierde ningún movimiento.',
      action: 'Restablecer',
    );
    if (!ok) return;
    Haptics.play(Haptic.success);
    await store.resetCategories();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    return DefaultTabController(
      length: 2,
      initialIndex: income ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Categorías'),
          actions: [
            TextButton(
              onPressed: () => _reset(context),
              child: const Text('Restablecer'),
            ),
            const SizedBox(width: 8),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Gastos'),
              Tab(text: 'Ingresos'),
            ],
          ),
        ),
        floatingActionButton: Builder(
          builder: (context) => FloatingActionButton.extended(
            onPressed: () => editCategory(
              context,
              income: DefaultTabController.of(context).index == 1,
            ),
            icon: const Icon(AppIcons.plus),
            label: const Text('Categoría'),
          ),
        ),
        body: TabBarView(children: [_List(store, false), _List(store, true)]),
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List(this.store, this.income);

  final Store store;
  final bool income;

  @override
  Widget build(BuildContext context) {
    final categories = store.categoriesOf(income: income);
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 96),
      buildDefaultDragHandles: false,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Text(
          'Arrastra para ordenarlas. El ojo las quita de la lista al anotar.',
          style: TextStyle(color: context.muted, fontSize: 12.5),
        ),
      ),
      proxyDecorator: (child, _, _) =>
          Material(color: context.colors.surfaceContainerLow, child: child),
      onReorderStart: (_) => Haptics.play(Haptic.select),
      onReorderItem: (from, to) =>
          store.moveCategory(income: income, from: from, to: to),
      itemCount: categories.length,
      itemBuilder: (context, i) {
        final c = categories[i];
        return ReorderableDelayedDragStartListener(
          key: ValueKey(c.id),
          index: i,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: context.line)),
            ),
            child: InkWell(
              onTap: () =>
                  editCategory(context, category: c, income: c.isIncome),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    ReorderableDragStartListener(
                      index: i,
                      child: Semantics(
                        label: 'Mover ${c.name}',
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Icon(
                            AppIcons.grip,
                            size: 20,
                            color: context.muted,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Opacity(
                        opacity: c.hidden ? 0.45 : 1,
                        child: Row(
                          children: [
                            IconBubble(iconFor(c.icon)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                c.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (Store.canHide(c))
                      IconButton(
                        tooltip: c.hidden
                            ? 'Mostrar ${c.name}'
                            : 'Ocultar ${c.name}',
                        onPressed: () {
                          Haptics.play(Haptic.select);
                          store.toggleCategory(c);
                        },
                        icon: Icon(
                          c.hidden ? AppIcons.eyeOff : AppIcons.eye,
                          size: 20,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CategoryForm extends StatefulWidget {
  const _CategoryForm(this.category, this.isIncome);
  final Category? category;
  final bool isIncome;

  @override
  State<_CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<_CategoryForm> {
  late final _name = TextEditingController(text: widget.category?.name);
  late var _icon = widget.category?.icon ?? 'other';
  late final _color = widget.category?.color ?? palette.first;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      Haptics.play(Haptic.error);
      setState(() => _error = 'Ponle un nombre');
      return;
    }
    final store = context.read<Store>();
    final id = widget.category?.id ?? newId();
    Navigator.pop(context, id);
    await store.saveCategory(
      Category(
        id: id,
        name: _name.text.trim(),
        isIncome: widget.isIncome,
        icon: _icon,
        color: _color,
        hidden: widget.category?.hidden ?? false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        SheetTitle(
          category == null
              ? 'Nueva categoría de ${widget.isIncome ? 'ingreso' : 'gasto'}'
              : 'Editar categoría',
          onDelete:
              category == null || protectedCategories.contains(category.id)
              ? null
              : () async {
                  final store = context.read<Store>();
                  final ok = await confirm(
                    context,
                    'Eliminar ${category.name}',
                    'Sus movimientos pasarán a "Otros".',
                  );
                  if (!ok || !context.mounted) return;
                  Navigator.pop(context);
                  await store.deleteCategory(category);
                },
        ),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: 'Nombre', errorText: _error),
        ),
        IconChooser(value: _icon, onChanged: (i) => setState(() => _icon = i)),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }
}
