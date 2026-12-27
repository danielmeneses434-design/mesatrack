import 'dart:async';

import 'package:flutter/material.dart';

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
    final text = Theme.of(context).textTheme;
    final error = Theme.of(context).colorScheme.error;
    final age = order.ageMinutes;
    // Late = waiting 10 minutes or more and not yet ready.
    final isLate = age != null && age >= 10 && order.status != 'ready';
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isLate ? error : statusStyle(order.status).$2,
          width: isLate ? 3 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(order.tableNumber,
                      style: text.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                ),
                StatusBadge(order.status),
              ],
            ),
            Text(
              [
                'Order #${order.id}',
                if (age != null) age == 0 ? 'just now' : 'waiting $age min',
                if (isLate) 'LATE',
              ].join(', '),
              style: text.bodyMedium?.copyWith(
                  color: isLate ? error : null,
                  fontWeight: isLate ? FontWeight.bold : null),
            ),
            if (order.notes.isNotEmpty) _note(order.notes),
            const Divider(height: 20),
            for (final item in order.items) ...[
              Text('${item.quantity} × ${item.name}', style: text.titleLarge),
              if (item.notes.isNotEmpty) _note(item.notes),
              const SizedBox(height: 6),
            ],
            const SizedBox(height: 8),
            if (order.status == 'placed')
              FilledButton.icon(
                onPressed: () => guarded(
                    context, () => _orders.updateStatus(order.id, 'preparing')),
                icon: const Icon(Icons.soup_kitchen),
                label: const Text('Start cooking'),
              )
            else if (order.status == 'preparing')
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.green.shade800),
                onPressed: () => guarded(
                    context, () => _orders.updateStatus(order.id, 'ready')),
                icon: const Icon(Icons.check_circle),
                label: const Text('Food is ready'),
              )
            else
              const Text('Waiting for the waiter to pick this up',
                  textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  /// Highlighted so allergy and cooking requests are not missed.
  Widget _note(String note) => Container(
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.all(8),
        color: Colors.amber.shade100,
        child: Text('Note: $note',
            style: const TextStyle(color: Colors.black, fontSize: 16)),
      );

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
          const ListTile(title: Text('Turn a dish off when it runs out.')),
          for (final MenuItem i in _menu.items)
            SwitchListTile(
              title: Text(i.name),
              subtitle: Text(i.soldOut ? 'Sold out' : 'Available'),
              secondary:
                  Icon(i.soldOut ? Icons.block : Icons.check_circle_outline),
              value: !i.soldOut,
              onChanged: (v) =>
                  guarded(context, () => _menu.setSoldOut(i.id, !v)),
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
        title: 'Kitchen',
        bottomBar: const TabNavBar([
          NavigationDestination(icon: Icon(Icons.receipt_long), label: 'Orders'),
          NavigationDestination(icon: Icon(Icons.restaurant_menu), label: 'Dishes'),
        ]),
        body: TabBarView(children: [_buildBoardTab(), _buildSoldOutTab()]),
      ),
    );
  }
}