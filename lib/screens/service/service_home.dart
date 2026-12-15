import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/menu_item.dart';
import '../../models/table_order.dart';
import '../../services/menu_store.dart';
import '../../services/order_store.dart';
import '../../widgets/role_scaffold.dart';
import '../../widgets/ui_helpers.dart';

class ServiceHome extends StatefulWidget {
  const ServiceHome({super.key});

  @override
  State<ServiceHome> createState() => _ServiceHomeState();
}

class _ServiceHomeState extends State<ServiceHome> {
  final OrderStore _orders = OrderStore();
  final MenuStore _menu = MenuStore();

  @override
  void initState() {
    super.initState();
    _orders.addListener(() => mounted ? setState(() {}) : null);
    _menu.addListener(() => mounted ? setState(() {}) : null);
    _reloadAll();
  }

  Future<void> _reloadAll() async {
    await Future.wait([_orders.load(), _menu.load()]);
  }

  @override
  void dispose() {
    _orders.dispose();
    _menu.dispose();
    super.dispose();
  }

  Future<void> _openNewOrderSheet() async {
    await _menu.load();
    if (!mounted) return;

    final availableMenu = _menu.items.where((m) => !m.soldOut).toList();
    if (availableMenu.isEmpty) {
      showSnack(context, 'No available dishes on the menu right now.');
      return;
    }

    final tableC = TextEditingController();
    final orderNotesC = TextEditingController();
    final Map<int, DraftOrderItem> cart = {};
    final formKey = GlobalKey<FormState>();

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final total = cart.values.fold<double>(
            0,
            (sum, d) => sum + d.unitPrice * d.quantity,
          );
          return Padding(
            padding: EdgeInsets.fromLTRB(
                16, 16, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
            child: Form(
              key: formKey,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.82,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('New Table Order',
                        style: Theme.of(ctx).textTheme.titleLarge),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: tableC,
                      decoration: const InputDecoration(
                        labelText: 'Table number / name',
                        hintText: 'e.g. Table 4 or Patio 2',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter a table number'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: orderNotesC,
                      decoration: const InputDecoration(
                        labelText: 'Order notes (optional)',
                        hintText: 'e.g. Serve drinks first, allergy note',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('Select Dishes',
                        style: Theme.of(ctx).textTheme.titleSmall),
                    const SizedBox(height: 6),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: availableMenu.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final MenuItem m = availableMenu[idx];
                          final DraftOrderItem? draft = cart[m.id];
                          final qty = draft?.quantity ?? 0;

                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(m.name),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${m.category} · ${peso(m.price)}'),
                                if (qty > 0) ...[
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    initialValue: draft!.notes,
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      labelText: 'Item note (e.g. less spicy)',
                                    ),
                                    onChanged: (val) => draft.notes = val,
                                  ),
                                ],
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: qty <= 0
                                      ? null
                                      : () {
                                          setSheet(() {
                                            if (qty == 1) {
                                              cart.remove(m.id);
                                            } else {
                                              draft!.quantity = qty - 1;
                                            }
                                          });
                                        },
                                ),
                                Text('$qty',
                                    style: Theme.of(ctx)
                                        .textTheme
                                        .titleMedium),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline),
                                  onPressed: () {
                                    setSheet(() {
                                      if (draft == null) {
                                        cart[m.id] = DraftOrderItem(
                                          menuItemId: m.id,
                                          name: m.name,
                                          unitPrice: m.price,
                                          quantity: 1,
                                        );
                                      } else {
                                        draft.quantity = qty + 1;
                                      }
                                    });
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total',
                            style: Theme.of(ctx).textTheme.titleMedium),
                        Text(peso(total),
                            style: Theme.of(ctx)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        if (!formKey.currentState!.validate()) return;
                        if (cart.isEmpty) {
                          showSnack(ctx, 'Add at least one dish to the order.');
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                      child: const Text('Place Order'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (submitted != true || !mounted) return;

    await guarded(
      context,
      () => _orders.createOrder(
        tableNumber: tableC.text,
        notes: orderNotesC.text,
        items: cart.values.toList(),
      ),
    );
  }

  Color _statusColor(BuildContext context, String status) {
    final scheme = Theme.of(context).colorScheme;
    switch (status) {
      case 'placed':
        return Colors.orange.shade800;
      case 'preparing':
        return Colors.blue.shade700;
      case 'ready':
        return Colors.green.shade700;
      case 'cancelled':
        return scheme.error;
      default:
        return scheme.primary;
    }
  }

  Widget _buildOrderCard(TableOrder order) {
    final statusColor = _statusColor(context, order.status);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${order.tableNumber} · Order #${order.id}',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Chip(
                  label: Text(
                    order.status.toUpperCase(),
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  side: BorderSide(color: statusColor),
                  backgroundColor: statusColor.withValues(alpha: 0.08),
                ),
              ],
            ),
            if (order.notes.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Order note: ${order.notes}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontStyle: FontStyle.italic,
                      )),
            ],
            const Divider(height: 16),
            for (final item in order.items) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text('${item.quantity}x ${item.name}'),
                  ),
                  Text(peso(item.lineTotal)),
                ],
              ),
              if (item.notes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 16, top: 2, bottom: 4),
                  child: Text('Note: ${item.notes}',
                      style: Theme.of(context).textTheme.bodySmall),
                ),
            ],
            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total: ${peso(order.total)}',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                if (order.canCancel)
                  OutlinedButton.icon(
                    onPressed: () async {
                      if (await confirm(
                            context,
                            'Cancel ${order.tableNumber} order?',
                            'This order is still Placed and will be marked as cancelled.',
                          ) &&
                          context.mounted) {
                        await guarded(
                            context, () => _orders.cancelOrder(order.id));
                      }
                    },
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancel Order'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_orders.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_orders.error != null) {
      body = ErrorRetry(message: _orders.error!, onRetry: _orders.load);
    } else if (_orders.orders.isEmpty) {
      body = const Center(
        child: Text('No table orders yet. Tap "New order" to take one.'),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _reloadAll,
        child: ListView.builder(
          padding: const EdgeInsets.only(top: 8, bottom: 88),
          itemCount: _orders.orders.length,
          itemBuilder: (_, idx) => _buildOrderCard(_orders.orders[idx]),
        ),
      );
    }

    return RoleScaffold(
      title: 'MesaTrack · Service',
      body: body,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewOrderSheet,
        icon: const Icon(Icons.add),
        label: const Text('New order'),
      ),
    );
  }
}
