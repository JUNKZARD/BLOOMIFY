import 'dart:io';

import 'package:bloomify/models/arrangement.dart';
import 'package:bloomify/models/arrangement_type.dart';
import 'package:bloomify/models/business_rule_exception.dart';
import 'package:bloomify/models/customer.dart';
import 'package:bloomify/models/flower.dart';
import 'package:bloomify/models/important_date.dart';
import 'package:bloomify/models/order.dart';
import 'package:bloomify/models/order_draft.dart';
import 'package:bloomify/models/order_item.dart';
import 'package:bloomify/models/order_status.dart';
import 'package:bloomify/services/database_service.dart';
import 'package:bloomify/services/order_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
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
      onUpgrade: DatabaseService.onUpgrade,
    );
  }

  group('SQLite CRUD, Models & Foreign Keys Integration', () {
    late Database db;

    setUp(() async {
      db = await openInMemoryDb();
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'insert, retrieve, update, dan delete data beserta fromMap/toMap',
      () async {
        final flower = Flower(
          name: 'Mawar Merah',
          pricePerStem: 12000,
          stockStems: 50,
          lowStockThreshold: 10,
          createdAt: fixedNow,
        );
        final flowerId = await db.insert(
          'flowers',
          flower.toMap(includeId: false),
        );
        final flowerRows = await db.query(
          'flowers',
          where: 'id = ?',
          whereArgs: [flowerId],
        );
        final loadedFlower = Flower.fromMap(flowerRows.single);
        expect(loadedFlower.id, flowerId);
        expect(loadedFlower.name, 'Mawar Merah');
        expect(loadedFlower.pricePerStem, 12000);
        expect(loadedFlower.stockStems, 50);

        await db.update(
          'flowers',
          {'stock_stems': 40},
          where: 'id = ?',
          whereArgs: [flowerId],
        );
        final updatedRows = await db.query(
          'flowers',
          where: 'id = ?',
          whereArgs: [flowerId],
        );
        expect(Flower.fromMap(updatedRows.single).stockStems, 40);

        final arrangement = Arrangement(
          name: 'Buket Romantis',
          type: ArrangementType.bouquet,
          price: 250000,
          description: 'Buket mawar elegan',
          createdAt: fixedNow,
        );
        final arrangementId = await db.insert(
          'arrangements',
          arrangement.toMap(includeId: false),
        );
        final arrangementRows = await db.query(
          'arrangements',
          where: 'id = ?',
          whereArgs: [arrangementId],
        );
        expect(
          Arrangement.fromMap(arrangementRows.single).type,
          ArrangementType.bouquet,
        );

        final customer = Customer(
          name: 'Sinta',
          phone: '081234567890',
          email: 'sinta@example.com',
          address: 'Denpasar',
          createdAt: fixedNow,
        );
        final customerId = await db.insert(
          'customers',
          customer.toMap(includeId: false),
        );
        final customerRows = await db.query(
          'customers',
          where: 'id = ?',
          whereArgs: [customerId],
        );
        expect(Customer.fromMap(customerRows.single).name, 'Sinta');

        final importantDate = ImportantDate(
          customerId: customerId,
          title: 'Anniversary',
          date: DateTime(2027, 2, 14),
          note: 'Suka bunga lily',
        );
        final dateId = await db.insert(
          'important_dates',
          importantDate.toMap(includeId: false),
        );
        final dateRows = await db.query(
          'important_dates',
          where: 'id = ?',
          whereArgs: [dateId],
        );
        expect(ImportantDate.fromMap(dateRows.single).title, 'Anniversary');

        final deleted = await db.delete(
          'important_dates',
          where: 'id = ?',
          whereArgs: [dateId],
        );
        expect(deleted, 1);
      },
    );

    test('menegakkan foreign key RESTRICT dan CASCADE dengan benar', () async {
      final flowerId = await db.insert(
        'flowers',
        Flower(
          name: 'Lily Putih',
          pricePerStem: 15000,
          stockStems: 20,
          createdAt: fixedNow,
        ).toMap(includeId: false),
      );

      final arrangementId = await db.insert(
        'arrangements',
        Arrangement(
          name: 'Bunga Meja Lily',
          type: ArrangementType.tableFlower,
          price: 180000,
          createdAt: fixedNow,
        ).toMap(includeId: false),
      );

      await db.insert('arrangement_flowers', {
        'arrangement_id': arrangementId,
        'flower_id': flowerId,
        'stems_per_unit': 6,
      });

      // Tidak boleh menghapus flower yang masih direferensikan arrangement_flowers
      await expectLater(
        db.delete('flowers', where: 'id = ?', whereArgs: [flowerId]),
        throwsA(isA<DatabaseException>()),
      );

      final customerId = await db.insert(
        'customers',
        Customer(
          name: 'Budi',
          phone: '081111222333',
          createdAt: fixedNow,
        ).toMap(includeId: false),
      );
      await db.insert(
        'important_dates',
        ImportantDate(
          customerId: customerId,
          title: 'Ulang Tahun',
          date: DateTime(2027, 5, 1),
        ).toMap(includeId: false),
      );

      final orderService = OrderService(database: db, clock: () => fixedNow);
      final orderId = await orderService.createOrder(
        CreateOrderRequest(
          customerId: customerId,
          customerName: 'Budi',
          customerPhone: '081111222333',
          deliveryAddress: 'Badung',
          deliveryDistanceKm: 8,
          deliveryAt: fixedNow.add(const Duration(hours: 5)),
          items: [OrderItemDraft.catalog(arrangementId: arrangementId)],
        ),
      );

      // Menghapus customer akan CASCADE important_dates dan SET NULL orders.customer_id
      await db.delete('customers', where: 'id = ?', whereArgs: [customerId]);
      final remainingDates = await db.query(
        'important_dates',
        where: 'customer_id = ?',
        whereArgs: [customerId],
      );
      expect(remainingDates, isEmpty);

      final orderRow = (await db.query(
        'orders',
        where: 'id = ?',
        whereArgs: [orderId],
      )).single;
      expect(orderRow['customer_id'], isNull);

      // Menghapus order akan CASCADE ke order_items dan order_item_flowers
      await db.delete('orders', where: 'id = ?', whereArgs: [orderId]);
      expect(
        await db.query(
          'order_items',
          where: 'order_id = ?',
          whereArgs: [orderId],
        ),
        isEmpty,
      );
      expect(await db.query('order_item_flowers'), isEmpty);
    });

    test('rollback transaksi saat operasi gagal di tengah transaksi', () async {
      await expectLater(
        db.transaction((txn) async {
          await txn.insert(
            'flowers',
            Flower(
              name: 'Anggrek',
              pricePerStem: 25000,
              stockStems: 10,
              createdAt: fixedNow,
            ).toMap(includeId: false),
          );
          throw StateError('Simulasi kegagalan di tengah transaksi');
        }),
        throwsStateError,
      );

      final rows = await db.query(
        'flowers',
        where: 'name = ?',
        whereArgs: ['Anggrek'],
      );
      expect(rows, isEmpty);
    });
  });

  group('SQLite Persistence After Close and Reopen', () {
    test(
      'data pesanan dan stok tetap tersimpan setelah close dan reopen',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'bloomify_db_test_',
        );
        final dbPath = p.join(tempDir.path, 'bloomify_persist.db');

        try {
          final db1 = await openDatabase(
            dbPath,
            version: DatabaseService.databaseVersion,
            onConfigure: (db) async {
              await db.execute('PRAGMA foreign_keys = ON');
            },
            onCreate: DatabaseService.onCreate,
          );

          final roseId = await db1.insert(
            'flowers',
            Flower(
              name: 'Mawar',
              pricePerStem: 10000,
              stockStems: 25,
              createdAt: fixedNow,
            ).toMap(includeId: false),
          );

          final service1 = OrderService(database: db1, clock: () => fixedNow);
          final orderId = await service1.createOrder(
            CreateOrderRequest(
              customerName: 'Dewi',
              customerPhone: '081999888777',
              deliveryAddress: 'Sanur',
              deliveryDistanceKm: 10,
              deliveryAt: fixedNow.add(const Duration(hours: 4)),
              greetingCard: 'Selamat sukses!',
              items: [
                OrderItemDraft.customBouquet(
                  name: 'Buket Mawar',
                  flowers: [
                    CustomFlowerQuantity(flowerId: roseId, stemsPerBouquet: 12),
                  ],
                ),
              ],
            ),
          );
          await service1.processOrder(orderId);
          await db1.close();

          // Buka kembali database dari file yang sama
          final db2 = await openDatabase(
            dbPath,
            version: DatabaseService.databaseVersion,
            onConfigure: (db) async {
              await db.execute('PRAGMA foreign_keys = ON');
            },
            onCreate: DatabaseService.onCreate,
          );

          final flowerRows = await db2.query(
            'flowers',
            where: 'id = ?',
            whereArgs: [roseId],
          );
          expect(Flower.fromMap(flowerRows.single).stockStems, 13);

          final orderRows = await db2.query(
            'orders',
            where: 'id = ?',
            whereArgs: [orderId],
          );
          final order = Order.fromMap(orderRows.single);
          expect(order.status, OrderStatus.processing);
          expect(order.total, 160000);

          final itemRows = await db2.query(
            'order_items',
            where: 'order_id = ?',
            whereArgs: [orderId],
          );
          expect(
            OrderItem.fromMap(itemRows.single).nameSnapshot,
            'Buket Mawar',
          );

          final movements = await db2.query(
            'stock_movements',
            where: 'order_id = ?',
            whereArgs: [orderId],
          );
          expect(movements.single['quantity_change'], -12);
          expect(movements.single['reason'], 'order_processed');

          await db2.close();
        } finally {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        }
      },
    );
  });

  group('Order Cancel & Status Transitions Integration', () {
    late Database db;
    late OrderService service;
    late int roseId;

    setUp(() async {
      db = await openInMemoryDb();
      service = OrderService(database: db, clock: () => fixedNow);
      roseId = await db.insert(
        'flowers',
        Flower(
          name: 'Mawar',
          pricePerStem: 10000,
          stockStems: 30,
          createdAt: fixedNow,
        ).toMap(includeId: false),
      );
    });

    tearDown(() async {
      await db.close();
    });

    Future<int> createSampleBouquetOrder({int stems = 12}) {
      return service.createOrder(
        CreateOrderRequest(
          customerName: 'Rina',
          customerPhone: '081222333444',
          deliveryAddress: 'Ubud',
          deliveryDistanceKm: 13,
          deliveryAt: fixedNow.add(const Duration(hours: 4)),
          greetingCard: 'Semoga bahagia selalu!',
          items: [
            OrderItemDraft.customBouquet(
              name: 'Buket Mawar',
              flowers: [
                CustomFlowerQuantity(flowerId: roseId, stemsPerBouquet: stems),
              ],
            ),
          ],
        ),
      );
    }

    test('cancelOrder pada pesanan pending tidak mengubah stok', () async {
      final orderId = await createSampleBouquetOrder(stems: 12);
      await service.cancelOrder(orderId, reason: 'Pelanggan batal');

      final order = Order.fromMap(
        (await db.query(
          'orders',
          where: 'id = ?',
          whereArgs: [orderId],
        )).single,
      );
      expect(order.status, OrderStatus.cancelled);
      expect(order.rejectionReason, 'Pelanggan batal');

      final flower = Flower.fromMap(
        (await db.query(
          'flowers',
          where: 'id = ?',
          whereArgs: [roseId],
        )).single,
      );
      expect(flower.stockStems, 30);

      final movements = await db.query(
        'stock_movements',
        where: 'order_id = ?',
        whereArgs: [orderId],
      );
      expect(movements, isEmpty);
    });

    test(
      'cancelOrder pada pesanan processing mengembalikan stok tepat satu kali',
      () async {
        final orderId = await createSampleBouquetOrder(stems: 12);
        await service.processOrder(orderId);

        final stockAfterProcess = Flower.fromMap(
          (await db.query(
            'flowers',
            where: 'id = ?',
            whereArgs: [roseId],
          )).single,
        ).stockStems;
        expect(stockAfterProcess, 18);

        await service.cancelOrder(orderId, reason: 'Batal sebelum dirangkai');

        final stockAfterCancel = Flower.fromMap(
          (await db.query(
            'flowers',
            where: 'id = ?',
            whereArgs: [roseId],
          )).single,
        ).stockStems;
        expect(stockAfterCancel, 30);

        final movements = await db.query(
          'stock_movements',
          where: 'order_id = ?',
          whereArgs: [orderId],
          orderBy: 'id ASC',
        );
        expect(movements.length, 2);
        expect(movements[0]['quantity_change'], -12);
        expect(movements[0]['reason'], 'order_processed');
        expect(movements[1]['quantity_change'], 12);
        expect(movements[1]['reason'], 'order_cancelled');

        // Pembatalan kedua harus ditolak dan tidak menambah stok lagi
        await expectLater(
          service.cancelOrder(orderId),
          throwsA(
            isA<BusinessRuleException>().having(
              (e) => e.code,
              'code',
              'ORDER_CANNOT_BE_CANCELLED',
            ),
          ),
        );

        final stockAfterSecondCancel = Flower.fromMap(
          (await db.query(
            'flowers',
            where: 'id = ?',
            whereArgs: [roseId],
          )).single,
        ).stockStems;
        expect(stockAfterSecondCancel, 30);
      },
    );

    test(
      'alur status valid: pending -> processing -> ready -> on_delivery -> delivered/completed',
      () async {
        final orderId = await createSampleBouquetOrder(stems: 10);

        await service.processOrder(orderId);
        await service.markReady(orderId);
        var order = Order.fromMap(
          (await db.query(
            'orders',
            where: 'id = ?',
            whereArgs: [orderId],
          )).single,
        );
        expect(order.status, OrderStatus.ready);
        expect(order.deliveryStatus, DeliveryStatus.waiting);

        await service.startDelivery(orderId);
        order = Order.fromMap(
          (await db.query(
            'orders',
            where: 'id = ?',
            whereArgs: [orderId],
          )).single,
        );
        expect(order.status, OrderStatus.ready);
        expect(order.deliveryStatus, DeliveryStatus.onDelivery);

        // Pesanan yang sedang dikirim tidak bisa dibatalkan lewat alur biasa
        await expectLater(
          service.cancelOrder(orderId),
          throwsA(isA<BusinessRuleException>()),
        );

        await service.markDelivered(orderId);
        order = Order.fromMap(
          (await db.query(
            'orders',
            where: 'id = ?',
            whereArgs: [orderId],
          )).single,
        );
        expect(order.deliveryStatus, DeliveryStatus.delivered);
        expect(order.status, OrderStatus.completed);

        // Pesanan delivered/completed tidak dapat dibatalkan atau diubah lagi
        await expectLater(
          service.cancelOrder(orderId),
          throwsA(isA<BusinessRuleException>()),
        );
        await expectLater(
          service.markReady(orderId),
          throwsA(isA<BusinessRuleException>()),
        );
        await expectLater(
          service.startDelivery(orderId),
          throwsA(isA<BusinessRuleException>()),
        );
        await expectLater(
          service.markDelivered(orderId),
          throwsA(isA<BusinessRuleException>()),
        );
      },
    );

    test('transisi status ilegal ditolak', () async {
      final orderId = await createSampleBouquetOrder(stems: 10);

      // Pending tidak boleh langsung ready / on_delivery / delivered
      await expectLater(
        service.markReady(orderId),
        throwsA(isA<BusinessRuleException>()),
      );
      await expectLater(
        service.startDelivery(orderId),
        throwsA(isA<BusinessRuleException>()),
      );
      await expectLater(
        service.markDelivered(orderId),
        throwsA(isA<BusinessRuleException>()),
      );

      // Rejected tidak dapat diproses atau dibatalkan
      final insufficientOrderId = await createSampleBouquetOrder(stems: 50);
      final rejectedResult = await service.processOrder(insufficientOrderId);
      expect(rejectedResult.processed, isFalse);

      await expectLater(
        service.processOrder(insufficientOrderId),
        throwsA(isA<BusinessRuleException>()),
      );
      await expectLater(
        service.cancelOrder(insufficientOrderId),
        throwsA(isA<BusinessRuleException>()),
      );

      // Cancelled tidak dapat diproses
      await service.cancelOrder(orderId);
      await expectLater(
        service.processOrder(orderId),
        throwsA(isA<BusinessRuleException>()),
      );
    });
  });
}
