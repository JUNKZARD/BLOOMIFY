import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/dashboard_summary.dart';
import '../models/sales_report.dart';
import '../services/report_service.dart';
import 'database_provider.dart';

final reportServiceProvider = FutureProvider<ReportService>((ref) async {
  final db = await ref.watch(databaseProvider.future);
  return ReportService(database: db);
});

/// Ringkasan dashboard yang dihitung langsung dari SQLite.
final dashboardSummaryProvider = FutureProvider<DashboardSummary>((ref) async {
  final service = await ref.watch(reportServiceProvider.future);
  return service.getDashboardSummary();
});

/// Laporan penjualan (hanya pesanan completed) untuk rentang tanggal tertentu.
final salesReportProvider = FutureProvider.family<SalesReport, DateRange>((
  ref,
  range,
) async {
  final service = await ref.watch(reportServiceProvider.future);
  return service.getSalesReport(range);
});
