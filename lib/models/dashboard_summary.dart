import 'flower.dart';
import 'order.dart';

class DashboardSummary {
  const DashboardSummary({
    required this.todayRevenue,
    required this.todayCompletedCount,
    required this.pendingCount,
    required this.processingCount,
    required this.inDeliveryCount,
    required this.activeFlowerCount,
    required this.totalStockStems,
    required this.lowStockCount,
    required this.lowStockFlowers,
    required this.recentOrders,
  });

  final int todayRevenue;
  final int todayCompletedCount;
  final int pendingCount;
  final int processingCount;
  final int inDeliveryCount;
  final int activeFlowerCount;
  final int totalStockStems;
  final int lowStockCount;
  final List<Flower> lowStockFlowers;
  final List<Order> recentOrders;
}
