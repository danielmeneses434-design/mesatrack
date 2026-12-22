import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/cost_models.dart';
import '../../services/cost_store.dart';
import '../../widgets/ui_helpers.dart';

class CostsTab extends StatefulWidget {
  const CostsTab({super.key});

  @override
  State<CostsTab> createState() => _CostsTabState();
}

class _CostsTabState extends State<CostsTab> {
  final CostStore _store = CostStore();

  @override
  void initState() {
    super.initState();
    _store.addListener(() => mounted ? setState(() {}) : null);
    _store.load();
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  Future<void> _openAddIngredientDialog() async {
    final nameC = TextEditingController();
    final unitC = TextEditingController(text: 'g');
    final costC = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Ingredient'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameC,
                decoration: const InputDecoration(labelText: 'Ingredient name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: unitC,
                decoration: const InputDecoration(
                    labelText: 'Unit', hintText: 'e.g. g, ml, pc, kg'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: costC,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Cost per unit', prefixText: '₱ '),
                validator: (v) {
                  final n = double.tryParse((v ?? '').trim());
                  return (n == null || n < 0) ? 'Enter valid cost' : null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(88, 40)),
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (ok != true || !mounted) return;
    await guarded(
      context,
      () => _store.addIngredient(
        nameC.text,
        unitC.text,
        double.parse(costC.text.trim()),
      ),
    );
  }

  Future<void> _openRecipeSheet(DishCostSummary dish) async {
    if (_store.ingredients.isEmpty) {
      showSnack(context, 'Add at least one ingredient first.');
      return;
    }

    int selectedIngId = _store.ingredients.first.id;
    final qtyC = TextEditingController(text: '1');
    final formKey = GlobalKey<FormState>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final currentDish = _store.dishes.firstWhere(
            (d) => d.menuItemId == dish.menuItemId,
            orElse: () => dish,
          );
          return Padding(
            padding: EdgeInsets.fromLTRB(
                16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Recipe Cost · ${currentDish.name}',
                        style: Theme.of(ctx).textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      'Price: ${peso(currentDish.price)} · Cost: ${peso(currentDish.dishCost)} · Profit: ${peso(currentDish.profit)} (${currentDish.marginPct.toStringAsFixed(1)}%)',
                      style: Theme.of(ctx).textTheme.bodyMedium,
                    ),
                    const Divider(height: 16),
                    for (final line in currentDish.ingredients)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('${line.name} (${line.quantityUsed} ${line.unit})'),
                        subtitle: Text('${peso(line.unitCost)} / ${line.unit}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(peso(line.lineCost)),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await guarded(
                                  context,
                                  () => _store.removeDishIngredient(
                                      currentDish.menuItemId, line.ingredientId),
                                );
                                setSheet(() {});
                              },
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<int>(
                      value: selectedIngId,
                      decoration: const InputDecoration(labelText: 'Ingredient'),
                      items: [
                        for (final ing in _store.ingredients)
                          DropdownMenuItem(
                            value: ing.id,
                            child: Text('${ing.name} (${peso(ing.unitCost)}/${ing.unit})'),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setSheet(() => selectedIngId = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: qtyC,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Quantity used'),
                      validator: (v) {
                        final n = double.tryParse((v ?? '').trim());
                        return (n == null || n <= 0) ? 'Enter quantity > 0' : null;
                      },
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        final ok = await guarded(
                          context,
                          () => _store.setDishIngredient(
                            currentDish.menuItemId,
                            selectedIngId,
                            double.parse(qtyC.text.trim()),
                          ),
                        );
                        if (ok) setSheet(() {});
                      },
                      child: const Text('Add / Update Ingredient in Dish'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_store.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_store.error != null) {
      return ErrorRetry(message: _store.error!, onRetry: _store.load);
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: _store.load,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
              child: Text('DISH COST & PROFITABILITY',
                  style: Theme.of(context).textTheme.labelLarge),
            ),
            if (_store.dishes.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No menu dishes yet. Add dishes in the Menu tab first.'),
              )
            else
              for (final d in _store.dishes)
                ListTile(
                  title: Text(d.name),
                  subtitle: Text(
                    'Price ${peso(d.price)} · Cost ${peso(d.dishCost)} · Profit ${peso(d.profit)} (${d.marginPct.toStringAsFixed(1)}%)',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openRecipeSheet(d),
                ),
            const Divider(height: 24),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: Text('INGREDIENTS (${_store.ingredients.length})',
                  style: Theme.of(context).textTheme.labelLarge),
            ),
            for (final ing in _store.ingredients)
              ListTile(
                dense: true,
                title: Text(ing.name),
                subtitle: Text('Unit: ${ing.unit}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${peso(ing.unitCost)} / ${ing.unit}'),
                    IconButton(
                      tooltip: 'Remove ingredient',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        if (await confirm(
                              context,
                              'Remove ${ing.name}?',
                              'It will be hidden from recipes and the list. Past orders keep the cost they were sold at.',
                            ) &&
                            context.mounted) {
                          await guarded(
                              context, () => _store.deleteIngredient(ing.id));
                        }
                      },
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddIngredientDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add ingredient'),
      ),
    );
  }
}
