import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:bloomify/models/business_rule_exception.dart';
import 'package:bloomify/services/database_service.dart';
import 'package:bloomify/services/order_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database database;
  late int roseId;
  late int lilyId;
  late int orderId;

  Future<int> createTestOrder({
    required int roseNeeded,
    required int lilyNeeded,
    required int roseStock,
    required int lilyStock,
  }) async {
    final now = DateTime(2026, 12, 17, 10).millisecondsSinceEpoch;

    roseId = await database.insert('flowers', {
      'name': 'Mawar',
      'price_per_stem': 10000,
      'stock_stems': roseStock,
      'low_stock_threshold': 5,
      'created_at': now,
    });

    lilyId = await database.insert('flowers', {
      'name': 'Lily',
      'price_per_stem': 15000,
      'stock_stems': lilyStock,
      'low_stock_threshold': 5,
      'created_at': now,
    });

    orderId = await database.insert('orders', {
      'customer_name': 'Pelanggan Test',
      'customer_phone': '08123456789',
      'delivery_address': 'Denpasar',
      'delivery_distance_km': 5.0,
      'delivery_at': now + const Duration(days: 1).inMilliseconds,
      'greeting_card': 'Selamat!',
      'subtotal': 145000,
      'shipping_fee': 15000,
      'total': 160000,
      'status': 'pending',
      'delivery_status': 'waiting',
      'created_at': now,
    });

    final itemId = await database.insert('order_items', {
      'order_id': orderId,
      'name_snapshot': 'Buket Custom',
      'arrangement_type': 'bouquet',
      'quantity': 1,
      'unit_price': 145000,
      'line_total': 145000,
    });

    await database.insert('order_item_flowers', {
      'order_item_id': itemId,
      'flower_id': roseId,
      'flower_name_snapshot': 'Mawar',
      'stems_required': roseNeeded,
    });

    await database.insert('order_item_flowers', {
      'order_item_id': itemId,
      'flower_id': lilyId,
      'flower_name_snapshot': 'Lily',
      'stems_required': lilyNeeded,
    });

    return orderId;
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
  });

  tearDown(() async {
    await database.close();
  });

  test('stok cukup: pesanan diproses dan seluruh stok dikurangi', () async {
    final id = await createTestOrder(
      roseNeeded: 12,
      lilyNeeded: 2,
      roseStock: 20,
      lilyStock: 10,
    );

    final service = OrderService(database: database);
    final result = await service.processOrder(id);

    expect(result.processed, isTrue);

    final rose = await database.query(
      'flowers',
      where: 'id = ?',
      whereArgs: [roseId],
    );
    final lily = await database.query(
      'flowers',
      where: 'id = ?',
      whereArgs: [lilyId],
    );
    final order = await database.query(
      'orders',
      where: 'id = ?',
      whereArgs: [id],
    );

    expect(rose.first['stock_stems'], 8);
    expect(lily.first['stock_stems'], 8);
    expect(order.first['status'], 'processing');

    final movements = await database.query('stock_movements');
    expect(movements, hasLength(2));
  });

  test(
    'stok salah satu bunga kurang: pesanan ditolak dan semua stok tetap',
    () async {
      final id = await createTestOrder(
        roseNeeded: 12,
        lilyNeeded: 5,
        roseStock: 20,
        lilyStock: 2,
      );

      final service = OrderService(database: database);
      final result = await service.processOrder(id);

      expect(result.processed, isFalse);
      expect(result.shortages, hasLength(1));

      final rose = await database.query(
        'flowers',
        where: 'id = ?',
        whereArgs: [roseId],
      );
      final lily = await database.query(
        'flowers',
        where: 'id = ?',
        whereArgs: [lilyId],
      );
      final order = await database.query(
        'orders',
        where: 'id = ?',
        whereArgs: [id],
      );
      final movements = await database.query('stock_movements');

      expect(rose.first['stock_stems'], 20);
      expect(lily.first['stock_stems'], 2);
      expect(order.first['status'], 'rejected');
      expect(order.first['rejection_reason'], isNotNull);
      expect(movements, isEmpty);
    },
  );

  test(
    'pesanan yang sudah diproses tidak boleh mengurangi stok dua kali',
    () async {
      final id = await createTestOrder(
        roseNeeded: 12,
        lilyNeeded: 2,
        roseStock: 20,
        lilyStock: 10,
      );

      final service = OrderService(database: database);
      await service.processOrder(id);

      expect(service.processOrder(id), throwsA(isA<BusinessRuleException>()));

      final rose = await database.query(
        'flowers',
        where: 'id = ?',
        whereArgs: [roseId],
      );
      expect(rose.first['stock_stems'], 8);
    },
  );
}
