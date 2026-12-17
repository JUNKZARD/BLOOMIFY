class Customer {
  const Customer({
    this.id,
    required this.name,
    required this.phone,
    this.email,
    this.address,
    this.createdAt,
  });

  final int? id;
  final String name;
  final String phone;
  final String? email;
  final String? address;
  final DateTime? createdAt;

  factory Customer.fromMap(Map<String, Object?> map) => Customer(
    id: map['id'] as int?,
    name: map['name'] as String,
    phone: map['phone'] as String,
    email: map['email'] as String?,
    address: map['address'] as String?,
    createdAt: map['created_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            (map['created_at'] as num).toInt(),
          ),
  );

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId && id != null) 'id': id,
    'name': name,
    'phone': phone,
    'email': email,
    'address': address,
    'created_at': (createdAt ?? DateTime.now()).millisecondsSinceEpoch,
  };
}
