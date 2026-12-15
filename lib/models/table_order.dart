class OrderLineItem {
  final int id;
  final int orderId;
  final int menuItemId;
  final String name;
  final double unitPrice;
  final int quantity;
  final String notes;

  const OrderLineItem({
    required this.id,
    required this.orderId,
    required this.menuItemId,
    required this.name,
    required this.unitPrice,
    required this.quantity,
    required this.notes,
  });

  double get lineTotal => unitPrice * quantity;

  factory OrderLineItem.fromJson(Map<String, dynamic> j) => OrderLineItem(
        id: j['id'] as int,
        orderId: j['orderId'] as int,
        menuItemId: j['menuItemId'] as int,
        name: (j['name'] ?? '') as String,
        unitPrice: (j['unitPrice'] as num).toDouble(),
        quantity: (j['quantity'] ?? 1) as int,
        notes: (j['notes'] ?? '') as String,
      );
}

class TableOrder {
  final int id;
  final String tableNumber;
  final String notes;
  final String status;
  final int createdBy;
  final String createdByName;
  final double total;
  final List<OrderLineItem> items;

  const TableOrder({
    required this.id,
    required this.tableNumber,
    required this.notes,
    required this.status,
    required this.createdBy,
    required this.createdByName,
    required this.total,
    required this.items,
  });

  bool get canCancel => status == 'placed';

  factory TableOrder.fromJson(Map<String, dynamic> j) => TableOrder(
        id: j['id'] as int,
        tableNumber: (j['tableNumber'] ?? '') as String,
        notes: (j['notes'] ?? '') as String,
        status: (j['status'] ?? 'placed') as String,
        createdBy: (j['createdBy'] ?? 0) as int,
        createdByName: (j['createdByName'] ?? 'Staff') as String,
        total: (j['total'] as num?)?.toDouble() ?? 0,
        items: ((j['items'] as List?) ?? [])
            .map((e) => OrderLineItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
