import 'package:bloomify/models/order_draft.dart';
import 'package:bloomify/models/order_status.dart';
import 'package:bloomify/providers/database_provider.dart';
import 'package:bloomify/providers/order_providers.dart';
import 'package:bloomify/services/database_service.dart';
import 'package:bloomify/services/flower_service.dart';
import 'package:bloomify/services/order_service.dart';
import 'package:bloomify/ui/screens/create_order_screen.dart';
import 'package:bloomify/ui/screens/order_detail_screen.dart';
import 'package:bloomify/ui/screens/orders_screen.dart';
import 'package:bloomify/ui/theme/bloomify_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final fixedNow = DateTime(2026, 12, 17, 10);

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

  Widget wrapWithApp(Database db, Widget child) {
    return ProviderScope(
      overrides: [
        databaseProvider.overrideWith((ref) async => db),
        orderServiceProvider.overrideWith(
          (ref) async => OrderService(database: db, clock: () => fixedNow),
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

  group('OrdersScreen Widget Tests', () {
    testWidgets('menampilkan daftar pesanan dan filter status bekerja', (
      tester,
    ) async {
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
        final flowerService = FlowerService(
          database: db,
          clock: () => fixedNow,
        );
        final orderService = OrderService(database: db, clock: () => fixedNow);

        final roseId = await flowerService.createFlower(
          name: 'Mawar',
          pricePerStem: 10000,
          stockStems: 50,
        );

        await orderService.createOrder(
          CreateOrderRequest(
            customerName: 'Sinta',
            customerPhone: '081111',
            deliveryAddress: 'Denpasar',
            deliveryDistanceKm: 10,
            deliveryAt: fixedNow.add(const Duration(hours: 5)),
            items: [
              OrderItemDraft.customBouquet(
                name: 'Buket Sinta',
                flowers: [
                  CustomFlowerQuantity(flowerId: roseId, stemsPerBouquet: 10),
                ],
              ),
            ],
          ),
        );

        final processedId = await orderService.createOrder(
          CreateOrderRequest(
            customerName: 'Budi',
            customerPhone: '082222',
            deliveryAddress: 'Sanur',
            deliveryDistanceKm: 5,
            deliveryAt: fixedNow.add(const Duration(hours: 6)),
            items: [
              OrderItemDraft.customBouquet(
                name: 'Buket Budi',
                flowers: [
                  CustomFlowerQuantity(flowerId: roseId, stemsPerBouquet: 5),
                ],
              ),
            ],
          ),
        );
        await orderService.processOrder(processedId);
      });

      try {
        await tester.pumpWidget(wrapWithApp(db, const OrdersScreen()));
        await pumpUntilSettledWithRealAsync(tester);

        expect(find.text('Pesanan'), findsOneWidget);
        expect(find.textContaining('Sinta'), findsOneWidget);
        expect(find.textContaining('Budi'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilterChip, 'Diproses'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Budi'), findsOneWidget);
        expect(find.textContaining('Sinta'), findsNothing);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });

    testWidgets('menampilkan empty state saat belum ada pesanan', (
      tester,
    ) async {
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
      });

      try {
        await tester.pumpWidget(wrapWithApp(db, const OrdersScreen()));
        await pumpUntilSettledWithRealAsync(tester);

        expect(find.text('Belum Ada Pesanan'), findsOneWidget);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });
  });

  group('CreateOrderScreen Widget Tests', () {
    testWidgets(
      'memvalidasi input dan menyimpan pesanan buket custom tanpa memotong stok',
      (tester) async {
        late Database db;
        late int roseId;
        await tester.runAsync(() async {
          db = await openInMemoryDb();
          final flowerService = FlowerService(
            database: db,
            clock: () => fixedNow,
          );
          roseId = await flowerService.createFlower(
            name: 'Mawar',
            pricePerStem: 10000,
            stockStems: 30,
          );
        });

        try {
          await tester.pumpWidget(
            wrapWithApp(db, CreateOrderScreen(initialNow: fixedNow)),
          );
          await pumpUntilSettledWithRealAsync(tester);

          // Validasi form kosong
          await tester.ensureVisible(
            find.byKey(const Key('create_order_submit_button')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('create_order_submit_button')));
          await tester.pump();
          await tester.ensureVisible(
            find.byKey(const Key('order_customer_name_field')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Nama pelanggan wajib diisi.'), findsOneWidget);

          // Isi data valid + kartu ucapan > 150 karakter
          await tester.enterText(
            find.byKey(const Key('order_customer_name_field')),
            'Rina',
          );
          await tester.enterText(
            find.byKey(const Key('order_customer_phone_field')),
            '08123456789',
          );
          await tester.enterText(
            find.byKey(const Key('order_delivery_address_field')),
            'Ubud',
          );
          await tester.enterText(
            find.byKey(const Key('order_distance_field')),
            '13',
          );
          await tester.enterText(
            find.byKey(const Key('order_greeting_field')),
            'a' * 160,
          );

          await tester.ensureVisible(
            find.byKey(const Key('create_order_submit_button')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('create_order_submit_button')));
          await tester.pump();
          await tester.ensureVisible(
            find.byKey(const Key('order_greeting_field')),
          );
          await tester.pumpAndSettle();
          expect(
            find.text('Kartu ucapan maksimal 150 karakter.'),
            findsOneWidget,
          );

          // Perbaiki kartu ucapan & tambah buket custom 12 mawar
          await tester.enterText(
            find.byKey(const Key('order_greeting_field')),
            'Selamat ulang tahun!',
          );
          await tester.ensureVisible(
            find.byKey(const Key('add_custom_flower_button')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('add_custom_flower_button')));
          await tester.pumpAndSettle();

          await tester.ensureVisible(
            find.byKey(const Key('custom_stems_field_0')),
          );
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const Key('custom_stems_field_0')),
            '12',
          );
          await tester.pump();

          // Live total: 145.000 + 30.000 = Rp175.000
          expect(find.text('Rp175.000'), findsOneWidget);

          await tester.ensureVisible(
            find.byKey(const Key('create_order_submit_button')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('create_order_submit_button')));
          await pumpUntilSettledWithRealAsync(tester);

          late List<Map<String, Object?>> orders;
          late List<Map<String, Object?>> flowers;
          await tester.runAsync(() async {
            orders = await db.query('orders');
            flowers = await db.query(
              'flowers',
              where: 'id = ?',
              whereArgs: [roseId],
            );
          });

          expect(orders.length, 1);
          expect(orders.single['total'], 175000);
          expect(orders.single['status'], 'pending');
          expect(flowers.single['stock_stems'], 30);
        } finally {
          await tester.runAsync(() => db.close());
        }
      },
    );
  });

  group('OrderDetailScreen Widget Tests', () {
    testWidgets(
      'proses pesanan memotong stok dan cancel pesanan mengembalikan stok',
      (tester) async {
        late Database db;
        late int roseId;
        late int orderId;

        await tester.runAsync(() async {
          db = await openInMemoryDb();
          final flowerService = FlowerService(
            database: db,
            clock: () => fixedNow,
          );
          final orderService = OrderService(
            database: db,
            clock: () => fixedNow,
          );
          roseId = await flowerService.createFlower(
            name: 'Mawar',
            pricePerStem: 10000,
            stockStems: 25,
          );
          orderId = await orderService.createOrder(
            CreateOrderRequest(
              customerName: 'Dewi',
              customerPhone: '081999',
              deliveryAddress: 'Denpasar',
              deliveryDistanceKm: 10,
              deliveryAt: fixedNow.add(const Duration(hours: 4)),
              items: [
                OrderItemDraft.customBouquet(
                  name: 'Buket Dewi',
                  flowers: [
                    CustomFlowerQuantity(flowerId: roseId, stemsPerBouquet: 12),
                  ],
                ),
              ],
            ),
          );
        });

        try {
          await tester.pumpWidget(
            wrapWithApp(db, OrderDetailScreen(orderId: orderId)),
          );
          await pumpUntilSettledWithRealAsync(tester);

          expect(find.text('Dewi'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.byKey(const Key('process_order_button')),
            200,
          );
          await tester.tap(find.byKey(const Key('process_order_button')));
          await pumpUntilSettledWithRealAsync(tester);

          late int stockAfterProcess;
          late String statusAfterProcess;
          await tester.runAsync(() async {
            final flowerRow = (await db.query(
              'flowers',
              where: 'id = ?',
              whereArgs: [roseId],
            )).single;
            stockAfterProcess = (flowerRow['stock_stems'] as num).toInt();
            final orderRow = (await db.query(
              'orders',
              where: 'id = ?',
              whereArgs: [orderId],
            )).single;
            statusAfterProcess = orderRow['status'] as String;
          });
          expect(stockAfterProcess, 13);
          expect(statusAfterProcess, OrderStatus.processing.dbValue);

          // Batalkan pesanan yang sudah diproses -> stok kembali ke 25
          ScaffoldMessenger.of(
            tester.element(find.byType(OrderDetailScreen)),
          ).hideCurrentSnackBar();
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.byKey(const Key('cancel_order_button')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(find.byKey(const Key('cancel_order_button')));
          await tester.pumpAndSettle();

          await tester.tap(find.widgetWithText(FilledButton, 'Ya, Batalkan'));
          await pumpUntilSettledWithRealAsync(tester);

          late int stockAfterCancel;
          late String statusAfterCancel;
          await tester.runAsync(() async {
            final flowerRow = (await db.query(
              'flowers',
              where: 'id = ?',
              whereArgs: [roseId],
            )).single;
            stockAfterCancel = (flowerRow['stock_stems'] as num).toInt();
            final orderRow = (await db.query(
              'orders',
              where: 'id = ?',
              whereArgs: [orderId],
            )).single;
            statusAfterCancel = orderRow['status'] as String;
          });
          expect(stockAfterCancel, 25);
          expect(statusAfterCancel, OrderStatus.cancelled.dbValue);
        } finally {
          await tester.runAsync(() => db.close());
        }
      },
    );

    testWidgets('menolak pesanan ketika stok tidak mencukupi', (tester) async {
      late Database db;
      late int roseId;
      late int orderId;

      await tester.runAsync(() async {
        db = await openInMemoryDb();
        final flowerService = FlowerService(
          database: db,
          clock: () => fixedNow,
        );
        final orderService = OrderService(database: db, clock: () => fixedNow);
        roseId = await flowerService.createFlower(
          name: 'Mawar',
          pricePerStem: 10000,
          stockStems: 5,
        );
        orderId = await orderService.createOrder(
          CreateOrderRequest(
            customerName: 'Ayu',
            customerPhone: '081888',
            deliveryAddress: 'Jimbaran',
            deliveryDistanceKm: 10,
            deliveryAt: fixedNow.add(const Duration(hours: 4)),
            items: [
              OrderItemDraft.customBouquet(
                name: 'Buket Ayu',
                flowers: [
                  CustomFlowerQuantity(flowerId: roseId, stemsPerBouquet: 12),
                ],
              ),
            ],
          ),
        );
      });

      try {
        await tester.pumpWidget(
          wrapWithApp(db, OrderDetailScreen(orderId: orderId)),
        );
        await pumpUntilSettledWithRealAsync(tester);

        await tester.scrollUntilVisible(
          find.byKey(const Key('process_order_button')),
          200,
        );
        await tester.tap(find.byKey(const Key('process_order_button')));
        await pumpUntilSettledWithRealAsync(tester);

        expect(find.text('Pesanan Ditolak'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, 'Tutup'));
        await tester.pumpAndSettle();

        late int stockAfterReject;
        late String statusAfterReject;
        await tester.runAsync(() async {
          final flowerRow = (await db.query(
            'flowers',
            where: 'id = ?',
            whereArgs: [roseId],
          )).single;
          stockAfterReject = (flowerRow['stock_stems'] as num).toInt();
          final orderRow = (await db.query(
            'orders',
            where: 'id = ?',
            whereArgs: [orderId],
          )).single;
          statusAfterReject = orderRow['status'] as String;
        });
        expect(stockAfterReject, 5);
        expect(statusAfterReject, OrderStatus.rejected.dbValue);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });
  });
}
