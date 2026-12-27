import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/menu_item.dart';
import '../../services/menu_store.dart';
import '../../widgets/ui_helpers.dart';

const List<String> kMenuCategories = [
  'Mains',
  'Appetizers',
  'Sides',
  'Drinks',
  'Desserts',
];

class MenuTab extends StatefulWidget {
  const MenuTab({super.key});

  @override
  State<MenuTab> createState() => _MenuTabState();
}

class _MenuTabState extends State<MenuTab> {
  final MenuStore _menu = MenuStore();

  @override
  void initState() {
    super.initState();
    _menu.addListener(() => mounted ? setState(() {}) : null);
    _menu.load();
  }

  @override
  void dispose() {
    _menu.dispose();
    super.dispose();
  }

  Future<void> _openForm([MenuItem? item]) async {
    final nameC = TextEditingController(text: item?.name ?? '');
    final initialCat = item?.category.trim().isNotEmpty == true
        ? item!.category.trim()
        : 'Mains';
    final categories = <String>[
      ...kMenuCategories,
      if (!kMenuCategories.contains(initialCat)) initialCat,
    ];
    String selectedCat = initialCat;
    final priceC = TextEditingController(
        text: item == null ? '' : item.price.toStringAsFixed(2));
    final formKey = GlobalKey<FormState>();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Form(
            key: formKey,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(item == null ? 'Add menu item' : 'Edit menu item',
                  style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              TextFormField(
                controller: nameC,
                decoration: const InputDecoration(labelText: 'Dish name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedCat,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  for (final c in categories)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) {
                  if (v != null) setSheet(() => selectedCat = v);
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: priceC,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration:
                    const InputDecoration(labelText: 'Price', prefixText: '₱ '),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  return (n == null || n < 0) ? 'Enter a valid price' : null;
                },
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
                },
                child: const Text('Save'),
              ),
            ]),
          ),
        ),
      ),
    );
    if (saved != true || !mounted) return;

    final name = nameC.text.trim();
    final price = double.parse(priceC.text.trim());
    await guarded(
        context,
        () => item == null
            ? _menu.add(name, selectedCat, price)
            : _menu.edit(item.id, name, selectedCat, price));
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_menu.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_menu.error != null) {
      body = ErrorRetry(message: _menu.error!, onRetry: _menu.load);
    } else if (_menu.items.isEmpty) {
      body = RefreshIndicator(
        onRefresh: _menu.load,
        child: const EmptyState(
          icon: Icons.restaurant_menu,
          message: 'No dishes yet.\nTap + to add the first one.',
        ),
      );
    } else {
      final groups = _menu.byCategory;
      body = RefreshIndicator(
        onRefresh: _menu.load,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            for (final entry in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(entry.key.toUpperCase(),
                    style: Theme.of(context).textTheme.labelLarge),
              ),
              for (final item in entry.value)
                ListTile(
                  title: Text(item.name,
                      style: item.soldOut
                          ? const TextStyle(decoration: TextDecoration.lineThrough)
                          : null),
                  subtitle: Text(item.soldOut
                      ? '${peso(item.price)} · SOLD OUT'
                      : peso(item.price)),
                  onTap: () => _openForm(item),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Tooltip(
                      message: 'Available',
                      child: Switch(
                        value: !item.soldOut,
                        onChanged: (v) =>
                            guarded(context, () => _menu.setSoldOut(item.id, !v)),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        if (await confirm(
                                context,
                                'Remove ${item.name}?',
                                'It will disappear from the menu.') &&
                            context.mounted) {
                          await guarded(context, () => _menu.remove(item.id));
                        }
                      },
                    ),
                  ]),
                ),
            ],
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: body,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add dish'),
      ),
    );
  }
}
