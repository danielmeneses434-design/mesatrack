import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../models/menu_item.dart';
import '../../models/table_order.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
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
  Timer? _pollTimer;
  bool _showingReadyDialog = false;
  String _filter = 'active'; // active | served | paid | all

  /// Ready orders this device has already alerted about. Tracked locally so a
  /// failed acknowledge call can never re-open the dialog in a loop.
  final Set<int> _alerted = {};

  @override
  void initState() {
    super.initState();
    _orders.addListener(_onOrdersChanged);
    _menu.addListener(() => mounted ? setState(() {}) : null);
    _reloadAll();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) {
        _orders.load(silent: true);
      }
    });
  }

  void _onOrdersChanged() {
    if (!mounted) return;
    setState(() {});
    _checkReadyAlerts();
  }

  Future<void> _checkReadyAlerts() async {
    if (_showingReadyDialog || !mounted) return;
    final myId = context.read<AuthService>().uid;

    final newlyReady = _orders.orders
        .where((o) => o.status == 'ready' && !_alerted.contains(o.id))
        .toList();
    if (newlyReady.isEmpty) return;

    // Mark as seen up front: whatever happens next, we alert only once.
    _alerted.addAll(newlyReady.map((o) => o.id));

    // Pop-up for the waiter who took the order; a quiet note for the others.
    final mine =
        newlyReady.where((o) => o.createdBy == myId && !o.readyNotified).toList();
    final others =
        newlyReady.where((o) => o.createdBy != myId && !o.readyNotified).toList();

    if (others.isNotEmpty) {
      final names = others.map((o) => o.tableNumber).join(', ');
      showSnack(context, 'Ready for pickup: $names');
    }
    if (mine.isEmpty) return;

    _showingReadyDialog = true;
    SystemSound.play(SystemSoundType.alert);
    HapticFeedback.heavyImpact();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.notifications_active, size: 36),
        title: const Text('Order Ready for Pickup!'),
        content: Text(
          mine.length == 1
              ? '${mine.first.tableNumber} (Order #${mine.first.id}) is READY. Please collect it from the kitchen.'
              : 'These orders are READY:\n${mine.map((o) => '• ${o.tableNumber} (#${o.id})').join('\n')}',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
    _showingReadyDialog = false;

    // Best-effort acknowledge. A failure here is harmless (no repeat alert).
    for (final o in mine) {
      try {
        await _orders.acknowledgeReady(o.id);
      } on ApiException {
        // ignore
      }
    }
  }

  Future<void> _reloadAll() async {
    await Future.wait([_orders.load(), _menu.load()]);
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _orders.removeListener(_onOrdersChanged);
    _orders.dispose();
    _menu.dispose();
    super.dispose();
  }

  Future<void> _openNewOrderSheet() async {
    await _menu.load(silent: true);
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
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final MenuItem m = availableMenu[idx];
                          final DraftOrderItem? draft = cart[m.id];
                          final qty = draft?.quantity ?? 0;

                          return ListTile(
                            key: ValueKey('dish-${m.id}'),
                            contentPadding: EdgeInsets.zero,
                            title: Text(m.name),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${m.category} · ${peso(m.price)}'),
                                if (qty > 0) ...[
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    key: ValueKey('note-${m.id}'),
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

  // Part 5: Billing & Payment modal (calculates change & records payment)
  Future<void> _openPaymentDialog(TableOrder order) async {
    final tenderedC = TextEditingController(text: order.total.toStringAsFixed(2));
    String method = 'Cash';
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          final parsed = double.tryParse(tenderedC.text.trim()) ?? 0;
          final change = (parsed - order.total) >= 0 ? (parsed - order.total) : 0.0;
          return AlertDialog(
            title: Text('Bill · ${order.tableNumber} (#${order.id})'),
            content: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final item in order.items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('${item.quantity}x ${item.name}'),
                            Text(peso(item.lineTotal)),
                          ],
                        ),
                      ),
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Due',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        Text(peso(order.total),
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: method,
                      decoration: const InputDecoration(labelText: 'Payment method'),
                      items: const [
                        DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                        DropdownMenuItem(value: 'GCash', child: Text('GCash')),
                        DropdownMenuItem(value: 'Card', child: Text('Card')),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialog(() => method = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        ActionChip(
                          label: const Text('Exact'),
                          onPressed: () => setDialog(() =>
                              tenderedC.text = order.total.toStringAsFixed(2)),
                        ),
                        for (final amt in const [500, 1000])
                          if (amt >= order.total)
                            ActionChip(
                              label: Text(peso(amt)),
                              onPressed: () => setDialog(() =>
                                  tenderedC.text = amt.toStringAsFixed(2)),
                            ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: tenderedC,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Amount tendered',
                        prefixText: '₱ ',
                      ),
                      onChanged: (_) => setDialog(() {}),
                      validator: (v) {
                        final n = double.tryParse((v ?? '').trim());
                        if (n == null || n < order.total) {
                          return 'Must be at least ${peso(order.total)}';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Change'),
                        Text(
                          peso(change),
                          style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(ctx).colorScheme.primary,
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(110, 40)),
                onPressed: () {
                  if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
                },
                child: const Text('Record Payment'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed != true || !mounted) return;
    final tendered = double.parse(tenderedC.text.trim());
    final paid = await guarded(
      context,
      () => _orders.recordPayment(
        orderId: order.id,
        amountTendered: tendered,
        paymentMethod: method,
      ),
    );
    if (paid && mounted) await _showReceipt(order, tendered, method);
  }

  /// Simple on-screen receipt shown right after a payment is recorded.
  Future<void> _showReceipt(TableOrder order, double tendered, String method) {
    final change = tendered - order.total;
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.check_circle,
            size: 40, color: Colors.green.shade700),
        title: const Text('Payment recorded'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${order.tableNumber} · Order #${order.id}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const Divider(height: 16),
              for (final item in order.items)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text('${item.quantity}x ${item.name}')),
                    Text(peso(item.lineTotal)),
                  ],
                ),
              const Divider(height: 16),
              _receiptRow('Total', peso(order.total), bold: true),
              _receiptRow('Paid via', method),
              _receiptRow('Tendered', peso(tendered)),
              _receiptRow('Change', peso(change < 0 ? 0 : change), bold: true),
            ],
          ),
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(88, 40)),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _receiptRow(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label),
            Text(value,
                style: TextStyle(
                    fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
          ],
        ),
      );

  bool _matchesFilter(TableOrder o) {
    switch (_filter) {
      case 'active':
        return const {'placed', 'preparing', 'ready'}.contains(o.status);
      case 'served':
        return o.status == 'served';
      case 'paid':
        return o.status == 'paid' || o.status == 'cancelled';
      default:
        return true;
    }
  }

  Widget _buildFilterBar() {
    int count(bool Function(TableOrder) t) => _orders.orders.where(t).length;
    final items = <(String, String, int)>[
      ('active', 'Active', count((o) => const {'placed', 'preparing', 'ready'}.contains(o.status))),
      ('served', 'To pay', count((o) => o.status == 'served')),
      ('paid', 'Done', count((o) => o.status == 'paid' || o.status == 'cancelled')),
      ('all', 'All', _orders.orders.length),
    ];
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          for (final (key, label, n) in items)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('$label ($n)'),
                selected: _filter == key,
                onSelected: (_) => setState(() => _filter = key),
              ),
            ),
        ],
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
      case 'paid':
        return Colors.teal.shade700;
      case 'cancelled':
        return scheme.error;
      default:
        return scheme.primary;
    }
  }

  Widget _buildOrderCard(TableOrder order) {
    final statusColor = _statusColor(context, order.status);
    final isReady = order.status == 'ready';
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      shape: isReady
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: statusColor, width: 2),
            )
          : null,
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
            if (order.payment != null) ...[
              const SizedBox(height: 6),
              Text(
                'Paid via ${order.payment!.paymentMethod} · Tendered ${peso(order.payment!.amountTendered)} · Change ${peso(order.payment!.changeAmount)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const Divider(height: 16),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              runSpacing: 8,
              children: [
                Text('Total: ${peso(order.total)}',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (order.canCancel)
                      OutlinedButton.icon(
                        onPressed: () async {
                          if (await confirm(
                                context,
                                'Cancel ${order.tableNumber} order?',
                                'This order is still Placed and will be marked as cancelled.',
                              ) &&
                              mounted) {
                            await guarded(
                                context, () => _orders.cancelOrder(order.id));
                          }
                        },
                        icon: const Icon(Icons.cancel_outlined),
                        label: const Text('Cancel'),
                      ),
                    if (order.status == 'ready') ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => guarded(
                          context,
                          () => _orders.updateStatus(order.id, 'served'),
                        ),
                        icon: const Icon(Icons.room_service),
                        label: const Text('Mark Served'),
                      ),
                    ],
                    if (order.canPay) ...[
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(100, 38),
                        ),
                        onPressed: () => _openPaymentDialog(order),
                        icon: const Icon(Icons.payments),
                        label: const Text('Pay Bill'),
                      ),
                    ],
                  ],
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
      body = ErrorRetry(message: _orders.error!, onRetry: () => _orders.load());
    } else if (_orders.orders.isEmpty) {
      body = RefreshIndicator(
        onRefresh: _reloadAll,
        child: const EmptyState(
          icon: Icons.table_restaurant_outlined,
          message: 'No table orders yet.\nTap "New order" to take one.',
        ),
      );
    } else {
      final visible = _orders.orders.where(_matchesFilter).toList();
      body = Column(
        children: [
          _buildFilterBar(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _reloadAll,
              child: visible.isEmpty
                  ? const EmptyState(
                      icon: Icons.inbox_outlined,
                      message: 'Nothing in this list right now.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(top: 4, bottom: 88),
                      itemCount: visible.length,
                      itemBuilder: (_, idx) => _buildOrderCard(visible[idx]),
                    ),
            ),
          ),
        ],
      );
    }

    if (_orders.connectionLost) {
      body = Column(
        children: [
          Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.errorContainer,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
            child: Text('Connection lost. Showing the last update, retrying…',
                style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(child: body),
        ],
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
