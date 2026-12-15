import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/menu_item.dart';
import '../../models/table_order.dart';
import '../../services/menu_store.dart';
import '../../services/order_store.dart';
import '../../widgets/role_scaffold.dart';
import '../../widgets/ui_helpers.dart';

class KitchenHome extends StatefulWidget {
  const KitchenHome({super.key});

  @override
  State<KitchenHome> createState() => _KitchenHomeState();
}

class _KitchenHomeState extends State<KitchenHome> {
  final OrderStore _orders = OrderStore();
  final MenuStore _menu = MenuStore();
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _orders.addListener(() => mounted ? setState(() {}) : null);
    _menu.addListener(() => mounted ? setState(() {}) : null);
    _initialLoad();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) {
        _orders.load(silent: true);
      }
    });
  }

  Future<void> _initialLoad() async {
    await Future.wait([_orders.load(), _menu.load()]);
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _orders.dispose();
    _menu.dispose();
    super.dispose();
  }

  Widget _buildBoardTab() {
    if (_orders.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_orders.error != null) {
      return ErrorRetry(message: _orders.error!, onRetry: () => _orders.load());
    }

    final activeOrders = _orders.orders
        .where((o) => o.status == 'placed' || o.status == 'preparing' || o.status == 'ready')
        .toList();

    if (activeOrders.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _orders.load(silent: true),
        child: ListView(
          children: const [
            SizedBox(height: 120),
            Center(child: Text('No active kitchen orders right now (auto-refreshes every 3s).')),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _orders.load(silent: true),
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 8, bottom: 32),
        itemCount: activeOrders.length,
        itemBuilder: (_, idx) {
          final TableOrder order = activeOrders[idx];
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
                      Chip(label: Text(order.status.toUpperCase())),
                    ],
                  ),
                  if (order.notes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('Order note: ${order.notes}',
                        style: const TextStyle(fontStyle: FontStyle.italic)),
                  ],
                  const Divider(height: 14),
                  for (final item in order.items) ...[
                    Text('${item.quantity}x ${item.name} (${peso(item.lineTotal)})'),
                    if (item.notes.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 14, bottom: 4),
                        child: Text('Note: ${item.notes}',
                            style: Theme.of(context).textTheme.bodySmall),
                      ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (order.status == 'placed')
                        FilledButton.icon(
                          onPressed: () => guarded(
                            context,
                            () => _orders.updateStatus(order.id, 'preparing'),
                          ),
                          icon: const Icon(Icons.soup_kitchen),
                          label: const Text('Start Preparing'),
                        ),
                      if (order.status == 'preparing')
                        FilledButton.icon(
                          onPressed: () => guarded(
                            context,
                            () => _orders.updateStatus(order.id, 'ready'),
                          ),
                          icon: const Icon(Icons.check_circle),
                          label: const Text('Mark Ready'),
                        ),
                      if (order.status == 'ready')
                        const Text('Waiting for waiter pickup'),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSoldOutTab() {
    if (_menu.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_menu.error != null) {
      return ErrorRetry(message: _menu.error!, onRetry: _menu.load);
    }
    return RefreshIndicator(
      onRefresh: _menu.load,
      child: ListView(
        children: [
          for (final MenuItem i in _menu.items)
            SwitchListTile(
              title: Text(i.name),
              subtitle: Text('${i.category} · ${peso(i.price)}'),
              secondary: Icon(i.soldOut ? Icons.block : Icons.check_circle_outline),
              value: i.soldOut,
              onChanged: (v) => guarded(context, () => _menu.setSoldOut(i.id, v)),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: RoleScaffold(
        title: 'MesaTrack · Kitchen',
        bottom: TabBar(
          labelColor: Theme.of(context).colorScheme.onPrimary,
          unselectedLabelColor:
              Theme.of(context).colorScheme.onPrimary.withValues(alpha: 0.7),
          indicatorColor: Theme.of(context).colorScheme.onPrimary,
          tabs: const [
            Tab(icon: Icon(Icons.receipt_long), text: 'Order Board'),
            Tab(icon: Icon(Icons.block), text: 'Sold Out'),
          ],
        ),
        body: TabBarView(children: [_buildBoardTab(), _buildSoldOutTab()]),
      ),
    );
  }
}
