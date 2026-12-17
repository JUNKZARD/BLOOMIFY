import 'arrangement_type.dart';

class CustomFlowerQuantity {
  const CustomFlowerQuantity({
    required this.flowerId,
    required this.stemsPerBouquet,
  });

  final int flowerId;
  final int stemsPerBouquet;
}

/// Pilih salah satu: [catalog] untuk rangkaian katalog atau
/// [customBouquet] untuk buket custom berbasis pilihan tangkai bunga.
class OrderItemDraft {
  const OrderItemDraft.catalog({required this.arrangementId, this.quantity = 1})
    : customName = null,
      customType = null,
      customFlowers = const [];

  const OrderItemDraft.customBouquet({
    required String name,
    required List<CustomFlowerQuantity> flowers,
    this.quantity = 1,
  }) : arrangementId = null,
       customName = name,
       customType = ArrangementType.bouquet,
       customFlowers = flowers;

  final int? arrangementId;
  final String? customName;
  final ArrangementType? customType;
  final int quantity;
  final List<CustomFlowerQuantity> customFlowers;
}

class CreateOrderRequest {
  const CreateOrderRequest({
    this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.deliveryAddress,
    required this.deliveryDistanceKm,
    required this.deliveryAt,
    this.greetingCard = '',
    required this.items,
  });

  final int? customerId;
  final String customerName;
  final String customerPhone;
  final String deliveryAddress;
  final double deliveryDistanceKm;
  final DateTime deliveryAt;
  final String greetingCard;
  final List<OrderItemDraft> items;
}
