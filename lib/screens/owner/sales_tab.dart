import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/sales_models.dart';
import '../../services/api_client.dart';
import '../../services/sales_store.dart';
import '../../widgets/ui_helpers.dart';

const List<String> kExpenseCategories = [
  'Ingredients / Market',
  'Supplies / Packaging',
  'Utilities',
  'Staff / Wages',
  'Other',
];

class SalesTab extends StatefulWidget {
  const SalesTab({super.key});

  @override
  State<SalesTab> createState() => _SalesTabState();
}

class _SalesTabState extends State<SalesTab> {
  final SalesStore _store = SalesStore();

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

  Future<void> _openAddExpenseDialog() async {
    final descC = TextEditingController();
    final amtC = TextEditingController();
    String category = kExpenseCategories.first;
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Record Expense'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: descC,
                  decoration: const InputDecoration(
                    labelText: 'Expense description',
                    hintText: 'e.g. Cooking oil, Ice, Takeout boxes',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final c in kExpenseCategories)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialog(() => category = v);
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: amtC,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Amount',
                    prefixText: '₱ ',
                  ),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').trim());
                    return (n == null || n <= 0) ? 'Enter amount > 0' : null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(88, 40)),
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final desc = descC.text.trim();
    final amtText = amtC.text.trim();
    descC.dispose();
    amtC.dispose();

    if (saved != true || !mounted) return;
    await guarded(
      context,
      () => _store.addExpense(
        description: desc,
        category: category,
        amount: double.parse(amtText),
      ),
    );
  }

  Future<void> _openCloseDayDialog() async {
    final day = _store.currentDay;
    if (day == null) return;
    final notesC = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Close & Archive Day?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Paid orders: ${day.paidOrderCount}'),
            Text('Total sales: ${peso(day.totalSales)}'),
            Text('Total expenses: ${peso(day.totalExpenses)}'),
            Text(
              'Net profit: ${peso(day.netProfit)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notesC,
              decoration: const InputDecoration(
                labelText: 'Closing notes (optional)',
                hintText: 'e.g. Friday dinner shift',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(110, 40)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Close Day'),
          ),
        ],
      ),
    );

    final notes = notesC.text.trim();
    notesC.dispose();

    if (confirmed != true || !mounted) return;
    final ok = await guarded(
      context,
      () => _store.closeDay(notes: notes),
    );
    if (ok && mounted) {
      showSnack(context, 'Day closed and archived.');
    }
  }

  Future<void> _openClosingDetail(DayClosingRecord rec) async {
    ClosingDetail? detail;
    String? error;
    try {
      detail = await _store.loadClosing(rec.id);
    } on ApiException catch (e) {
      error = e.message;
    }
    if (!mounted) return;
    if (detail == null) {
      showSnack(context, error ?? 'Could not load that day.');
      return;
    }
    final d = detail;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text('${rec.closingDate} · closed by ${rec.closedByName}',
                style: Theme.of(ctx).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Sales ${peso(rec.totalSales)} · Expenses ${peso(rec.totalExpenses)} · '
              'Net ${peso(rec.netProfit)} · Food cost ${peso(rec.foodCost)}',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const Divider(height: 24),
            Text('ORDERS (${d.orders.length})',
                style: Theme.of(ctx).textTheme.labelLarge),
            if (d.orders.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(8), child: Text('No orders.')),
            for (final o in d.orders)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${o.tableNumber} · #${o.id}'
                    '${o.status == 'cancelled' ? ' (cancelled)' : ''}'),
                subtitle: Text(
                    o.items.map((i) => '${i.quantity}x ${i.name}').join(', ')),
                trailing: Text(
                  o.status == 'cancelled'
                      ? '-'
                      : '${peso(o.total)}\n${o.paymentMethod}',
                  textAlign: TextAlign.end,
                ),
              ),
            const Divider(height: 24),
            Text('EXPENSES (${d.expenses.length})',
                style: Theme.of(ctx).textTheme.labelLarge),
            if (d.expenses.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(8), child: Text('No expenses.')),
            for (final e in d.expenses)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(e.description),
                subtitle: Text('${e.category} · by ${e.recordedByName}'),
                trailing: Text(peso(e.amount)),
              ),
          ],
        ),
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

    final day = _store.currentDay!;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: _store.load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      "TODAY'S OPEN SHIFT SUMMARY",
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Gross Sales'),
                        Text(
                          peso(day.totalSales),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Expenses'),
                        Text(
                          '- ${peso(day.totalExpenses)}',
                          style: TextStyle(color: scheme.error),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Net Profit',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          peso(day.netProfit),
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: day.netProfit >= 0
                                    ? Colors.green.shade800
                                    : scheme.error,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Dishes sold cost ${peso(day.foodCost)} to make, so gross profit '
                      'after food cost is ${peso(day.grossProfit)}. '
                      '(Net profit above is sales minus recorded expenses only.)',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Paid orders: ${day.paidOrderCount} · Open active orders: ${day.openOrderCount}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (day.byMethod.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final entry in day.byMethod.entries)
                            Chip(
                              label: Text('${entry.key}: ${peso(entry.value)}'),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed:
                          day.openOrderCount > 0 ? null : _openCloseDayDialog,
                      icon: const Icon(Icons.lock_clock),
                      label: Text(
                        day.openOrderCount > 0
                            ? 'Settle ${day.openOrderCount} Open Order(s) to Close Day'
                            : 'Close & Archive Day',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                'EXPENSES (${day.expenses.length})',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            if (day.expenses.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('No expenses recorded for today yet.'),
              )
            else
              for (final exp in day.expenses)
                ListTile(
                  dense: true,
                  title: Text(exp.description),
                  subtitle: Text('${exp.category} · by ${exp.recordedByName}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        peso(exp.amount),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => guarded(
                          context,
                          () => _store.deleteExpense(exp.id),
                        ),
                      ),
                    ],
                  ),
                ),
            const Divider(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                'ARCHIVED DAY CLOSINGS (${_store.archive.length})',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            if (_store.archive.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('No closed days archived yet.'),
              )
            else
              for (final rec in _store.archive)
                Card(
                  child: ListTile(
                    title: Text(
                      '${rec.closingDate} · Net ${peso(rec.netProfit)}',
                    ),
                    subtitle: Text(
                      'Sales: ${peso(rec.totalSales)} · Expenses: ${peso(rec.totalExpenses)} · Orders: ${rec.paidOrderCount}${rec.notes.isNotEmpty ? '\nNote: ${rec.notes}' : ''}',
                    ),
                    isThreeLine: rec.notes.isNotEmpty,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openClosingDetail(rec),
                  ),
                ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddExpenseDialog,
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
      ),
    );
  }
}