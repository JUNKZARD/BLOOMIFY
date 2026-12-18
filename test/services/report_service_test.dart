import 'package:bloomify/models/business_rule_exception.dart';
import 'package:bloomify/models/sales_report.dart';
import 'package:bloomify/providers/report_providers.dart';
import 'package:bloomify/services/database_service.dart';
import 'package:bloomify/services/report_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final fixedNow = DateTime(2026, 12, 18, 10);

  late Database database;
  late ReportService service;

  Future<int> insertOrder({
    required DateTime createdAt,
    String status = 'completed',
    String deliveryStatus = 'waiting',
    int subtotal = 100000,
    int shippingFee = 15000,
    List<(String, int, int)> items = const [],
  }) async {
    final orderId = await database.insert('orders', {
      'customer_name': 'Pelanggan Uji',
      'customer_phone': '08123456789',
      'delivery_address': 'Denpasar',
      'delivery_distance_km': 5.0,
      'delivery_at': createdAt
          .add(const Duration(days: 1))
          .millisecondsSinceEpoch,
      'greeting_card': '',
      'subtotal': subtotal,
      'shipping_fee': shippingFee,
      'total': subtotal + shippingFee,
      'status': status,
      'delivery_status': deliveryStatus,
      'created_at': createdAt.millisecondsSinceEpoch,
    });

    for (final (name, quantity, unitPrice) in items) {
      await database.insert('order_items', {
        'order_id': orderId,
        'name_snapshot': name,
        'arrangement_type': 'bouquet',
        'quantity': quantity,
        'unit_price': unitPrice,
        'line_total': quantity * unitPrice,
      });
    }

    return orderId;
  }

  Future<int> insertFlower({
    required String name,
    required int stockStems,
    required int lowStockThreshold,
    int isActive = 1,
  }) {
    return database.insert('flowers', {
      'name': name,
      'price_per_stem': 10000,
      'stock_stems': stockStems,
      'low_stock_threshold': lowStockThreshold,
      'is_active': isActive,
      'created_at': fixedNow.millisecondsSinceEpoch,
    });
  }

  setUp(() async {
    database = await openDatabase(
      inMemoryDatabasePath,
      singleInstance: false,
      version: DatabaseService.databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: DatabaseService.onCreate,
    );
    service = ReportService(database: database, clock: () => fixedNow);
  });

  tearDown(() async {
    await database.close();
  });

  group('DateRange', () {
    test('hari ini mencakup 00:00 sampai sebelum 00:00 besok', () {
      final range = DateRange.forPeriod(ReportPeriod.today, now: fixedNow);

      expect(range.start, DateTime(2026, 12, 18));
      expect(range.end, DateTime(2026, 12, 19));
      expect(range.contains(DateTime(2026, 12, 18)), isTrue);
      expect(range.contains(DateTime(2026, 12, 18, 23, 59, 59, 999)), isTrue);
      expect(range.contains(DateTime(2026, 12, 19)), isFalse);
      expect(range.contains(DateTime(2026, 12, 17, 23, 59, 59, 999)), isFalse);
      expect(range.endInclusive, DateTime(2026, 12, 18));
    });

    test('7 hari terakhir mencakup hari ini dan 6 hari sebelumnya', () {
      final range = DateRange.forPeriod(ReportPeriod.last7Days, now: fixedNow);

      expect(range.start, DateTime(2026, 12, 12));
      expect(range.end, DateTime(2026, 12, 19));
    });

    test('bulan ini dimulai tanggal 1 dan berakhir awal bulan berikutnya', () {
      final range = DateRange.forPeriod(ReportPeriod.thisMonth, now: fixedNow);

      expect(range.start, DateTime(2026, 12, 1));
      expect(range.end, DateTime(2027, 1, 1));
    });

    test('rentang kustom menolak tanggal akhir sebelum tanggal awal', () {
      expect(
        () => DateRange.forPeriod(
          ReportPeriod.custom,
          now: fixedNow,
          customStart: DateTime(2026, 12, 10),
          customEnd: DateTime(2026, 12, 9),
        ),
        throwsA(
          isA<BusinessRuleException>().having(
            (e) => e.code,
            'code',
            'INVALID_DATE_RANGE',
          ),
        ),
      );
    });
  });

  group('Penjualan harian', () {
    test('hanya pesanan completed hari ini yang dihitung', () async {
      await insertOrder(
        createdAt: DateTime(2026, 12, 18),
        subtotal: 100000,
        shippingFee: 15000,
        items: const [('Mawar', 4, 25000)],
      );
      await insertOrder(
        createdAt: DateTime(2026, 12, 18, 23, 59, 59, 999),
        subtotal: 50000,
        shippingFee: 15000,
        items: const [('Lily', 2, 25000)],
      );
      // Kemarin dan besok tidak boleh ikut.
      await insertOrder(
        createdAt: DateTime(2026, 12, 17, 23, 59, 59, 999),
        subtotal: 500000,
        shippingFee: 15000,
      );
      await insertOrder(
        createdAt: DateTime(2026, 12, 19),
        subtotal: 600000,
        shippingFee: 15000,
      );
      // Status selain completed tidak dihitung.
      await insertOrder(
        createdAt: DateTime(2026, 12, 18, 9),
        status: 'pending',
        subtotal: 700000,
      );
      await insertOrder(
        createdAt: DateTime(2026, 12, 18, 9),
        status: 'cancelled',
        subtotal: 800000,
      );
      await insertOrder(
        createdAt: DateTime(2026, 12, 18, 9),
        status: 'rejected',
        subtotal: 900000,
      );

      final range = DateRange.forPeriod(ReportPeriod.today, now: fixedNow);
      final report = await service.getSalesReport(range);

      expect(report.hasSales, isTrue);
      expect(report.summary.transactionCount, 2);
      expect(report.summary.totalRevenue, 180000);
      expect(report.summary.totalSubtotal, 150000);
      expect(report.summary.totalShipping, 30000);
      expect(report.summary.averageTransactionValue, 90000);

      expect(report.dailySales, hasLength(1));
      expect(report.dailySales.single.date, DateTime(2026, 12, 18));
      expect(report.dailySales.single.revenue, 180000);
      expect(report.dailySales.single.transactionCount, 2);
    });
  });

  group('Penjualan mingguan (7 hari terakhir)', () {
    test('batas awal dan akhir rentang tepat pada tengah malam', () async {
      await insertOrder(
        createdAt: DateTime(2026, 12, 11, 23, 59, 59, 999),
        subtotal: 700000,
        shippingFee: 0,
      );
      await insertOrder(
        createdAt: DateTime(2026, 12, 12),
        subtotal: 10000,
        shippingFee: 0,
      );
      await insertOrder(
        createdAt: DateTime(2026, 12, 15, 12, 30),
        subtotal: 25000,
        shippingFee: 0,
      );
      await insertOrder(
        createdAt: DateTime(2026, 12, 18, 23, 59, 59, 999),
        subtotal: 20000,
        shippingFee: 0,
      );
      await insertOrder(
        createdAt: DateTime(2026, 12, 19),
        subtotal: 800000,
        shippingFee: 0,
      );

      final range = DateRange.forPeriod(ReportPeriod.last7Days, now: fixedNow);
      final report = await service.getSalesReport(range);

      expect(report.summary.transactionCount, 3);
      expect(report.summary.totalRevenue, 55000);
      expect(report.dailySales, hasLength(7));
      expect(report.dailySales.first.date, DateTime(2026, 12, 12));
      expect(report.dailySales.first.revenue, 10000);
      expect(report.dailySales.last.date, DateTime(2026, 12, 18));
      expect(report.dailySales.last.revenue, 20000);
      expect(
        report.dailySales
            .firstWhere((point) => point.date == DateTime(2026, 12, 15))
            .revenue,
        25000,
      );
      expect(
        report.dailySales
            .firstWhere((point) => point.date == DateTime(2026, 12, 14))
            .revenue,
        0,
      );
      expect(
        report.dailySales.fold<int>(0, (sum, point) => sum + point.revenue),
        report.summary.totalRevenue,
      );
    });
  });

  group('Penjualan bulanan', () {
    test('bulan ini menghitung seluruh hari dalam bulan berjalan', () async {
      await insertOrder(
        createdAt: DateTime(2026, 11, 30, 23, 59, 59, 999),
        subtotal: 900000,
        shippingFee: 0,
      );
      await insertOrder(
        createdAt: DateTime(2026, 12, 1),
        subtotal: 30000,
        shippingFee: 0,
      );
      await insertOrder(
        createdAt: DateTime(2026, 12, 18, 12),
        subtotal: 40000,
        shippingFee: 0,
      );
      await insertOrder(
        createdAt: DateTime(2027, 1, 1),
        subtotal: 950000,
        shippingFee: 0,
      );

      final range = DateRange.forPeriod(ReportPeriod.thisMonth, now: fixedNow);
      final report = await service.getSalesReport(range);

      expect(report.summary.transactionCount, 2);
      expect(report.summary.totalRevenue, 70000);
      expect(report.dailySales, hasLength(31));
      expect(report.dailySales.first.date, DateTime(2026, 12, 1));
      expect(report.dailySales.first.revenue, 30000);
      expect(report.dailySales.last.date, DateTime(2026, 12, 31));
    });

    test('30 hari terakhir dimulai 29 hari sebelum hari ini', () async {
      await insertOrder(
        createdAt: DateTime(2026, 11, 18, 23, 59, 59, 999),
        subtotal: 900000,
        shippingFee: 0,
      );
      await insertOrder(
        createdAt: DateTime(2026, 11, 19),
        subtotal: 10000,
        shippingFee: 0,
      );
      await insertOrder(
        createdAt: DateTime(2026, 12, 18, 23, 59),
        subtotal: 20000,
        shippingFee: 0,
      );

      final range = DateRange.forPeriod(ReportPeriod.last30Days, now: fixedNow);
      final report = await service.getSalesReport(range);

      expect(report.range.start, DateTime(2026, 11, 19));
      expect(report.range.end, DateTime(2026, 12, 19));
      expect(report.summary.transactionCount, 2);
      expect(report.summary.totalRevenue, 30000);
      expect(report.dailySales, hasLength(30));
    });
  });

  group('Custom date range', () {
    test('rentang kustom inklusif pada tanggal awal dan akhir', () async {
      await insertOrder(
        createdAt: DateTime(2026, 11, 4, 23, 59, 59, 999),
        subtotal: 500000,
        shippingFee: 0,
      );
      await insertOrder(
        createdAt: DateTime(2026, 11, 5),
        subtotal: 11000,
        shippingFee: 0,
      );
      await insertOrder(
        createdAt: DateTime(2026, 11, 7, 23, 59, 59, 999),
        subtotal: 22000,
        shippingFee: 0,
      );
      await insertOrder(
        createdAt: DateTime(2026, 11, 8),
        subtotal: 600000,
        shippingFee: 0,
      );

      final range = DateRange.forPeriod(
        ReportPeriod.custom,
        now: fixedNow,
        customStart: DateTime(2026, 11, 5, 14, 30),
        customEnd: DateTime(2026, 11, 7, 8, 15),
      );
      expect(range.start, DateTime(2026, 11, 5));
      expect(range.end, DateTime(2026, 11, 8));

      final report = await service.getSalesReport(range);

      expect(report.summary.transactionCount, 2);
      expect(report.summary.totalRevenue, 33000);
      expect(report.dailySales, hasLength(3));
      expect(report.dailySales.map((point) => point.revenue).toList(), [
        11000,
        0,
        22000,
      ]);
    });
  });

  group('Filter status pesanan', () {
    test('pesanan pending tidak masuk laporan', () async {
      await insertOrder(
        createdAt: DateTime(2026, 12, 18, 8),
        status: 'pending',
        subtotal: 200000,
        items: const [('Mawar', 10, 10000)],
      );

      final range = DateRange.forPeriod(ReportPeriod.today, now: fixedNow);
      final report = await service.getSalesReport(range);

      expect(report.hasSales, isFalse);
      expect(report.summary.transactionCount, 0);
      expect(report.summary.totalRevenue, 0);
      expect(report.productsByQuantity, isEmpty);
      expect(report.productsByRevenue, isEmpty);
      expect(report.dailySales.single.revenue, 0);
    });

    test('pesanan rejected tidak masuk laporan', () async {
      await insertOrder(
        createdAt: DateTime(2026, 12, 18, 8),
        status: 'rejected',
        subtotal: 200000,
        items: const [('Mawar', 10, 10000)],
      );

      final range = DateRange.forPeriod(ReportPeriod.today, now: fixedNow);
      final report = await service.getSalesReport(range);

      expect(report.hasSales, isFalse);
      expect(report.summary.totalRevenue, 0);
      expect(report.productsByQuantity, isEmpty);
    });

    test('pesanan cancelled tidak masuk laporan', () async {
      await insertOrder(
        createdAt: DateTime(2026, 12, 18, 8),
        status: 'cancelled',
        subtotal: 200000,
        items: const [('Mawar', 10, 10000)],
      );

      final range = DateRange.forPeriod(ReportPeriod.today, now: fixedNow);
      final report = await service.getSalesReport(range);

      expect(report.hasSales, isFalse);
      expect(report.summary.totalRevenue, 0);
      expect(report.productsByQuantity, isEmpty);
    });

    test('pesanan completed masuk laporan', () async {
      await insertOrder(
        createdAt: DateTime(2026, 12, 18, 8),
        status: 'completed',
        subtotal: 200000,
        shippingFee: 15000,
        items: const [('Mawar', 10, 10000)],
      );

      final range = DateRange.forPeriod(ReportPeriod.today, now: fixedNow);
      final report = await service.getSalesReport(range);

      expect(report.hasSales, isTrue);
      expect(report.summary.transactionCount, 1);
      expect(report.summary.totalRevenue, 215000);
      expect(report.dailySales.single.revenue, 215000);
    });
  });

  group('Total pendapatan', () {
    test(
      'menjumlahkan total sekali per pesanan dan tidak menggandakan ongkir',
      () async {
        await insertOrder(
          createdAt: DateTime(2026, 12, 18, 8),
          subtotal: 150000,
          shippingFee: 20000,
          items: const [('Mawar', 10, 10000), ('Lily', 5, 10000)],
        );
        await insertOrder(
          createdAt: DateTime(2026, 12, 18, 9),
          subtotal: 50000,
          shippingFee: 10000,
          items: const [('Lily', 5, 10000)],
        );

        final range = DateRange.forPeriod(ReportPeriod.today, now: fixedNow);
        final report = await service.getSalesReport(range);

        expect(report.summary.transactionCount, 2);
        expect(report.summary.totalSubtotal, 200000);
        expect(report.summary.totalShipping, 30000);
        expect(report.summary.totalRevenue, 230000);
        expect(report.summary.averageTransactionValue, 115000);

        // Pendapatan produk hanya berasal dari line_total item, tanpa ongkir.
        final productRevenue = report.productsByRevenue.fold<int>(
          0,
          (sum, product) => sum + product.revenue,
        );
        expect(productRevenue, 200000);
      },
    );

    test('rata-rata transaksi memakai pembagian integer rupiah', () async {
      await insertOrder(
        createdAt: DateTime(2026, 12, 18, 8),
        subtotal: 100000,
        shippingFee: 1,
      );
      await insertOrder(
        createdAt: DateTime(2026, 12, 18, 9),
        subtotal: 0,
        shippingFee: 0,
      );

      final range = DateRange.forPeriod(ReportPeriod.today, now: fixedNow);
      final report = await service.getSalesReport(range);

      expect(report.summary.totalRevenue, 100001);
      expect(report.summary.averageTransactionValue, 50000);
    });
  });

  group('Produk terlaris', () {
    test(
      'mengurutkan produk berdasarkan jumlah terjual dan pendapatan',
      () async {
        await insertOrder(
          createdAt: DateTime(2026, 12, 18, 8),
          subtotal: 80000,
          shippingFee: 15000,
          items: const [('Mawar', 5, 10000), ('Lily', 2, 15000)],
        );
        await insertOrder(
          createdAt: DateTime(2026, 12, 18, 9),
          subtotal: 380000,
          shippingFee: 15000,
          items: const [('Papan Ucapan', 1, 350000), ('Mawar', 3, 10000)],
        );
        // Pesanan cancelled tidak boleh memengaruhi peringkat produk.
        await insertOrder(
          createdAt: DateTime(2026, 12, 18, 9),
          status: 'cancelled',
          subtotal: 1000000,
          shippingFee: 0,
          items: const [('Lily', 100, 10000)],
        );

        final range = DateRange.forPeriod(ReportPeriod.today, now: fixedNow);
        final report = await service.getSalesReport(range);

        expect(report.productsByQuantity, hasLength(3));
        expect(report.topProductByQuantity?.productName, 'Mawar');
        expect(report.topProductByQuantity?.quantitySold, 8);
        expect(report.topProductByQuantity?.revenue, 80000);

        expect(report.productsByQuantity[1].productName, 'Lily');
        expect(report.productsByQuantity[1].quantitySold, 2);
        expect(report.productsByQuantity[2].productName, 'Papan Ucapan');
        expect(report.productsByQuantity[2].quantitySold, 1);

        expect(report.topProductByRevenue?.productName, 'Papan Ucapan');
        expect(report.topProductByRevenue?.revenue, 350000);
        expect(report.productsByRevenue[1].productName, 'Mawar');
        expect(report.productsByRevenue[1].revenue, 80000);
        expect(report.productsByRevenue[2].productName, 'Lily');
        expect(report.productsByRevenue[2].revenue, 30000);
      },
    );
  });

  group('Dashboard summary dari SQLite', () {
    test(
      'menghitung penjualan hari ini, status, stok, dan pesanan terbaru',
      () async {
        await insertFlower(name: 'Mawar', stockStems: 20, lowStockThreshold: 5);
        await insertFlower(name: 'Lily', stockStems: 3, lowStockThreshold: 5);
        await insertFlower(
          name: 'Anggrek',
          stockStems: 2,
          lowStockThreshold: 2,
        );
        await insertFlower(
          name: 'Bunga Kering',
          stockStems: 100,
          lowStockThreshold: 5,
          isActive: 0,
        );

        await insertOrder(
          createdAt: DateTime(2026, 12, 18, 8),
          subtotal: 145000,
          shippingFee: 15000,
        );
        await insertOrder(
          createdAt: DateTime(2026, 12, 17, 8),
          subtotal: 500000,
          shippingFee: 15000,
        );
        await insertOrder(
          createdAt: DateTime(2026, 12, 18, 9),
          status: 'pending',
        );
        await insertOrder(
          createdAt: DateTime(2026, 12, 18, 9, 5),
          status: 'pending',
        );
        await insertOrder(
          createdAt: DateTime(2026, 12, 18, 9, 10),
          status: 'processing',
        );
        await insertOrder(
          createdAt: DateTime(2026, 12, 18, 9, 15),
          status: 'ready',
          deliveryStatus: 'on_delivery',
        );
        await insertOrder(
          createdAt: DateTime(2026, 12, 18, 9, 20),
          status: 'rejected',
        );
        await insertOrder(
          createdAt: DateTime(2026, 12, 18, 9, 25),
          status: 'cancelled',
        );

        final summary = await service.getDashboardSummary();

        expect(summary.todayRevenue, 160000);
        expect(summary.todayCompletedCount, 1);
        expect(summary.pendingCount, 2);
        expect(summary.processingCount, 1);
        expect(summary.inDeliveryCount, 1);
        expect(summary.activeFlowerCount, 3);
        expect(summary.totalStockStems, 25);
        expect(summary.lowStockCount, 2);
        expect(summary.lowStockFlowers.map((flower) => flower.name).toList(), [
          'Anggrek',
          'Lily',
        ]);
        expect(summary.recentOrders, hasLength(5));
        expect(summary.recentOrders.first.customerName, 'Pelanggan Uji');
        expect(
          summary.recentOrders.first.createdAt,
          DateTime(2026, 12, 18, 9, 25),
        );
        for (var i = 1; i < summary.recentOrders.length; i++) {
          expect(
            summary.recentOrders[i - 1].createdAt!.isAfter(
              summary.recentOrders[i].createdAt!,
            ),
            isTrue,
          );
        }
      },
    );

    test(
      'dashboard kosong mengembalikan angka nol dan daftar kosong',
      () async {
        final summary = await service.getDashboardSummary();

        expect(summary.todayRevenue, 0);
        expect(summary.todayCompletedCount, 0);
        expect(summary.pendingCount, 0);
        expect(summary.processingCount, 0);
        expect(summary.inDeliveryCount, 0);
        expect(summary.activeFlowerCount, 0);
        expect(summary.totalStockStems, 0);
        expect(summary.lowStockCount, 0);
        expect(summary.lowStockFlowers, isEmpty);
        expect(summary.recentOrders, isEmpty);
      },
    );
  });

  group('Provider laporan Riverpod', () {
    test(
      'dashboardSummaryProvider dan salesReportProvider membaca SQLite',
      () async {
        await insertFlower(name: 'Mawar', stockStems: 8, lowStockThreshold: 5);
        await insertOrder(
          createdAt: DateTime(2026, 12, 18, 8),
          subtotal: 145000,
          shippingFee: 15000,
          items: const [('Buket Mawar', 1, 145000)],
        );

        final container = ProviderContainer(
          overrides: [
            reportServiceProvider.overrideWith(
              (ref) async =>
                  ReportService(database: database, clock: () => fixedNow),
            ),
          ],
        );
        addTearDown(container.dispose);

        final dashboard = await container.read(dashboardSummaryProvider.future);
        expect(dashboard.todayRevenue, 160000);
        expect(dashboard.todayCompletedCount, 1);
        expect(dashboard.totalStockStems, 8);

        final range = DateRange.forPeriod(ReportPeriod.today, now: fixedNow);
        final report = await container.read(salesReportProvider(range).future);
        expect(report.summary.totalRevenue, 160000);
        expect(report.topProductByQuantity?.productName, 'Buket Mawar');
      },
    );
  });
}
