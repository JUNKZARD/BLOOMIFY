import 'package:sqflite/sqflite.dart';

import '../models/dashboard_summary.dart';
import '../models/flower.dart';
import '../models/order.dart';
import '../models/order_status.dart';
import '../models/sales_report.dart';

/// Query laporan penjualan dan ringkasan dashboard.
///
/// Seluruh angka berasal dari SQLite. Pendapatan hanya menghitung pesanan
/// berstatus [OrderStatus.completed] dan memakai `orders.created_at` sebagai
/// tanggal transaksi. Total pendapatan diambil dari `orders.total`
/// (subtotal + ongkir) satu kali per pesanan, sedangkan pendapatan produk
/// diambil dari `order_items.line_total`.
class ReportService {
  ReportService({required Database database, DateTime Function()? clock})
    : _database = database,
      _clock = clock ?? DateTime.now;

  final Database _database;
  final DateTime Function() _clock;

  static const int recentOrderLimit = 5;

  Future<SalesReport> getSalesReport(DateRange range) async {
    final startMillis = range.start.millisecondsSinceEpoch;
    final endMillis = range.end.millisecondsSinceEpoch;

    final summary = await _getCompletedSummary(startMillis, endMillis);

    final completedRows = await _database.query(
      'orders',
      columns: ['created_at', 'total'],
      where: 'status = ? AND created_at >= ? AND created_at < ?',
      whereArgs: [OrderStatus.completed.dbValue, startMillis, endMillis],
      orderBy: 'created_at ASC',
    );

    final buckets = <DateTime, _DailyBucket>{};
    for (final row in completedRows) {
      final createdAt = DateTime.fromMillisecondsSinceEpoch(
        (row['created_at'] as num).toInt(),
      );
      final day = DateRange.startOfDay(createdAt);
      final bucket = buckets.putIfAbsent(day, _DailyBucket.new);
      bucket.revenue += (row['total'] as num).toInt();
      bucket.transactionCount += 1;
    }

    final dailySales = <DailySalesPoint>[];
    var day = DateRange.startOfDay(range.start);
    while (day.isBefore(range.end)) {
      final bucket = buckets[day];
      dailySales.add(
        DailySalesPoint(
          date: day,
          revenue: bucket?.revenue ?? 0,
          transactionCount: bucket?.transactionCount ?? 0,
        ),
      );
      day = DateTime(day.year, day.month, day.day + 1);
    }

    final productRows = await _database.rawQuery(
      '''
      SELECT
        oi.name_snapshot AS product_name,
        SUM(oi.quantity) AS quantity_sold,
        SUM(oi.line_total) AS revenue
      FROM order_items oi
      INNER JOIN orders o ON o.id = oi.order_id
      WHERE o.status = ? AND o.created_at >= ? AND o.created_at < ?
      GROUP BY oi.name_snapshot
      ''',
      [OrderStatus.completed.dbValue, startMillis, endMillis],
    );

    final products = productRows
        .map(
          (row) => ProductSales(
            productName: (row['product_name'] as String?) ?? '-',
            quantitySold: (row['quantity_sold'] as num).toInt(),
            revenue: (row['revenue'] as num).toInt(),
          ),
        )
        .toList(growable: false);

    final byQuantity = List<ProductSales>.of(products)
      ..sort((a, b) {
        final quantityCompare = b.quantitySold.compareTo(a.quantitySold);
        if (quantityCompare != 0) return quantityCompare;
        final revenueCompare = b.revenue.compareTo(a.revenue);
        if (revenueCompare != 0) return revenueCompare;
        return a.productName.compareTo(b.productName);
      });
    final byRevenue = List<ProductSales>.of(products)
      ..sort((a, b) {
        final revenueCompare = b.revenue.compareTo(a.revenue);
        if (revenueCompare != 0) return revenueCompare;
        final quantityCompare = b.quantitySold.compareTo(a.quantitySold);
        if (quantityCompare != 0) return quantityCompare;
        return a.productName.compareTo(b.productName);
      });

    return SalesReport(
      range: range,
      summary: summary,
      dailySales: List.unmodifiable(dailySales),
      productsByQuantity: List.unmodifiable(byQuantity),
      productsByRevenue: List.unmodifiable(byRevenue),
    );
  }

  Future<DashboardSummary> getDashboardSummary() async {
    final now = _clock();
    final todayRange = DateRange.forPeriod(ReportPeriod.today, now: now);
    final todaySummary = await _getCompletedSummary(
      todayRange.start.millisecondsSinceEpoch,
      todayRange.end.millisecondsSinceEpoch,
    );

    final orderCountRows = await _database.rawQuery(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN status = ? THEN 1 ELSE 0 END), 0) AS pending_count,
        COALESCE(SUM(CASE WHEN status = ? THEN 1 ELSE 0 END), 0) AS processing_count,
        COALESCE(SUM(CASE WHEN delivery_status = ? THEN 1 ELSE 0 END), 0) AS in_delivery_count
      FROM orders
      ''',
      [
        OrderStatus.pending.dbValue,
        OrderStatus.processing.dbValue,
        DeliveryStatus.onDelivery.dbValue,
      ],
    );
    final orderCounts = orderCountRows.first;

    final stockRows = await _database.rawQuery('''
      SELECT
        COUNT(*) AS active_count,
        COALESCE(SUM(stock_stems), 0) AS total_stems,
        COALESCE(SUM(CASE WHEN stock_stems <= low_stock_threshold THEN 1 ELSE 0 END), 0) AS low_stock_count
      FROM flowers
      WHERE is_active = 1
      ''');
    final stockSummary = stockRows.first;

    final lowStockRows = await _database.query(
      'flowers',
      where: 'is_active = 1 AND stock_stems <= low_stock_threshold',
      orderBy: 'stock_stems ASC, name COLLATE NOCASE ASC',
    );

    final recentRows = await _database.query(
      'orders',
      orderBy: 'created_at DESC, id DESC',
      limit: recentOrderLimit,
    );

    return DashboardSummary(
      todayRevenue: todaySummary.totalRevenue,
      todayCompletedCount: todaySummary.transactionCount,
      pendingCount: (orderCounts['pending_count'] as num).toInt(),
      processingCount: (orderCounts['processing_count'] as num).toInt(),
      inDeliveryCount: (orderCounts['in_delivery_count'] as num).toInt(),
      activeFlowerCount: (stockSummary['active_count'] as num).toInt(),
      totalStockStems: (stockSummary['total_stems'] as num).toInt(),
      lowStockCount: (stockSummary['low_stock_count'] as num).toInt(),
      lowStockFlowers: List.unmodifiable(lowStockRows.map(Flower.fromMap)),
      recentOrders: List.unmodifiable(recentRows.map(Order.fromMap)),
    );
  }

  Future<SalesSummary> _getCompletedSummary(
    int startMillis,
    int endMillis,
  ) async {
    final rows = await _database.rawQuery(
      '''
      SELECT
        COUNT(*) AS transaction_count,
        COALESCE(SUM(total), 0) AS total_revenue,
        COALESCE(SUM(subtotal), 0) AS total_subtotal,
        COALESCE(SUM(shipping_fee), 0) AS total_shipping
      FROM orders
      WHERE status = ? AND created_at >= ? AND created_at < ?
      ''',
      [OrderStatus.completed.dbValue, startMillis, endMillis],
    );
    final row = rows.first;
    return SalesSummary(
      transactionCount: (row['transaction_count'] as num).toInt(),
      totalRevenue: (row['total_revenue'] as num).toInt(),
      totalSubtotal: (row['total_subtotal'] as num).toInt(),
      totalShipping: (row['total_shipping'] as num).toInt(),
    );
  }
}

class _DailyBucket {
  int revenue = 0;
  int transactionCount = 0;
}
