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

  Future<void> load() async {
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
    await load();
  }

  Future<void> cancelOrder(int orderId) async {
    await _api.patch('/orders/$orderId/cancel');
    await load();
  }
}
