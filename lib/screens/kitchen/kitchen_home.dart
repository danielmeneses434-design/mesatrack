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
  // Only download active tickets, not paid/cancelled ones, every 3 seconds.
  final OrderStore _orders = OrderStore(statusFilter: 'placed,preparing,ready');
  final MenuStore _menu = MenuStore();
  Timer? _pollTimer;
  bool _isPolling = false;

  void _handleStoreUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _orders.addListener(_handleStoreUpdate);
    _menu.addListener(_handleStoreUpdate);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _initialLoad();
      _pollTimer = Timer.periodic(
        const Duration(seconds: 3),
        (_) => _pollOrders(),
      );
    });
  }

  Future<void> _initialLoad() async {
    if (_isPolling) return;
    _isPolling = true;
    try {
      await Future.wait([_orders.load(), _menu.load()]);
    } finally {
      _isPolling = false;
    }
  }

  Future<void> _pollOrders() async {
    if (!mounted || _isPolling) return;
    _isPolling = true;
    try {
      await _orders.load(silent: true);
    } finally {
      _isPolling = false;
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _orders.removeListener(_handleStoreUpdate);
    _menu.removeListener(_handleStoreUpdate);
    _orders.dispose();
    _menu.dispose();
    super.dispose();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'placed':
        return Colors.orange.shade800;
      case 'preparing':
        return Colors.blue.shade700;
      default:
        return Colors.green.shade700;
    }
  }

  Widget _buildBoardTab() {
    if (_orders.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_orders.error != null) {
      return ErrorRetry(message: _orders.error!, onRetry: () => _orders.load());
    }

    // Server already sorts active tickets oldest-first.
    final activeOrders = _orders.orders
        .where((o) =>
            o.status == 'placed' ||
            o.status == 'preparing' ||
            o.status == 'ready')
        .toList();

    final banner = _orders.connectionLost
        ? Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.errorContainer,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Text('Connection lost. Showing the last update, retrying…',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          )
        : const SizedBox.shrink();

    if (activeOrders.isEmpty) {
      return Column(
        children: [
          banner,
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _orders.load(silent: true),
              child: const EmptyState(
                icon: Icons.soup_kitchen_outlined,
                message:
                    'No active kitchen orders right now.\nThis board refreshes every 3 seconds.',
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        banner,
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _orders.load(silent: true),
            child: ListView.builder(
              padding: const EdgeInsets.only(top: 8, bottom: 32),
              itemCount: activeOrders.length,
              itemBuilder: (_, idx) => _buildTicket(activeOrders[idx]),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTicket(TableOrder order) {
    final age = order.ageMinutes;
    // Late = waiting more than 10 minutes and not yet ready.
    final isLate = age != null && age >= 10 && order.status != 'ready';
    final color = _statusColor(order.status);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isLate
              ? Theme.of(context).colorScheme.error
              : color.withValues(alpha: 0.35),
          width: isLate ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${order.tableNumber} · Order #${order.id}',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                Chip(
                  label: Text(
                    order.status.toUpperCase(),
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 12),
                  ),
                  side: BorderSide(color: color),
                  backgroundColor: color.withValues(alpha: 0.08),
                ),
              ],
            ),
            if (age != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  children: [
                    Icon(Icons.schedule,
                        size: 16,
                        color: isLate
                            ? Theme.of(context).colorScheme.error
                            : null),
                    const SizedBox(width: 4),
                    Text(
                      age == 0 ? 'Just now' : '$age min ago',
                      style: TextStyle(
                        fontWeight:
                            isLate ? FontWeight.bold : FontWeight.normal,
                        color: isLate
                            ? Theme.of(context).colorScheme.error
                            : null,
                      ),
                    ),
                    Text(' · by ${order.createdByName}'),
                  ],
                ),
              ),
            if (order.notes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Order note: ${order.notes}',
                  style: const TextStyle(fontStyle: FontStyle.italic)),
            ],
            const Divider(height: 14),
            // Kitchen tickets show quantities and notes only (no prices).
            for (final item in order.items) ...[
              Text('${item.quantity}x ${item.name}',
                  style: Theme.of(context).textTheme.bodyLarge),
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
              secondary:
                  Icon(i.soldOut ? Icons.block : Icons.check_circle_outline),
              value: i.soldOut,
              onChanged: (v) =>
                  guarded(context, () => _menu.setSoldOut(i.id, v)),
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