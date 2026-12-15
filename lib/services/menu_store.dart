import 'package:flutter/foundation.dart';

import '../models/menu_item.dart';
import 'api_client.dart';

/// Loads and edits the menu. Each screen that needs the menu owns one.
class MenuStore extends ChangeNotifier {
  final ApiClient _api = ApiClient.instance;

  List<MenuItem> items = [];
  bool loading = true;
  String? error;

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      notifyListeners();
    }
    try {
      final data = await _api.get('/menu');
      items = (data['items'] as List)
          .map((e) => MenuItem.fromJson(e as Map<String, dynamic>))
          .toList();
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> add(String name, String category, double price) async {
    await _api.post('/menu', {'name': name, 'category': category, 'price': price});
    await load(silent: true);
  }

  Future<void> edit(int id, String name, String category, double price) async {
    await _api.patch('/menu/$id', {'name': name, 'category': category, 'price': price});
    await load(silent: true);
  }

  Future<void> setSoldOut(int id, bool soldOut) async {
    await _api.patch('/menu/$id/sold-out', {'soldOut': soldOut});
    await load(silent: true);
  }

  Future<void> remove(int id) async {
    await _api.delete('/menu/$id');
    await load(silent: true);
  }

  /// Items grouped by category, in category order.
  Map<String, List<MenuItem>> get byCategory {
    final map = <String, List<MenuItem>>{};
    for (final i in items) {
      map.putIfAbsent(i.category, () => []).add(i);
    }
    return map;
  }
}
