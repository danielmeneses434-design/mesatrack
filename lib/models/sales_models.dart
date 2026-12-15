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
  final int paidOrderCount;
  final String notes;
  final String closedByName;

  const DayClosingRecord({
    required this.id,
    required this.closingDate,
    required this.totalSales,
    required this.totalExpenses,
    required this.netProfit,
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
        paidOrderCount: (j['paidOrderCount'] as num?)?.toInt() ?? 0,
        notes: (j['notes'] ?? '') as String,
        closedByName: (j['closedByName'] ?? 'Owner') as String,
      );
}

class CurrentDaySummary {
  final double totalSales;
  final double totalExpenses;
  final double netProfit;
  final int paidOrderCount;
  final int openOrderCount;
  final Map<String, double> byMethod;
  final List<ExpenseEntry> expenses;

  const CurrentDaySummary({
    required this.totalSales,
    required this.totalExpenses,
    required this.netProfit,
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
      paidOrderCount: (j['paidOrderCount'] as num?)?.toInt() ?? 0,
      openOrderCount: (j['openOrderCount'] as num?)?.toInt() ?? 0,
      byMethod: parsedMethods,
      expenses: ((j['expenses'] as List?) ?? [])
          .map((e) => ExpenseEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
