import 'arrangement_type.dart';

class OrderItem {
  const OrderItem({
    this.id,
    required this.orderId,
    this.arrangementId,
    required this.nameSnapshot,
    required this.arrangementType,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
  });

  final int? id;
  final int orderId;
  final int? arrangementId;
  final String nameSnapshot;
  final ArrangementType arrangementType;
  final int quantity;
  final int unitPrice;
  final int lineTotal;

  factory OrderItem.fromMap(Map<String, Object?> map) => OrderItem(
    id: map['id'] as int?,
    orderId: (map['order_id'] as num).toInt(),
    arrangementId: map['arrangement_id'] as int?,
    nameSnapshot: map['name_snapshot'] as String,
    arrangementType: ArrangementType.fromDb(map['arrangement_type'] as String),
    quantity: (map['quantity'] as num).toInt(),
    unitPrice: (map['unit_price'] as num).toInt(),
    lineTotal: (map['line_total'] as num).toInt(),
  );

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId && id != null) 'id': id,
    'order_id': orderId,
    'arrangement_id': arrangementId,
    'name_snapshot': nameSnapshot,
    'arrangement_type': arrangementType.dbValue,
    'quantity': quantity,
    'unit_price': unitPrice,
    'line_total': lineTotal,
  };
}
