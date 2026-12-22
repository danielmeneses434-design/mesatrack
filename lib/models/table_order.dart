class OrderPaymentInfo {
  final int id;
  final double totalAmount;
  final double amountTendered;
  final double changeAmount;
  final String paymentMethod;

  const OrderPaymentInfo({
    required this.id,
    required this.totalAmount,
    required this.amountTendered,
    required this.changeAmount,
    required this.paymentMethod,
  });

  factory OrderPaymentInfo.fromJson(Map<String, dynamic> j) => OrderPaymentInfo(
        id: j['id'] as int,
        totalAmount: (j['totalAmount'] as num?)?.toDouble() ?? 0,
        amountTendered: (j['amountTendered'] as num?)?.toDouble() ?? 0,
        changeAmount: (j['changeAmount'] as num?)?.toDouble() ?? 0,
        paymentMethod: (j['paymentMethod'] ?? 'Cash') as String,
      );
}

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
  final bool readyNotified;
  final int createdBy;
  final String createdByName;
  final DateTime? createdAt;

  /// Age in seconds as measured by the server when this order was fetched.
  final int? ageSeconds;

  /// Local time the response arrived, so the age can keep counting up.
  final DateTime? fetchedAt;
  final double total;
  final List<OrderLineItem> items;
  final OrderPaymentInfo? payment;

  const TableOrder({
    required this.id,
    required this.tableNumber,
    required this.notes,
    required this.status,
    required this.readyNotified,
    required this.createdBy,
    required this.createdByName,
    this.createdAt,
    this.ageSeconds,
    this.fetchedAt,
    required this.total,
    required this.items,
    this.payment,
  });

  /// Whole minutes since the order was placed. Uses the server's clock when it
  /// sent one (immune to a wrong phone clock), else falls back to createdAt.
  int? get ageMinutes {
    if (ageSeconds != null) {
      final extra = fetchedAt == null
          ? 0
          : DateTime.now().difference(fetchedAt!).inSeconds;
      return ((ageSeconds! + (extra < 0 ? 0 : extra)) ~/ 60);
    }
    final t = createdAt;
    if (t == null) return null;
    final m = DateTime.now().difference(t).inMinutes;
    return m < 0 ? 0 : m;
  }

  bool get canCancel => status == 'placed';
  /// Bills can only be settled once the food has been served.
  bool get canPay => status == 'served';

  factory TableOrder.fromJson(Map<String, dynamic> j) => TableOrder(
        id: j['id'] as int,
        tableNumber: (j['tableNumber'] ?? '') as String,
        notes: (j['notes'] ?? '') as String,
        status: (j['status'] ?? 'placed') as String,
        readyNotified: (j['readyNotified'] ?? false) as bool,
        createdBy: (j['createdBy'] ?? 0) as int,
        createdByName: (j['createdByName'] ?? 'Staff') as String,
        ageSeconds: (j['ageSeconds'] as num?)?.toInt(),
        fetchedAt: DateTime.now(),
        createdAt: DateTime.tryParse((j['createdAt'] ?? '').toString())?.toLocal(),
        total: (j['total'] as num?)?.toDouble() ?? 0,
        items: ((j['items'] as List?) ?? [])
            .map((e) => OrderLineItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        payment: j['payment'] is Map<String, dynamic>
            ? OrderPaymentInfo.fromJson(j['payment'] as Map<String, dynamic>)
            : null,
      );
}
