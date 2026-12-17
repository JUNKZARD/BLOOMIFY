import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:bloomify/models/arrangement_type.dart';
import 'package:bloomify/models/business_rule_exception.dart';
import 'package:bloomify/models/order_draft.dart';
import 'package:bloomify/services/database_service.dart';
import 'package:bloomify/services/order_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database database;
  late int roseId;
  late int boardId;
  late DateTime fixedNow;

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

    fixedNow = DateTime(2026, 12, 17, 10);
    roseId = await database.insert('flowers', {
      'name': 'Mawar',
      'price_per_stem': 10000,
      'stock_stems': 30,
      'low_stock_threshold': 5,
      'created_at': fixedNow.millisecondsSinceEpoch,
    });

    boardId = await database.insert('arrangements', {
      'name': 'Papan Ucapan Premium',
      'type': ArrangementType.congratulatoryBoard.dbValue,
      'price': 350000,
      'description': 'Papan ucapan dengan rangkaian bunga.',
      'is_active': 1,
      'created_at': fixedNow.millisecondsSinceEpoch,
    });

    await database.insert('arrangement_flowers', {
      'arrangement_id': boardId,
      'flower_id': roseId,
      'stems_per_unit': 10,
    });
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'createOrder menghitung harga custom, ongkir, dan tidak mengurangi stok',
    () async {
      final service = OrderService(database: database, clock: () => fixedNow);
      final orderId = await service.createOrder(
        CreateOrderRequest(
          customerName: 'Pelanggan Uji',
          customerPhone: '08123456789',
          deliveryAddress: 'Denpasar',
          deliveryDistanceKm: 13,
          deliveryAt: fixedNow.add(const Duration(hours: 4)),
          greetingCard: 'Selamat ulang tahun!',
          items: [
            OrderItemDraft.customBouquet(
              name: 'Buket Mawar Merah',
              flowers: [
                CustomFlowerQuantity(flowerId: roseId, stemsPerBouquet: 12),
              ],
            ),
          ],
        ),
      );

      final orderRows = await database.query(
        'orders',
        where: 'id = ?',
        whereArgs: [orderId],
      );
      final itemRows = await database.query(
        'order_items',
        where: 'order_id = ?',
        whereArgs: [orderId],
      );
      final requirementRows = await database.query('order_item_flowers');
      final flowerRows = await database.query(
        'flowers',
        where: 'id = ?',
        whereArgs: [roseId],
      );

      expect(orderRows.single['subtotal'], 145000);
      expect(orderRows.single['shipping_fee'], 30000);
      expect(orderRows.single['total'], 175000);
      expect(orderRows.single['status'], 'pending');
      expect(itemRows.single['name_snapshot'], 'Buket Mawar Merah');
      expect(requirementRows.single['stems_required'], 12);
      expect(flowerRows.single['stock_stems'], 30);
    },
  );

  test(
    'createOrder menolak papan ucapan yang dipesan 8 jam sebelumnya',
    () async {
      final service = OrderService(database: database, clock: () => fixedNow);

      expect(
        service.createOrder(
          CreateOrderRequest(
            customerName: 'Pelanggan Uji',
            customerPhone: '08123456789',
            deliveryAddress: 'Denpasar',
            deliveryDistanceKm: 5,
            deliveryAt: fixedNow.add(const Duration(hours: 8)),
            items: [OrderItemDraft.catalog(arrangementId: boardId)],
          ),
        ),
        throwsA(isA<BusinessRuleException>()),
      );

      expect(await database.query('orders'), isEmpty);
    },
  );

  test('createOrder menolak kartu ucapan 160 karakter', () async {
    final service = OrderService(database: database, clock: () => fixedNow);

    expect(
      service.createOrder(
        CreateOrderRequest(
          customerName: 'Pelanggan Uji',
          customerPhone: '08123456789',
          deliveryAddress: 'Denpasar',
          deliveryDistanceKm: 5,
          deliveryAt: fixedNow.add(const Duration(hours: 4)),
          greetingCard: 'a' * 160,
          items: [
            OrderItemDraft.customBouquet(
              name: 'Buket Mawar',
              flowers: [
                CustomFlowerQuantity(flowerId: roseId, stemsPerBouquet: 12),
              ],
            ),
          ],
        ),
      ),
      throwsA(isA<BusinessRuleException>()),
    );

    expect(await database.query('orders'), isEmpty);
  });
}
