import 'package:flutter/foundation.dart';

import '../models/table_order.dart';
import 'api_client.dart';

class DraftOrderItem {
  final int menuItemId;
  final String name;
  final double unitPrice;
  int quantity;
  String notes;

  DraftOrderItem({
    required this.menuItemId,
    required this.name,
    required this.unitPrice,
    this.quantity = 1,
    this.notes = '',
  });
}

class OrderStore extends ChangeNotifier {
  /// [statusFilter] e.g. 'placed,preparing,ready' (kitchen) or null for all.
  OrderStore({this.statusFilter});

  final String? statusFilter;
  final ApiClient _api = ApiClient.instance;

  List<TableOrder> orders = [];
  bool loading = true;
  String? error;

  /// True when a background refresh failed but we still have older data on
  /// screen. The UI shows a small "reconnecting" banner instead of blanking.
  bool connectionLost = false;

  bool _hasLoadedOnce = false;
  bool _inFlight = false;
  bool _reloadQueued = false;
  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> load({bool silent = false}) async {
    // Never run two requests at once (slow responses must not pile up). If one
    // is running, remember to refresh again right after it finishes.
    if (_inFlight) {
      _reloadQueued = true;
      return;
    }
    _inFlight = true;
    if (!silent) {
      loading = true;
      notifyListeners();
    }
    try {
      final data = await _api.get(
        '/orders',
        query: statusFilter == null ? null : {'status': statusFilter!},
      );
      orders = ((data['orders'] as List?) ?? [])
          .map((e) => TableOrder.fromJson(e as Map<String, dynamic>))
          .toList();
      error = null;
      connectionLost = false;
      _hasLoadedOnce = true;
    } on ApiException catch (e) {
      if (_hasLoadedOnce && !e.isUnauthorized) {
        connectionLost = true; // keep showing the last good board
      } else {
        error = e.message;
      }
    } finally {
      _inFlight = false;
    }
    loading = false;
    notifyListeners();
    if (_reloadQueued) {
      _reloadQueued = false;
      await load(silent: true);
    }
  }

  Future<void> createOrder({
    required String tableNumber,
    required String notes,
    required List<DraftOrderItem> items,
  }) async {
    await _api.post('/orders', {
      'tableNumber': tableNumber.trim(),
      'notes': notes.trim(),
      'items': [
        for (final i in items)
          {
            'menuItemId': i.menuItemId,
            'quantity': i.quantity,
            'notes': i.notes.trim(),
          },
      ],
    });
    await load(silent: true);
  }

  Future<void> cancelOrder(int orderId) async {
    try {
      await _api.patch('/orders/$orderId/cancel');
    } finally {
      await load(silent: true);
    }
  }

  Future<void> updateStatus(int orderId, String status) async {
    try {
      await _api.patch('/orders/$orderId/status', {'status': status});
    } finally {
      await load(silent: true);
    }
  }

  Future<void> acknowledgeReady(int orderId) async {
    await _api.patch('/orders/$orderId/ack-ready');
    await load(silent: true);
  }

  Future<void> recordPayment({
    required int orderId,
    required double amountTendered,
    required String paymentMethod,
  }) async {
    await _api.post('/orders/$orderId/pay', {
      'amountTendered': amountTendered,
      'paymentMethod': paymentMethod,
    });
    await load(silent: true);
  }
}
