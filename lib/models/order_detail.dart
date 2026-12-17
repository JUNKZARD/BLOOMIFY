import 'order.dart';
import 'order_item.dart';

class OrderFlowerRequirement {
  const OrderFlowerRequirement({
    required this.flowerId,
    required this.flowerNameSnapshot,
    required this.stemsRequired,
  });

  final int flowerId;
  final String flowerNameSnapshot;
  final int stemsRequired;

  factory OrderFlowerRequirement.fromMap(Map<String, Object?> map) =>
      OrderFlowerRequirement(
        flowerId: (map['flower_id'] as num).toInt(),
        flowerNameSnapshot: map['flower_name_snapshot'] as String,
        stemsRequired: (map['stems_required'] as num).toInt(),
      );
}

class OrderItemDetail {
  const OrderItemDetail({required this.item, required this.flowers});

  final OrderItem item;
  final List<OrderFlowerRequirement> flowers;
}

class OrderDetail {
  const OrderDetail({required this.order, required this.items});

  final Order order;
  final List<OrderItemDetail> items;
}
