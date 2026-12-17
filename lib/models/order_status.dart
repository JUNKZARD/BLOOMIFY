enum OrderStatus {
  pending,
  processing,
  ready,
  completed,
  rejected,
  cancelled;

  String get dbValue => name;

  bool get isTerminal =>
      this == OrderStatus.completed ||
      this == OrderStatus.rejected ||
      this == OrderStatus.cancelled;

  bool get hasDeductedStock =>
      this == OrderStatus.processing ||
      this == OrderStatus.ready ||
      this == OrderStatus.completed;

  bool canTransitionTo(OrderStatus next) => switch (this) {
    OrderStatus.pending =>
      next == OrderStatus.processing ||
          next == OrderStatus.rejected ||
          next == OrderStatus.cancelled,
    OrderStatus.processing =>
      next == OrderStatus.ready || next == OrderStatus.cancelled,
    OrderStatus.ready =>
      next == OrderStatus.completed || next == OrderStatus.cancelled,
    OrderStatus.completed ||
    OrderStatus.rejected ||
    OrderStatus.cancelled => false,
  };

  static OrderStatus fromDb(String value) => OrderStatus.values.firstWhere(
    (status) => status.dbValue == value,
    orElse: () => throw ArgumentError('Status pesanan tidak dikenal: $value'),
  );
}

enum DeliveryStatus {
  waiting,
  onDelivery,
  delivered;

  String get dbValue => switch (this) {
    DeliveryStatus.waiting => 'waiting',
    DeliveryStatus.onDelivery => 'on_delivery',
    DeliveryStatus.delivered => 'delivered',
  };

  bool canTransitionTo(DeliveryStatus next) => switch (this) {
    DeliveryStatus.waiting => next == DeliveryStatus.onDelivery,
    DeliveryStatus.onDelivery => next == DeliveryStatus.delivered,
    DeliveryStatus.delivered => false,
  };

  static DeliveryStatus fromDb(String value) => switch (value) {
    'waiting' => DeliveryStatus.waiting,
    'on_delivery' => DeliveryStatus.onDelivery,
    'delivered' => DeliveryStatus.delivered,
    _ => throw ArgumentError('Status pengiriman tidak dikenal: $value'),
  };
}
