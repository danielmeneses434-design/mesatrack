class IngredientItem {
  final int id;
  final String name;
  final String unit;
  final double unitCost;

  const IngredientItem({
    required this.id,
    required this.name,
    required this.unit,
    required this.unitCost,
  });

  factory IngredientItem.fromJson(Map<String, dynamic> j) => IngredientItem(
        id: j['id'] as int,
        name: (j['name'] ?? '') as String,
        unit: (j['unit'] ?? 'unit') as String,
        unitCost: (j['unitCost'] as num?)?.toDouble() ?? 0,
      );
}

class DishRecipeLine {
  final int ingredientId;
  final String name;
  final String unit;
  final double unitCost;
  final double quantityUsed;
  final double lineCost;

  const DishRecipeLine({
    required this.ingredientId,
    required this.name,
    required this.unit,
    required this.unitCost,
    required this.quantityUsed,
    required this.lineCost,
  });

  factory DishRecipeLine.fromJson(Map<String, dynamic> j) => DishRecipeLine(
        ingredientId: j['ingredientId'] as int,
        name: (j['name'] ?? '') as String,
        unit: (j['unit'] ?? 'unit') as String,
        unitCost: (j['unitCost'] as num?)?.toDouble() ?? 0,
        quantityUsed: (j['quantityUsed'] as num?)?.toDouble() ?? 0,
        lineCost: (j['lineCost'] as num?)?.toDouble() ?? 0,
      );
}

class DishCostSummary {
  final int menuItemId;
  final String name;
  final String category;
  final double price;
  final bool soldOut;
  final double dishCost;
  final double profit;
  final double marginPct;
  final List<DishRecipeLine> ingredients;

  const DishCostSummary({
    required this.menuItemId,
    required this.name,
    required this.category,
    required this.price,
    required this.soldOut,
    required this.dishCost,
    required this.profit,
    required this.marginPct,
    required this.ingredients,
  });

  factory DishCostSummary.fromJson(Map<String, dynamic> j) => DishCostSummary(
        menuItemId: j['menuItemId'] as int,
        name: (j['name'] ?? '') as String,
        category: (j['category'] ?? 'Mains') as String,
        price: (j['price'] as num?)?.toDouble() ?? 0,
        soldOut: (j['soldOut'] ?? false) as bool,
        dishCost: (j['dishCost'] as num?)?.toDouble() ?? 0,
        profit: (j['profit'] as num?)?.toDouble() ?? 0,
        marginPct: (j['marginPct'] as num?)?.toDouble() ?? 0,
        ingredients: ((j['ingredients'] as List?) ?? [])
            .map((e) => DishRecipeLine.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
