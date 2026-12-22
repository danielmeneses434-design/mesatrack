import 'package:flutter/foundation.dart';

import '../models/sales_models.dart';
import 'api_client.dart';

class SalesStore extends ChangeNotifier {
  final ApiClient _api = ApiClient.instance;

  CurrentDaySummary? currentDay;
  List<DayClosingRecord> archive = [];
  bool loading = true;
  String? error;

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      notifyListeners();
    }
    try {
      final data = await _api.get('/sales/summary');
      currentDay = CurrentDaySummary.fromJson(
          data['currentDay'] as Map<String, dynamic>);
      archive = ((data['archive'] as List?) ?? [])
          .map((e) => DayClosingRecord.fromJson(e as Map<String, dynamic>))
          .toList();
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> addExpense({
    required String description,
    required String category,
    required double amount,
  }) async {
    await _api.post('/sales/expenses', {
      'description': description.trim(),
      'category': category.trim(),
      'amount': amount,
    });
    await load(silent: true);
  }

  Future<void> deleteExpense(int id) async {
    await _api.delete('/sales/expenses/$id');
    await load(silent: true);
  }

  Future<ClosingDetail> loadClosing(int id) async {
    final data = await _api.get('/sales/closings/$id');
    return ClosingDetail.fromJson(data as Map<String, dynamic>);
  }

  Future<void> closeDay({String notes = ''}) async {
    await _api.post('/sales/close-day', {'notes': notes.trim()});
    await load(silent: true);
  }
}
