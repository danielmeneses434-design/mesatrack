import 'package:flutter/foundation.dart';

import '../models/cost_models.dart';
import 'api_client.dart';

class CostStore extends ChangeNotifier {
  final ApiClient _api = ApiClient.instance;

  List<IngredientItem> ingredients = [];
  List<DishCostSummary> dishes = [];
  bool loading = true;
  String? error;

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      loading = true;
      notifyListeners();
    }
    try {
      final results = await Future.wait([
        _api.get('/costs/ingredients'),
        _api.get('/costs/dishes'),
      ]);
      ingredients = ((results[0]['ingredients'] as List?) ?? [])
          .map((e) => IngredientItem.fromJson(e as Map<String, dynamic>))
          .toList();
      dishes = ((results[1]['dishes'] as List?) ?? [])
          .map((e) => DishCostSummary.fromJson(e as Map<String, dynamic>))
          .toList();
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> addIngredient(String name, String unit, double unitCost) async {
    await _api.post('/costs/ingredients', {
      'name': name.trim(),
      'unit': unit.trim(),
      'unitCost': unitCost,
    });
    await load(silent: true);
  }

  Future<void> updateIngredientCost(int id, double unitCost) async {
    await _api.patch('/costs/ingredients/$id', {'unitCost': unitCost});
    await load(silent: true);
  }

  Future<void> deleteIngredient(int id) async {
    await _api.delete('/costs/ingredients/$id');
    await load(silent: true);
  }

  Future<void> setDishIngredient(int menuItemId, int ingredientId, double quantityUsed) async {
    await _api.post('/costs/dishes/$menuItemId/ingredients', {
      'ingredientId': ingredientId,
      'quantityUsed': quantityUsed,
    });
    await load(silent: true);
  }

  Future<void> removeDishIngredient(int menuItemId, int ingredientId) async {
    await _api.delete('/costs/dishes/$menuItemId/ingredients/$ingredientId');
    await load(silent: true);
  }
}
