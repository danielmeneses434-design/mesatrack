class MenuItem {
  final int id;
  final String name;
  final String category;
  final double price;
  final bool soldOut;

  const MenuItem({
    required this.id,
    required this.name,
    required this.category,
    required this.price,
    required this.soldOut,
  });

  factory MenuItem.fromJson(Map<String, dynamic> j) => MenuItem(
        id: j['id'] as int,
        name: (j['name'] ?? '') as String,
        category: (j['category'] ?? 'Mains') as String,
        price: (j['price'] as num).toDouble(),
        soldOut: (j['soldOut'] ?? false) as bool,
      );
}
