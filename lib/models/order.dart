import 'order_status.dart';

class Order {
  const Order({
    this.id,
    this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.deliveryAddress,
    required this.deliveryDistanceKm,
    required this.deliveryAt,
    this.greetingCard = '',
    required this.subtotal,
    required this.shippingFee,
    required this.total,
    this.status = OrderStatus.pending,
    this.deliveryStatus = DeliveryStatus.waiting,
    this.rejectionReason,
    this.createdAt,
    this.processedAt,
  });

  final int? id;
  final int? customerId;
  final String customerName;
  final String customerPhone;
  final String deliveryAddress;
  final double deliveryDistanceKm;
  final DateTime deliveryAt;
  final String greetingCard;
  final int subtotal;
  final int shippingFee;
  final int total;
  final OrderStatus status;
  final DeliveryStatus deliveryStatus;
  final String? rejectionReason;
  final DateTime? createdAt;
  final DateTime? processedAt;

  factory Order.fromMap(Map<String, Object?> map) => Order(
    id: map['id'] as int?,
    customerId: map['customer_id'] as int?,
    customerName: map['customer_name'] as String,
    customerPhone: map['customer_phone'] as String,
    deliveryAddress: map['delivery_address'] as String,
    deliveryDistanceKm: (map['delivery_distance_km'] as num).toDouble(),
    deliveryAt: DateTime.fromMillisecondsSinceEpoch(
      (map['delivery_at'] as num).toInt(),
    ),
    greetingCard: map['greeting_card'] as String? ?? '',
    subtotal: (map['subtotal'] as num).toInt(),
    shippingFee: (map['shipping_fee'] as num).toInt(),
    total: (map['total'] as num).toInt(),
    status: OrderStatus.fromDb(map['status'] as String),
    deliveryStatus: DeliveryStatus.fromDb(map['delivery_status'] as String),
    rejectionReason: map['rejection_reason'] as String?,
    createdAt: map['created_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            (map['created_at'] as num).toInt(),
          ),
    processedAt: map['processed_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            (map['processed_at'] as num).toInt(),
          ),
  );

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId && id != null) 'id': id,
    'customer_id': customerId,
    'customer_name': customerName,
    'customer_phone': customerPhone,
    'delivery_address': deliveryAddress,
    'delivery_distance_km': deliveryDistanceKm,
    'delivery_at': deliveryAt.millisecondsSinceEpoch,
    'greeting_card': greetingCard,
    'subtotal': subtotal,
    'shipping_fee': shippingFee,
    'total': total,
    'status': status.dbValue,
    'delivery_status': deliveryStatus.dbValue,
    'rejection_reason': rejectionReason,
    'created_at': (createdAt ?? DateTime.now()).millisecondsSinceEpoch,
    'processed_at': processedAt?.millisecondsSinceEpoch,
  };
}
