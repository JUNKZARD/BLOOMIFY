import 'package:bloomify/providers/database_provider.dart';
import 'package:bloomify/providers/report_providers.dart';
import 'package:bloomify/services/database_service.dart';
import 'package:bloomify/services/report_service.dart';
import 'package:bloomify/ui/screens/dashboard_screen.dart';
import 'package:bloomify/ui/screens/reports_screen.dart';
import 'package:bloomify/ui/theme/bloomify_theme.dart';
import 'package:bloomify/ui/widgets/summary_stat_card.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final fixedNow = DateTime(2026, 12, 18, 10);

  Future<Database> openInMemoryDb() {
    return openDatabase(
      inMemoryDatabasePath,
      singleInstance: false,
      version: DatabaseService.databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: DatabaseService.onCreate,
    );
  }

  Widget wrapWithApp(
    Database db,
    Widget child, {
    Future<ReportService> Function()? reportService,
  }) {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWith((ref) async => db),
        reportServiceProvider.overrideWith(
          (ref) => reportService != null
              ? reportService()
              : Future.value(
                  ReportService(database: db, clock: () => fixedNow),
                ),
        ),
      ],
      child: MaterialApp(theme: BloomifyTheme.light, home: child),
    );
  }

  Future<void> pumpUntilSettledWithRealAsync(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapPeriodChip(WidgetTester tester, String period) async {
    final chip = find.byKey(Key('report_period_$period'));
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pump();
    await pumpUntilSettledWithRealAsync(tester);
  }

  void useTallSurface(WidgetTester tester, {double height = 2400}) {
    tester.view.physicalSize = Size(800, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<int> insertOrder(
    Database db, {
    required DateTime createdAt,
    required String customerName,
    String status = 'completed',
    String deliveryStatus = 'waiting',
    int subtotal = 100000,
    int shippingFee = 15000,
    List<(String, int, int)> items = const [],
  }) async {
    final orderId = await db.insert('orders', {
      'customer_name': customerName,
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
      await db.insert('order_items', {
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

  Future<int> insertFlower(
    Database db, {
    required String name,
    required int stockStems,
    required int lowStockThreshold,
    int isActive = 1,
  }) {
    return db.insert('flowers', {
      'name': name,
      'price_per_stem': 10000,
      'stock_stems': stockStems,
      'low_stock_threshold': lowStockThreshold,
      'is_active': isActive,
      'created_at': fixedNow.millisecondsSinceEpoch,
    });
  }

  Future<void> seedReportData(Database db) async {
    await insertOrder(
      db,
      createdAt: DateTime(2026, 12, 18, 9),
      customerName: 'Sinta',
      subtotal: 145000,
      shippingFee: 15000,
      items: const [('Buket Mawar', 1, 145000)],
    );
    await insertOrder(
      db,
      createdAt: DateTime(2026, 12, 15, 11),
      customerName: 'Budi',
      subtotal: 65000,
      shippingFee: 15000,
      items: const [('Lily', 2, 32500)],
    );
    // Pending tidak boleh memengaruhi laporan.
    await insertOrder(
      db,
      createdAt: DateTime(2026, 12, 18, 9, 30),
      customerName: 'Andi',
      status: 'pending',
      subtotal: 500000,
      shippingFee: 15000,
      items: const [('Pesanan Pending', 5, 100000)],
    );
  }

  group('DashboardScreen Widget Tests', () {
    testWidgets(
      'menampilkan penjualan hari ini, status, stok menipis, dan pesanan terbaru dari SQLite',
      (tester) async {
        useTallSurface(tester, height: 2200);
        late Database db;
        await tester.runAsync(() async {
          db = await openInMemoryDb();
          await insertFlower(
            db,
            name: 'Mawar',
            stockStems: 20,
            lowStockThreshold: 5,
          );
          await insertFlower(
            db,
            name: 'Lily',
            stockStems: 3,
            lowStockThreshold: 5,
          );
          await insertFlower(
            db,
            name: 'Bunga Arsip',
            stockStems: 1,
            lowStockThreshold: 5,
            isActive: 0,
          );
          await insertOrder(
            db,
            createdAt: DateTime(2026, 12, 18, 9),
            customerName: 'Sinta',
            subtotal: 145000,
            shippingFee: 15000,
            items: const [('Buket Mawar', 1, 145000)],
          );
          await insertOrder(
            db,
            createdAt: DateTime(2026, 12, 18, 9, 5),
            customerName: 'Budi',
            status: 'pending',
          );
          await insertOrder(
            db,
            createdAt: DateTime(2026, 12, 18, 9, 10),
            customerName: 'Andi',
            status: 'processing',
          );
          await insertOrder(
            db,
            createdAt: DateTime(2026, 12, 18, 9, 15),
            customerName: 'Dewi',
            status: 'ready',
            deliveryStatus: 'on_delivery',
          );
        });

        try {
          await tester.pumpWidget(wrapWithApp(db, const DashboardScreen()));
          await pumpUntilSettledWithRealAsync(tester);

          expect(find.text('Total Penjualan Hari Ini'), findsOneWidget);
          expect(
            tester
                .widget<Text>(find.byKey(const Key('dashboard_today_revenue')))
                .data,
            'Rp160.000',
          );
          expect(find.text('1 transaksi selesai hari ini'), findsOneWidget);

          Finder statLabel(String label) => find.descendant(
            of: find.byType(SummaryStatCard),
            matching: find.text(label),
          );
          expect(statLabel('Transaksi Selesai'), findsOneWidget);
          expect(statLabel('Menunggu Proses'), findsOneWidget);
          expect(statLabel('Diproses'), findsOneWidget);
          expect(statLabel('Dalam Pengiriman'), findsOneWidget);
          expect(
            find.descendant(
              of: find.widgetWithText(SummaryStatCard, 'Transaksi Selesai'),
              matching: find.text('1'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.widgetWithText(SummaryStatCard, 'Dalam Pengiriman'),
              matching: find.text('1'),
            ),
            findsOneWidget,
          );

          expect(find.text('Ringkasan Stok Bunga'), findsOneWidget);
          expect(find.text('Daftar Stok Menipis'), findsOneWidget);
          expect(find.text('Lily'), findsOneWidget);
          expect(find.text('Tersisa 3 tangkai (minimum 5)'), findsOneWidget);
          expect(find.text('Bunga Arsip'), findsNothing);
          expect(
            find.text('Semua stok bunga berada di atas batas minimum.'),
            findsNothing,
          );

          expect(find.text('Pesanan Terbaru'), findsOneWidget);
          expect(find.textContaining('Sinta'), findsOneWidget);
          expect(find.textContaining('Budi'), findsOneWidget);

          expect(find.text('Laporan Penjualan'), findsOneWidget);
        } finally {
          await tester.runAsync(() => db.close());
        }
      },
    );

    testWidgets('menampilkan empty state saat belum ada data', (tester) async {
      useTallSurface(tester, height: 2200);
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
      });

      try {
        await tester.pumpWidget(wrapWithApp(db, const DashboardScreen()));
        await pumpUntilSettledWithRealAsync(tester);

        expect(find.text('Rp0'), findsOneWidget);
        expect(find.text('0 transaksi selesai hari ini'), findsOneWidget);
        expect(
          find.text('Semua stok bunga berada di atas batas minimum.'),
          findsOneWidget,
        );
        expect(find.text('Belum ada pesanan masuk.'), findsOneWidget);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });

    testWidgets('menampilkan error state saat database gagal dibaca', (
      tester,
    ) async {
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
      });

      try {
        await tester.pumpWidget(
          wrapWithApp(
            db,
            const DashboardScreen(),
            reportService: () =>
                Future<ReportService>.error(Exception('database error')),
          ),
        );
        await pumpUntilSettledWithRealAsync(tester);

        expect(
          find.textContaining('Gagal memuat ringkasan dashboard'),
          findsOneWidget,
        );
        expect(find.text('Coba Lagi'), findsOneWidget);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });

    testWidgets('tampilan sempit tidak overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
        await insertFlower(
          db,
          name: 'Mawar Putih',
          stockStems: 2,
          lowStockThreshold: 5,
        );
        await seedReportData(db);
      });

      try {
        await tester.pumpWidget(wrapWithApp(db, const DashboardScreen()));
        await pumpUntilSettledWithRealAsync(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Total Penjualan Hari Ini'), findsOneWidget);

        await tester.pumpWidget(
          wrapWithApp(db, ReportsScreen(initialNow: fixedNow)),
        );
        await pumpUntilSettledWithRealAsync(tester);
        expect(tester.takeException(), isNull);
        expect(find.byType(BarChart), findsOneWidget);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });
  });

  group('ReportsScreen Widget Tests', () {
    testWidgets(
      'menampilkan ringkasan, grafik, dan produk untuk periode Hari Ini',
      (tester) async {
        useTallSurface(tester);
        late Database db;
        await tester.runAsync(() async {
          db = await openInMemoryDb();
          await seedReportData(db);
        });

        try {
          await tester.pumpWidget(
            wrapWithApp(db, ReportsScreen(initialNow: fixedNow)),
          );
          await pumpUntilSettledWithRealAsync(tester);

          expect(find.text('Laporan Penjualan'), findsOneWidget);
          expect(find.text('Periode: 18 Des 2026'), findsOneWidget);
          expect(find.text('Total Pendapatan'), findsOneWidget);
          // Total pendapatan dan rata-rata transaksi (1 transaksi) sama-sama Rp160.000.
          expect(find.text('Rp160.000'), findsNWidgets(2));
          expect(find.text('Rp145.000'), findsNWidgets(2));
          expect(find.text('Transaksi Berhasil'), findsOneWidget);
          expect(find.text('Rata-rata Transaksi'), findsOneWidget);
          expect(find.text('Grafik Penjualan'), findsOneWidget);
          expect(find.byType(BarChart), findsOneWidget);
          expect(find.text('Produk Terlaris'), findsOneWidget);
          expect(find.text('Pendapatan Produk Tertinggi'), findsOneWidget);
          expect(find.text('Buket Mawar'), findsNWidgets(2));
          expect(find.text('Lily'), findsNothing);
          expect(find.text('Pesanan Pending'), findsNothing);
        } finally {
          await tester.runAsync(() => db.close());
        }
      },
    );

    testWidgets('filter periode mengubah hasil query dari SQLite', (
      tester,
    ) async {
      useTallSurface(tester);
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
        await seedReportData(db);
      });

      try {
        await tester.pumpWidget(
          wrapWithApp(db, ReportsScreen(initialNow: fixedNow)),
        );
        await pumpUntilSettledWithRealAsync(tester);

        expect(find.text('Rp160.000'), findsNWidgets(2));

        await tapPeriodChip(tester, 'last7Days');

        expect(find.text('Periode: 12 Des 2026 – 18 Des 2026'), findsOneWidget);
        expect(find.text('Rp240.000'), findsOneWidget);
        expect(find.text('Rp120.000'), findsOneWidget);
        expect(find.text('Buket Mawar'), findsNWidgets(2));
        expect(find.text('Lily'), findsNWidgets(2));

        await tapPeriodChip(tester, 'thisMonth');

        expect(find.text('Periode: 01 Des 2026 – 31 Des 2026'), findsOneWidget);
        expect(find.text('Rp240.000'), findsOneWidget);

        await tapPeriodChip(tester, 'last30Days');

        expect(find.text('Periode: 19 Nov 2026 – 18 Des 2026'), findsOneWidget);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });

    testWidgets(
      'menampilkan empty state saat periode tidak memiliki penjualan selesai',
      (tester) async {
        useTallSurface(tester);
        late Database db;
        await tester.runAsync(() async {
          db = await openInMemoryDb();
          await insertOrder(
            db,
            createdAt: DateTime(2026, 12, 18, 9),
            customerName: 'Andi',
            status: 'pending',
          );
        });

        try {
          await tester.pumpWidget(
            wrapWithApp(db, ReportsScreen(initialNow: fixedNow)),
          );
          await pumpUntilSettledWithRealAsync(tester);

          expect(find.text('Belum Ada Penjualan'), findsOneWidget);
          expect(
            find.text(
              'Tidak ada pesanan selesai pada periode ini. Coba pilih periode lain.',
            ),
            findsOneWidget,
          );
          expect(find.byType(BarChart), findsNothing);
        } finally {
          await tester.runAsync(() => db.close());
        }
      },
    );

    testWidgets('filter Rentang Kustom membuka pemilih tanggal', (
      tester,
    ) async {
      useTallSurface(tester);
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
        await seedReportData(db);
      });

      try {
        await tester.pumpWidget(
          wrapWithApp(db, ReportsScreen(initialNow: fixedNow)),
        );
        await pumpUntilSettledWithRealAsync(tester);

        final customChip = find.byKey(const Key('report_period_custom'));
        await tester.ensureVisible(customChip);
        await tester.pumpAndSettle();
        await tester.tap(customChip);
        await tester.pumpAndSettle();

        expect(find.text('Pilih rentang tanggal laporan'), findsOneWidget);

        await tester.tap(find.byType(CloseButton));
        await tester.pumpAndSettle();

        expect(find.text('Pilih rentang tanggal laporan'), findsNothing);
        expect(find.text('Periode: 18 Des 2026'), findsOneWidget);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });

    testWidgets('memilih rentang kustom menerapkan filter ke laporan', (
      tester,
    ) async {
      useTallSurface(tester);
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
        await seedReportData(db);
      });

      try {
        await tester.pumpWidget(
          wrapWithApp(db, ReportsScreen(initialNow: fixedNow)),
        );
        await pumpUntilSettledWithRealAsync(tester);

        expect(find.text('Periode: 18 Des 2026'), findsOneWidget);

        final customChip = find.byKey(const Key('report_period_custom'));
        await tester.ensureVisible(customChip);
        await tester.pumpAndSettle();
        await tester.tap(customChip);
        await tester.pumpAndSettle();

        await tester.tap(find.text('14'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('15'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Terapkan'));
        await tester.pump();
        await pumpUntilSettledWithRealAsync(tester);

        expect(find.text('Periode: 14 Des 2026 – 15 Des 2026'), findsOneWidget);
        expect(find.text('Rp80.000'), findsNWidgets(2));
        expect(find.text('Rp65.000'), findsNWidgets(2));
        expect(find.text('Buket Mawar'), findsNothing);
        expect(find.text('Lily'), findsNWidgets(2));
      } finally {
        await tester.runAsync(() => db.close());
      }
    });

    testWidgets('menampilkan error state saat laporan gagal dimuat', (
      tester,
    ) async {
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
      });

      try {
        await tester.pumpWidget(
          wrapWithApp(
            db,
            ReportsScreen(initialNow: fixedNow),
            reportService: () =>
                Future<ReportService>.error(Exception('database error')),
          ),
        );
        await pumpUntilSettledWithRealAsync(tester);

        expect(
          find.textContaining('Gagal memuat laporan penjualan'),
          findsOneWidget,
        );
        expect(find.text('Coba Lagi'), findsOneWidget);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });
  });
}
