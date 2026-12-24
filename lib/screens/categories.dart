import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/seed.dart';
import '../data/store.dart';
import '../util/icons.dart';
import '../widgets/common.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Categorías'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Gastos'),
              Tab(text: 'Ingresos'),
            ],
          ),
        ),
        floatingActionButton: Builder(
          builder: (context) => FloatingActionButton.extended(
            onPressed: () => showSheet<void>(
              context,
              _CategoryForm(null, DefaultTabController.of(context).index == 1),
            ),
            icon: const Icon(AppIcons.plus),
            label: const Text('Categoría'),
          ),
        ),
        body: TabBarView(
          children: [
            for (final income in [false, true])
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                children: [
                  for (final c in store.categoriesOf(income: income))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        padding: const EdgeInsets.all(10),
                        onTap: () => showSheet<void>(
                          context,
                          _CategoryForm(c, c.isIncome),
                        ),
                        child: Row(
                          children: [
                            IconBubble(iconFor(c.icon), Color(c.color)),
                            const SizedBox(width: 12),
                            Expanded(child: Text(c.name)),
                            const Icon(AppIcons.pencil, size: 18),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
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
  late var _color = widget.category?.color ?? palette.first;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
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
        ColorPicker(
          value: _color,
          onChanged: (c) => setState(() => _color = c),
        ),
        IconChooser(
          value: _icon,
          color: Color(_color),
          onChanged: (i) => setState(() => _icon = i),
        ),
        FilledButton(
          onPressed: () async {
            if (_name.text.trim().isEmpty) {
              Haptics.play(Haptic.error);
              setState(() => _error = 'Ponle un nombre');
              return;
            }
            final store = context.read<Store>();
            Navigator.pop(context);
            await store.saveCategory(
              Category(
                id: category?.id ?? newId(),
                name: _name.text.trim(),
                isIncome: widget.isIncome,
                icon: _icon,
                color: _color,
              ),
            );
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
