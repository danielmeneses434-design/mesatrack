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
  final ApiClient _api = ApiClient.instance;

  List<TableOrder> orders = [];
  bool loading = true;
  String? error;

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      notifyListeners();
    }
    try {
      final data = await _api.get('/orders');
      orders = ((data['orders'] as List?) ?? [])
          .map((e) => TableOrder.fromJson(e as Map<String, dynamic>))
          .toList();
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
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
    await _api.patch('/orders/$orderId/cancel');
    await load(silent: true);
  }

  Future<void> updateStatus(int orderId, String status) async {
    await _api.patch('/orders/$orderId/status', {'status': status});
    await load(silent: true);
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
