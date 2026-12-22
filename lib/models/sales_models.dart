class ExpenseEntry {
  final int id;
  final String description;
  final String category;
  final double amount;
  final String recordedByName;

  const ExpenseEntry({
    required this.id,
    required this.description,
    required this.category,
    required this.amount,
    required this.recordedByName,
  });

  factory ExpenseEntry.fromJson(Map<String, dynamic> j) => ExpenseEntry(
        id: j['id'] as int,
        description: (j['description'] ?? '') as String,
        category: (j['category'] ?? 'Supplies') as String,
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        recordedByName: (j['recordedByName'] ?? 'Owner') as String,
      );
}

class DayClosingRecord {
  final int id;
  final String closingDate;
  final double totalSales;
  final double totalExpenses;
  final double netProfit;
  final double foodCost;
  final int paidOrderCount;
  final String notes;
  final String closedByName;

  const DayClosingRecord({
    required this.id,
    required this.closingDate,
    required this.totalSales,
    required this.totalExpenses,
    required this.netProfit,
    this.foodCost = 0,
    required this.paidOrderCount,
    required this.notes,
    required this.closedByName,
  });

  factory DayClosingRecord.fromJson(Map<String, dynamic> j) => DayClosingRecord(
        id: j['id'] as int,
        closingDate: (j['closingDate'] ?? '').toString().split('T').first,
        totalSales: (j['totalSales'] as num?)?.toDouble() ?? 0,
        totalExpenses: (j['totalExpenses'] as num?)?.toDouble() ?? 0,
        netProfit: (j['netProfit'] as num?)?.toDouble() ?? 0,
        foodCost: (j['foodCost'] as num?)?.toDouble() ?? 0,
        paidOrderCount: (j['paidOrderCount'] as num?)?.toInt() ?? 0,
        notes: (j['notes'] ?? '') as String,
        closedByName: (j['closedByName'] ?? 'Owner') as String,
      );
}

class CurrentDaySummary {
  final double totalSales;
  final double totalExpenses;
  final double netProfit;
  final double foodCost;
  final double grossProfit;
  final int paidOrderCount;
  final int openOrderCount;
  final Map<String, double> byMethod;
  final List<ExpenseEntry> expenses;

  const CurrentDaySummary({
    required this.totalSales,
    required this.totalExpenses,
    required this.netProfit,
    this.foodCost = 0,
    this.grossProfit = 0,
    required this.paidOrderCount,
    required this.openOrderCount,
    required this.byMethod,
    required this.expenses,
  });

  factory CurrentDaySummary.fromJson(Map<String, dynamic> j) {
    final rawMethods = (j['byMethod'] as Map<String, dynamic>?) ?? {};
    final parsedMethods = <String, double>{
      for (final e in rawMethods.entries)
        e.key: (e.value as num?)?.toDouble() ?? 0,
    };
    return CurrentDaySummary(
      totalSales: (j['totalSales'] as num?)?.toDouble() ?? 0,
      totalExpenses: (j['totalExpenses'] as num?)?.toDouble() ?? 0,
      netProfit: (j['netProfit'] as num?)?.toDouble() ?? 0,
      foodCost: (j['foodCost'] as num?)?.toDouble() ?? 0,
      grossProfit: (j['grossProfit'] as num?)?.toDouble() ?? 0,
      paidOrderCount: (j['paidOrderCount'] as num?)?.toInt() ?? 0,
      openOrderCount: (j['openOrderCount'] as num?)?.toInt() ?? 0,
      byMethod: parsedMethods,
      expenses: ((j['expenses'] as List?) ?? [])
          .map((e) => ExpenseEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ClosedOrderLine {
  final String name;
  final int quantity;
  const ClosedOrderLine(this.name, this.quantity);
}

class ClosedOrder {
  final int id;
  final String tableNumber;
  final String status;
  final double total;
  final String paymentMethod;
  final List<ClosedOrderLine> items;

  const ClosedOrder({
    required this.id,
    required this.tableNumber,
    required this.status,
    required this.total,
    required this.paymentMethod,
    required this.items,
  });

  factory ClosedOrder.fromJson(Map<String, dynamic> j) => ClosedOrder(
        id: j['id'] as int,
        tableNumber: (j['tableNumber'] ?? '') as String,
        status: (j['status'] ?? '') as String,
        total: (j['total'] as num?)?.toDouble() ?? 0,
        paymentMethod: (j['paymentMethod'] ?? '') as String,
        items: ((j['items'] as List?) ?? [])
            .map((e) => ClosedOrderLine(
                  ((e as Map<String, dynamic>)['name'] ?? '') as String,
                  (e['quantity'] as num?)?.toInt() ?? 0,
                ))
            .toList(),
      );
}

/// Everything archived in one closed day (drill-down).
class ClosingDetail {
  final List<ClosedOrder> orders;
  final List<ExpenseEntry> expenses;
  const ClosingDetail({required this.orders, required this.expenses});

  factory ClosingDetail.fromJson(Map<String, dynamic> j) => ClosingDetail(
        orders: ((j['orders'] as List?) ?? [])
            .map((e) => ClosedOrder.fromJson(e as Map<String, dynamic>))
            .toList(),
        expenses: ((j['expenses'] as List?) ?? [])
            .map((e) => ExpenseEntry.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
