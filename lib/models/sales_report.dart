import 'business_rule_exception.dart';

enum ReportPeriod {
  today('Hari Ini'),
  last7Days('7 Hari Terakhir'),
  last30Days('30 Hari Terakhir'),
  thisMonth('Bulan Ini'),
  custom('Rentang Kustom');

  const ReportPeriod(this.label);

  final String label;
}

/// Rentang tanggal setengah terbuka: [start] inklusif, [end] eksklusif.
///
/// Menggunakan batas awal hari lokal (00:00) agar transaksi pada hari terakhir
/// tidak terlewat karena perbedaan komponen jam.
class DateRange {
  const DateRange({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  factory DateRange.forPeriod(
    ReportPeriod period, {
    required DateTime now,
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final today = startOfDay(now);
    switch (period) {
      case ReportPeriod.today:
        return DateRange(start: today, end: nextDay(today));
      case ReportPeriod.last7Days:
        return DateRange(
          start: DateTime(today.year, today.month, today.day - 6),
          end: nextDay(today),
        );
      case ReportPeriod.last30Days:
        return DateRange(
          start: DateTime(today.year, today.month, today.day - 29),
          end: nextDay(today),
        );
      case ReportPeriod.thisMonth:
        return DateRange(
          start: DateTime(now.year, now.month, 1),
          end: DateTime(now.year, now.month + 1, 1),
        );
      case ReportPeriod.custom:
        if (customStart == null || customEnd == null) {
          throw const BusinessRuleException(
            code: 'MISSING_CUSTOM_DATE_RANGE',
            message: 'Tanggal awal dan akhir rentang kustom wajib diisi.',
          );
        }
        final start = startOfDay(customStart);
        final end = startOfDay(customEnd);
        if (end.isBefore(start)) {
          throw const BusinessRuleException(
            code: 'INVALID_DATE_RANGE',
            message: 'Tanggal akhir tidak boleh sebelum tanggal awal.',
          );
        }
        return DateRange(start: start, end: nextDay(end));
    }
  }

  /// Awal hari lokal (00:00:00.000).
  static DateTime startOfDay(DateTime dateTime) =>
      DateTime(dateTime.year, dateTime.month, dateTime.day);

  /// Awal hari berikutnya; aman terhadap pergeseran DST.
  static DateTime nextDay(DateTime dateTime) => DateTime(
    dateTime.year,
    dateTime.month,
    dateTime.day + 1,
    dateTime.hour,
    dateTime.minute,
    dateTime.second,
    dateTime.millisecond,
    dateTime.microsecond,
  );

  bool contains(DateTime dateTime) =>
      !dateTime.isBefore(start) && dateTime.isBefore(end);

  /// Tanggal terakhir yang termasuk dalam rentang (tanpa komponen jam).
  DateTime get endInclusive => DateTime(end.year, end.month, end.day - 1);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DateRange &&
          start.millisecondsSinceEpoch == other.start.millisecondsSinceEpoch &&
          end.millisecondsSinceEpoch == other.end.millisecondsSinceEpoch;

  @override
  int get hashCode =>
      Object.hash(start.millisecondsSinceEpoch, end.millisecondsSinceEpoch);

  @override
  String toString() => 'DateRange($start, $end)';
}

class SalesSummary {
  const SalesSummary({
    required this.transactionCount,
    required this.totalRevenue,
    required this.totalSubtotal,
    required this.totalShipping,
  });

  static const empty = SalesSummary(
    transactionCount: 0,
    totalRevenue: 0,
    totalSubtotal: 0,
    totalShipping: 0,
  );

  final int transactionCount;

  /// Jumlah `orders.total` (subtotal + ongkir), dihitung sekali per pesanan.
  final int totalRevenue;
  final int totalSubtotal;
  final int totalShipping;

  int get averageTransactionValue =>
      transactionCount == 0 ? 0 : totalRevenue ~/ transactionCount;
}

class ProductSales {
  const ProductSales({
    required this.productName,
    required this.quantitySold,
    required this.revenue,
  });

  final String productName;
  final int quantitySold;
  final int revenue;
}

class DailySalesPoint {
  const DailySalesPoint({
    required this.date,
    required this.revenue,
    required this.transactionCount,
  });

  /// Tanggal lokal tanpa komponen jam.
  final DateTime date;
  final int revenue;
  final int transactionCount;
}

class SalesReport {
  const SalesReport({
    required this.range,
    required this.summary,
    required this.dailySales,
    required this.productsByQuantity,
    required this.productsByRevenue,
  });

  final DateRange range;
  final SalesSummary summary;
  final List<DailySalesPoint> dailySales;
  final List<ProductSales> productsByQuantity;
  final List<ProductSales> productsByRevenue;

  bool get hasSales => summary.transactionCount > 0;

  ProductSales? get topProductByQuantity =>
      productsByQuantity.isEmpty ? null : productsByQuantity.first;

  ProductSales? get topProductByRevenue =>
      productsByRevenue.isEmpty ? null : productsByRevenue.first;
}
