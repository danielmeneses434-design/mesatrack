import 'package:flutter_test/flutter_test.dart';

import 'package:mesatrack_app/models/table_order.dart';

Map<String, dynamic> _order(String status, {String? createdAt}) => {
      'id': 7,
      'tableNumber': 'Table 4',
      'notes': 'Allergy: peanuts',
      'status': status,
      'readyNotified': false,
      'createdBy': 2,
      'createdByName': 'Maria',
      'createdAt': createdAt,
      'total': 250.0,
      'items': [
        {
          'id': 1,
          'orderId': 7,
          'menuItemId': 3,
          'name': 'Sinigang',
          'unitPrice': 125.0,
          'quantity': 2,
          'notes': 'less sour',
        },
      ],
      'payment': null,
    };

void main() {
  group('TableOrder', () {
    test('parses items, notes and line totals', () {
      final o = TableOrder.fromJson(_order('placed'));
      expect(o.tableNumber, 'Table 4');
      expect(o.items.single.notes, 'less sour');
      expect(o.items.single.lineTotal, 250.0);
      expect(o.payment, isNull);
    });

    test('parses createdAt when present and tolerates it missing', () {
      final withTime =
          TableOrder.fromJson(_order('placed', createdAt: '2026-12-16T02:30:00.000Z'));
      expect(withTime.createdAt, isNotNull);
      final without = TableOrder.fromJson(_order('placed'));
      expect(without.createdAt, isNull);
    });

    test('ticket age prefers the server clock over createdAt', () {
      final j = _order('placed', createdAt: '2020-01-01T00:00:00.000Z')
        ..['ageSeconds'] = 125;
      final o = TableOrder.fromJson(j);
      // createdAt is years ago, but the server said 125s, so it is ~2 minutes.
      expect(o.ageMinutes, 2);
    });

    test('ticket age falls back to createdAt, and is null with neither', () {
      final recent = DateTime.now().toUtc().subtract(const Duration(minutes: 12));
      final o = TableOrder.fromJson(_order('placed', createdAt: recent.toIso8601String()));
      expect(o.ageMinutes, inInclusiveRange(11, 12));
      expect(TableOrder.fromJson(_order('placed')).ageMinutes, isNull);
    });

    test('can only be cancelled while Placed', () {
      expect(TableOrder.fromJson(_order('placed')).canCancel, isTrue);
      for (final s in ['preparing', 'ready', 'served', 'paid', 'cancelled']) {
        expect(TableOrder.fromJson(_order(s)).canCancel, isFalse, reason: s);
      }
    });

    test('can only be paid once Served', () {
      expect(TableOrder.fromJson(_order('served')).canPay, isTrue);
      for (final s in ['placed', 'preparing', 'ready', 'paid', 'cancelled']) {
        expect(TableOrder.fromJson(_order(s)).canPay, isFalse, reason: s);
      }
    });
  });
}
