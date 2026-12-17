class Flower {
  const Flower({
    this.id,
    required this.name,
    required this.pricePerStem,
    required this.stockStems,
    this.unit = 'tangkai',
    this.lowStockThreshold = 5,
    this.isActive = true,
    this.createdAt,
  });

  final int? id;
  final String name;
  final int pricePerStem;
  final int stockStems;
  final String unit;
  final int lowStockThreshold;
  final bool isActive;
  final DateTime? createdAt;

  factory Flower.fromMap(Map<String, Object?> map) => Flower(
    id: map['id'] as int?,
    name: map['name'] as String,
    pricePerStem: (map['price_per_stem'] as num).toInt(),
    stockStems: (map['stock_stems'] as num).toInt(),
    unit: (map['unit'] as String?) ?? 'tangkai',
    lowStockThreshold: (map['low_stock_threshold'] as num).toInt(),
    isActive: map['is_active'] == null
        ? true
        : (map['is_active'] as num).toInt() == 1,
    createdAt: map['created_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            (map['created_at'] as num).toInt(),
          ),
  );

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId && id != null) 'id': id,
    'name': name,
    'price_per_stem': pricePerStem,
    'stock_stems': stockStems,
    'unit': unit,
    'low_stock_threshold': lowStockThreshold,
    'is_active': isActive ? 1 : 0,
    'created_at': (createdAt ?? DateTime.now()).millisecondsSinceEpoch,
  };
}
