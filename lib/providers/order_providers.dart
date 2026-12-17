import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/order.dart';
import '../models/order_detail.dart';
import '../services/order_service.dart';
import 'database_provider.dart';

final orderServiceProvider = FutureProvider<OrderService>((ref) async {
  final db = await ref.watch(databaseProvider.future);
  return OrderService(database: db);
});

/// Daftar seluruh pesanan (`AsyncValue<List<Order>>`).
final orderListProvider = FutureProvider<List<Order>>((ref) async {
  final service = await ref.watch(orderServiceProvider.future);
  return service.getAllOrders();
});

/// Detail pesanan beserta item dan snapshot bunga (`AsyncValue<OrderDetail?>`).
final orderDetailProvider = FutureProvider.family<OrderDetail?, int>((
  ref,
  orderId,
) async {
  final service = await ref.watch(orderServiceProvider.future);
  return service.getOrderById(orderId);
});
