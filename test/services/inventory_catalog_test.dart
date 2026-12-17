import 'package:bloomify/models/arrangement_composition.dart';
import 'package:bloomify/models/arrangement_type.dart';
import 'package:bloomify/models/business_rule_exception.dart';
import 'package:bloomify/models/order_draft.dart';
import 'package:bloomify/providers/catalog_providers.dart';
import 'package:bloomify/providers/database_provider.dart';
import 'package:bloomify/providers/flower_providers.dart';
import 'package:bloomify/services/catalog_service.dart';
import 'package:bloomify/services/database_service.dart';
import 'package:bloomify/services/flower_service.dart';
import 'package:bloomify/services/order_service.dart';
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
      onUpgrade: DatabaseService.onUpgrade,
    );
  }

  group('FlowerService Inventory CRUD & Stock Integration', () {
    late Database db;
    late FlowerService flowerService;

    setUp(() async {
      db = await openInMemoryDb();
      flowerService = FlowerService(database: db, clock: () => fixedNow);
    });

    tearDown(() async {
      await db.close();
    });

    test('create, read, update, dan archive flower', () async {
      final roseId = await flowerService.createFlower(
        name: 'Mawar',
        pricePerStem: 10000,
        stockStems: 50,
        unit: 'tangkai',
        lowStockThreshold: 10,
      );

      final loaded = await flowerService.getFlowerById(roseId);
      expect(loaded, isNotNull);
      expect(loaded!.name, 'Mawar');
      expect(loaded.pricePerStem, 10000);
      expect(loaded.stockStems, 50);
      expect(loaded.unit, 'tangkai');
      expect(loaded.isActive, isTrue);

      final allActive = await flowerService.getAllFlowers();
      expect(allActive.length, 1);

      await flowerService.updateFlower(
        id: roseId,
        name: 'Mawar Merah',
        pricePerStem: 12000,
        unit: 'tangkai',
        lowStockThreshold: 8,
      );
      final updated = await flowerService.getFlowerById(roseId);
      expect(updated!.name, 'Mawar Merah');
      expect(updated.pricePerStem, 12000);
      expect(updated.lowStockThreshold, 8);

      await flowerService.archiveFlower(roseId);
      final archived = await flowerService.getFlowerById(roseId);
      expect(archived!.isActive, isFalse);
      expect(await flowerService.getAllFlowers(), isEmpty);
      expect(
        (await flowerService.getAllFlowers(includeArchived: true)).length,
        1,
      );
    });

    test(
      'validasi createFlower menolak nama kosong, harga/stok negatif',
      () async {
        await expectLater(
          flowerService.createFlower(
            name: '   ',
            pricePerStem: 10000,
            stockStems: 10,
          ),
          throwsA(isA<BusinessRuleException>()),
        );
        await expectLater(
          flowerService.createFlower(
            name: 'Lily',
            pricePerStem: -100,
            stockStems: 10,
          ),
          throwsA(isA<BusinessRuleException>()),
        );
        await expectLater(
          flowerService.createFlower(
            name: 'Lily',
            pricePerStem: 10000,
            stockStems: -5,
          ),
          throwsA(isA<BusinessRuleException>()),
        );
      },
    );

    test(
      'adjustStock mencatat stock_movements dan menolak stok negatif',
      () async {
        final lilyId = await flowerService.createFlower(
          name: 'Lily',
          pricePerStem: 15000,
          stockStems: 20,
        );

        final afterRestock = await flowerService.adjustStock(
          flowerId: lilyId,
          quantityChange: 10,
          reason: 'restock_supplier',
        );
        expect(afterRestock, 30);

        final afterDamage = await flowerService.adjustStock(
          flowerId: lilyId,
          quantityChange: -5,
          reason: 'bunga_layu',
        );
        expect(afterDamage, 25);

        // Penyesuaian yang menyebabkan stok negatif harus ditolak
        await expectLater(
          flowerService.adjustStock(
            flowerId: lilyId,
            quantityChange: -30,
            reason: 'koreksi_berlebih',
          ),
          throwsA(
            isA<BusinessRuleException>().having(
              (e) => e.code,
              'code',
              'NEGATIVE_STOCK_NOT_ALLOWED',
            ),
          ),
        );

        // Stok tetap 25 setelah penolakan
        final lily = await flowerService.getFlowerById(lilyId);
        expect(lily!.stockStems, 25);

        // Stock movements tercatat lengkap (initial + restock + layu)
        final movements = await db.query(
          'stock_movements',
          where: 'flower_id = ?',
          whereArgs: [lilyId],
          orderBy: 'id ASC',
        );
        expect(movements.length, 3);
        expect(movements[0]['quantity_change'], 20);
        expect(movements[0]['reason'], 'initial_stock');
        expect(movements[1]['quantity_change'], 10);
        expect(movements[1]['reason'], 'restock_supplier');
        expect(movements[2]['quantity_change'], -5);
        expect(movements[2]['reason'], 'bunga_layu');
      },
    );
  });

  group('CatalogService Arrangement & Composition Integration', () {
    late Database db;
    late FlowerService flowerService;
    late CatalogService catalogService;
    late int roseId;
    late int lilyId;
    late int babysBreathId;

    setUp(() async {
      db = await openInMemoryDb();
      flowerService = FlowerService(database: db, clock: () => fixedNow);
      catalogService = CatalogService(database: db, clock: () => fixedNow);

      roseId = await flowerService.createFlower(
        name: 'Mawar',
        pricePerStem: 10000,
        stockStems: 100,
      );
      lilyId = await flowerService.createFlower(
        name: 'Lily',
        pricePerStem: 15000,
        stockStems: 50,
      );
      babysBreathId = await flowerService.createFlower(
        name: "Baby's Breath",
        pricePerStem: 8000,
        stockStems: 60,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'create, read, update, updateComposition, dan archive arrangement',
      () async {
        final bouquetId = await catalogService.createArrangement(
          name: 'Buket Romantic',
          type: ArrangementType.bouquet,
          price: 225000,
          description: 'Buket romantis isi mawar, lily, dan babys breath',
          composition: [
            ArrangementFlowerInput(flowerId: roseId, stemsPerUnit: 12),
            ArrangementFlowerInput(flowerId: lilyId, stemsPerUnit: 3),
            ArrangementFlowerInput(flowerId: babysBreathId, stemsPerUnit: 2),
          ],
        );

        final detail = await catalogService.getArrangementById(bouquetId);
        expect(detail, isNotNull);
        expect(detail!.arrangement.name, 'Buket Romantic');
        expect(detail.arrangement.type, ArrangementType.bouquet);
        expect(detail.arrangement.price, 225000);
        expect(detail.composition.length, 3);

        await catalogService.updateArrangement(
          id: bouquetId,
          name: 'Buket Romantic Deluxe',
          type: ArrangementType.bouquet,
          price: 260000,
          description: 'Versi deluxe',
        );
        await catalogService.updateArrangementComposition(
          arrangementId: bouquetId,
          composition: [
            ArrangementFlowerInput(flowerId: roseId, stemsPerUnit: 15),
            ArrangementFlowerInput(flowerId: lilyId, stemsPerUnit: 4),
          ],
        );

        final updated = await catalogService.getArrangementById(bouquetId);
        expect(updated!.arrangement.name, 'Buket Romantic Deluxe');
        expect(updated.arrangement.price, 260000);
        expect(updated.composition.length, 2);
        expect(
          updated.composition
              .firstWhere((item) => item.flowerId == roseId)
              .stemsPerUnit,
          15,
        );

        await catalogService.archiveArrangement(bouquetId);
        expect(await catalogService.getAllArrangements(), isEmpty);
        expect(
          (await catalogService.getAllArrangements(
            includeArchived: true,
          )).length,
          1,
        );
      },
    );

    test(
      'komposisi tidak valid atau bunga diarsipkan ditolak & DB tetap konsisten',
      () async {
        await flowerService.archiveFlower(babysBreathId);

        // Bunga yang sudah diarsipkan tidak boleh dipilih untuk produk baru
        await expectLater(
          catalogService.createArrangement(
            name: 'Buket Gagal',
            type: ArrangementType.bouquet,
            price: 150000,
            composition: [
              ArrangementFlowerInput(flowerId: roseId, stemsPerUnit: 5),
              ArrangementFlowerInput(flowerId: babysBreathId, stemsPerUnit: 2),
            ],
          ),
          throwsA(
            isA<BusinessRuleException>().having(
              (e) => e.code,
              'code',
              'ARCHIVED_FLOWER_NOT_ALLOWED',
            ),
          ),
        );

        // Pastikan tidak ada arrangement setengah jadi tersimpan
        expect(
          await catalogService.getAllArrangements(includeArchived: true),
          isEmpty,
        );
        expect(await db.query('arrangement_flowers'), isEmpty);

        // Bunga ID tidak valid ditolak
        await expectLater(
          catalogService.createArrangement(
            name: 'Buket Invalid ID',
            type: ArrangementType.bouquet,
            price: 150000,
            composition: const [
              ArrangementFlowerInput(flowerId: 9999, stemsPerUnit: 5),
            ],
          ),
          throwsA(isA<BusinessRuleException>()),
        );

        // Jumlah tangkai <= 0 ditolak
        await expectLater(
          catalogService.createArrangement(
            name: 'Buket Nol Tangkai',
            type: ArrangementType.bouquet,
            price: 150000,
            composition: [
              ArrangementFlowerInput(flowerId: roseId, stemsPerUnit: 0),
            ],
          ),
          throwsA(isA<BusinessRuleException>()),
        );

        // Buat arrangement valid lalu gagal saat updateArrangementComposition
        final validId = await catalogService.createArrangement(
          name: 'Bunga Meja Segar',
          type: ArrangementType.tableFlower,
          price: 180000,
          composition: [
            ArrangementFlowerInput(flowerId: roseId, stemsPerUnit: 6),
          ],
        );

        await expectLater(
          catalogService.updateArrangementComposition(
            arrangementId: validId,
            composition: [
              ArrangementFlowerInput(flowerId: lilyId, stemsPerUnit: 3),
              ArrangementFlowerInput(flowerId: babysBreathId, stemsPerUnit: 2),
            ],
          ),
          throwsA(isA<BusinessRuleException>()),
        );

        // Komposisi lama (6 mawar) tetap utuh karena transaksi rollback
        final afterFailedUpdate = await catalogService.getArrangementById(
          validId,
        );
        expect(afterFailedUpdate!.composition.length, 1);
        expect(afterFailedUpdate.composition.single.flowerId, roseId);
        expect(afterFailedUpdate.composition.single.stemsPerUnit, 6);
      },
    );

    test(
      'perubahan katalog tidak mengubah snapshot pesanan yang sudah dibuat',
      () async {
        final bouquetId = await catalogService.createArrangement(
          name: 'Buket Romantic',
          type: ArrangementType.bouquet,
          price: 200000,
          composition: [
            ArrangementFlowerInput(flowerId: roseId, stemsPerUnit: 12),
            ArrangementFlowerInput(flowerId: lilyId, stemsPerUnit: 3),
          ],
        );

        final orderService = OrderService(database: db, clock: () => fixedNow);
        final orderId = await orderService.createOrder(
          CreateOrderRequest(
            customerName: 'Ayu',
            customerPhone: '08123456789',
            deliveryAddress: 'Denpasar',
            deliveryDistanceKm: 5,
            deliveryAt: fixedNow.add(const Duration(hours: 4)),
            items: [OrderItemDraft.catalog(arrangementId: bouquetId)],
          ),
        );

        // Ubah harga, nama, dan komposisi katalog setelah pesanan dibuat
        await catalogService.updateArrangement(
          id: bouquetId,
          name: 'Buket Romantic Edisi Baru',
          type: ArrangementType.bouquet,
          price: 350000,
        );
        await catalogService.updateArrangementComposition(
          arrangementId: bouquetId,
          composition: [
            ArrangementFlowerInput(flowerId: babysBreathId, stemsPerUnit: 10),
          ],
        );

        // Snapshot pesanan tetap menggunakan harga, nama, dan komposisi lama
        final orderRow = (await db.query(
          'orders',
          where: 'id = ?',
          whereArgs: [orderId],
        )).single;
        expect(orderRow['subtotal'], 200000);

        final itemRow = (await db.query(
          'order_items',
          where: 'order_id = ?',
          whereArgs: [orderId],
        )).single;
        expect(itemRow['name_snapshot'], 'Buket Romantic');
        expect(itemRow['unit_price'], 200000);

        final itemFlowers = await db.query(
          'order_item_flowers',
          where: 'order_item_id = ?',
          whereArgs: [itemRow['id']],
          orderBy: 'flower_id ASC',
        );
        expect(itemFlowers.length, 2);
        expect(itemFlowers[0]['flower_id'], roseId);
        expect(itemFlowers[0]['stems_required'], 12);
        expect(itemFlowers[1]['flower_id'], lilyId);
        expect(itemFlowers[1]['stems_required'], 3);
      },
    );
  });

  group('Riverpod Inventory & Catalog Providers', () {
    late Database db;
    late FlowerService flowerService;
    late CatalogService catalogService;

    setUp(() async {
      db = await openInMemoryDb();
      flowerService = FlowerService(database: db, clock: () => fixedNow);
      catalogService = CatalogService(database: db, clock: () => fixedNow);
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'provider mengembalikan AsyncValue data untuk bunga, stok, dan katalog',
      () async {
        final roseId = await flowerService.createFlower(
          name: 'Mawar',
          pricePerStem: 10000,
          stockStems: 40,
        );
        final lilyId = await flowerService.createFlower(
          name: 'Lily',
          pricePerStem: 15000,
          stockStems: 5,
        );
        final arrangementId = await catalogService.createArrangement(
          name: 'Buket Mawar Lily',
          type: ArrangementType.bouquet,
          price: 195000,
          composition: [
            ArrangementFlowerInput(flowerId: roseId, stemsPerUnit: 12),
            ArrangementFlowerInput(flowerId: lilyId, stemsPerUnit: 3),
          ],
        );

        final container = ProviderContainer(
          overrides: [databaseProvider.overrideWith((ref) async => db)],
        );
        addTearDown(container.dispose);

        final flowers = await container.read(flowerListProvider.future);
        expect(flowers.length, 2);

        final roseDetail = await container.read(
          flowerDetailProvider(roseId).future,
        );
        expect(roseDetail?.name, 'Mawar');

        final stockList = await container.read(flowerStockProvider.future);
        expect(stockList.first.name, 'Lily');
        expect(stockList.first.stockStems, 5);

        final arrangements = await container.read(
          arrangementListProvider.future,
        );
        expect(arrangements.length, 1);

        final arrangementDetail = await container.read(
          arrangementDetailProvider(arrangementId).future,
        );
        expect(arrangementDetail?.composition.length, 2);
      },
    );
  });

  group('Database Migration v1 -> v2', () {
    test(
      'onUpgrade v1 ke v2 menambahkan kolom unit dan is_active pada flowers',
      () async {
        final db = await openDatabase(
          inMemoryDatabasePath,
          singleInstance: false,
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
            CREATE TABLE flowers (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL COLLATE NOCASE UNIQUE,
              price_per_stem INTEGER NOT NULL CHECK(price_per_stem >= 0),
              stock_stems INTEGER NOT NULL DEFAULT 0 CHECK(stock_stems >= 0),
              low_stock_threshold INTEGER NOT NULL DEFAULT 5 CHECK(low_stock_threshold >= 0),
              created_at INTEGER NOT NULL
            )
          ''');
            await db.insert('flowers', {
              'name': 'Mawar Lama',
              'price_per_stem': 9000,
              'stock_stems': 15,
              'low_stock_threshold': 5,
              'created_at': fixedNow.millisecondsSinceEpoch,
            });
          },
        );

        await DatabaseService.onUpgrade(db, 1, 2);
        final flowerService = FlowerService(database: db);
        final flowers = await flowerService.getAllFlowers();
        expect(flowers.single.name, 'Mawar Lama');
        expect(flowers.single.unit, 'tangkai');
        expect(flowers.single.isActive, isTrue);

        await db.close();
      },
    );
  });
}
