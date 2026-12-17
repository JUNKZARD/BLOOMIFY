import 'arrangement_type.dart';

class Arrangement {
  const Arrangement({
    this.id,
    required this.name,
    required this.type,
    required this.price,
    this.description,
    this.imagePath,
    this.isActive = true,
    this.createdAt,
  });

  final int? id;
  final String name;
  final ArrangementType type;
  final int price;
  final String? description;
  final String? imagePath;
  final bool isActive;
  final DateTime? createdAt;

  factory Arrangement.fromMap(Map<String, Object?> map) => Arrangement(
    id: map['id'] as int?,
    name: map['name'] as String,
    type: ArrangementType.fromDb(map['type'] as String),
    price: (map['price'] as num).toInt(),
    description: map['description'] as String?,
    imagePath: map['image_path'] as String?,
    isActive: (map['is_active'] as num).toInt() == 1,
    createdAt: map['created_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            (map['created_at'] as num).toInt(),
          ),
  );

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId && id != null) 'id': id,
    'name': name,
    'type': type.dbValue,
    'price': price,
    'description': description,
    'image_path': imagePath,
    'is_active': isActive ? 1 : 0,
    'created_at': (createdAt ?? DateTime.now()).millisecondsSinceEpoch,
  };
}
