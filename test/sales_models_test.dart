import 'package:flutter_test/flutter_test.dart';

import 'package:mesatrack_app/models/sales_models.dart';

void main() {
  test('current day summary parses food cost and gross profit', () {
    final s = CurrentDaySummary.fromJson({
      'totalSales': 1000,
      'totalExpenses': 200,
      'netProfit': 800,
      'foodCost': 350.5,
      'grossProfit': 649.5,
      'paidOrderCount': 4,
      'openOrderCount': 0,
      'byMethod': {'Cash': 600, 'GCash': 400},
      'expenses': [],
    });
    expect(s.foodCost, 350.5);
    expect(s.grossProfit, 649.5);
    expect(s.byMethod['GCash'], 400);
  });

  test('old servers without food cost still parse', () {
    final r = DayClosingRecord.fromJson({
      'id': 1,
      'closingDate': '2026-12-16T00:00:00.000Z',
      'totalSales': 10,
      'totalExpenses': 1,
      'netProfit': 9,
      'paidOrderCount': 1,
    });
    expect(r.foodCost, 0);
    expect(r.closingDate, '2026-12-16');
  });

  test('closing detail parses orders and expenses', () {
    final d = ClosingDetail.fromJson({
      'orders': [
        {
          'id': 3,
          'tableNumber': 'T2',
          'status': 'paid',
          'total': 250,
          'paymentMethod': 'Cash',
          'items': [
            {'name': 'Sinigang', 'quantity': 2}
          ],
        }
      ],
      'expenses': [
        {'id': 1, 'description': 'Ice', 'category': 'Supplies', 'amount': 50}
      ],
    });
    expect(d.orders.single.items.single.quantity, 2);
    expect(d.expenses.single.amount, 50);
  });
}
