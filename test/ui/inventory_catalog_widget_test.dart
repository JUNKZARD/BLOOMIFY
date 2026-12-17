import 'package:bloomify/models/arrangement_composition.dart';
import 'package:bloomify/models/arrangement_type.dart';
import 'package:bloomify/providers/database_provider.dart';
import 'package:bloomify/services/catalog_service.dart';
import 'package:bloomify/services/database_service.dart';
import 'package:bloomify/services/flower_service.dart';
import 'package:bloomify/ui/screens/catalog_screen.dart';
import 'package:bloomify/ui/screens/inventory_screen.dart';
import 'package:bloomify/ui/theme/bloomify_theme.dart';
import 'package:bloomify/ui/widgets/arrangement_form_dialog.dart';
import 'package:bloomify/ui/widgets/flower_form_dialog.dart';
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
      overrides: [databaseProvider.overrideWith((ref) async => db)],
      child: MaterialApp(theme: BloomifyTheme.light, home: child),
    );
  }

  Future<void> pumpUntilSettledWithRealAsync(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await tester.pumpAndSettle();
  }

  group('InventoryScreen Widget Tests', () {
    testWidgets(
      'menampilkan data bunga dari SQLite dan indikator stok rendah',
      (tester) async {
        late Database db;
        await tester.runAsync(() async {
          db = await openInMemoryDb();
          final flowerService = FlowerService(
            database: db,
            clock: () => fixedNow,
          );
          await flowerService.createFlower(
            name: 'Mawar Merah',
            pricePerStem: 10000,
            stockStems: 25,
            lowStockThreshold: 5,
          );
          await flowerService.createFlower(
            name: 'Lily Putih',
            pricePerStem: 15000,
            stockStems: 3,
            lowStockThreshold: 5,
          );
        });

        try {
          await tester.pumpWidget(wrapWithApp(db, const InventoryScreen()));
          await pumpUntilSettledWithRealAsync(tester);

          expect(find.text('Inventori Bunga'), findsOneWidget);
          expect(find.text('Mawar Merah'), findsOneWidget);
          expect(find.text('Lily Putih'), findsOneWidget);
          expect(find.text('Stok: 25 tangkai'), findsOneWidget);
          expect(find.text('Stok Menipis'), findsNWidgets(2));
        } finally {
          await tester.runAsync(() => db.close());
        }
      },
    );

    testWidgets('menampilkan empty state saat belum ada bunga', (tester) async {
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
      });

      try {
        await tester.pumpWidget(wrapWithApp(db, const InventoryScreen()));
        await pumpUntilSettledWithRealAsync(tester);

        expect(find.text('Belum Ada Data Bunga'), findsOneWidget);
        expect(find.text('Tambah Bunga'), findsAtLeastNWidgets(1));
      } finally {
        await tester.runAsync(() => db.close());
      }
    });

    testWidgets('form bunga melakukan validasi input kosong dan negatif', (
      tester,
    ) async {
      var submitted = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: BloomifyTheme.light,
          home: Scaffold(
            body: FlowerFormDialog(
              onSubmit: (_) async {
                submitted = true;
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('flower_submit_button')));
      await tester.pump();
      expect(find.text('Nama bunga wajib diisi.'), findsOneWidget);
      expect(submitted, isFalse);

      await tester.enterText(
        find.byKey(const Key('flower_name_field')),
        'Tulip',
      );
      await tester.enterText(
        find.byKey(const Key('flower_price_field')),
        '-5000',
      );
      await tester.tap(find.byKey(const Key('flower_submit_button')));
      await tester.pump();
      expect(
        find.text('Harga per tangkai tidak boleh negatif.'),
        findsOneWidget,
      );
      expect(submitted, isFalse);
    });
  });

  group('CatalogScreen & Composition Widget Tests', () {
    testWidgets('menampilkan data produk katalog dan filter kategori bekerja', (
      tester,
    ) async {
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
        final flowerService = FlowerService(
          database: db,
          clock: () => fixedNow,
        );
        final catalogService = CatalogService(
          database: db,
          clock: () => fixedNow,
        );

        final roseId = await flowerService.createFlower(
          name: 'Mawar',
          pricePerStem: 10000,
          stockStems: 50,
        );
        await catalogService.createArrangement(
          name: 'Buket Romantic',
          type: ArrangementType.bouquet,
          price: 225000,
          composition: [
            ArrangementFlowerInput(flowerId: roseId, stemsPerUnit: 12),
          ],
        );
        await catalogService.createArrangement(
          name: 'Bunga Meja Elegan',
          type: ArrangementType.tableFlower,
          price: 180000,
          composition: [
            ArrangementFlowerInput(flowerId: roseId, stemsPerUnit: 6),
          ],
        );
      });

      try {
        await tester.pumpWidget(wrapWithApp(db, const CatalogScreen()));
        await pumpUntilSettledWithRealAsync(tester);

        expect(find.text('Katalog Rangkaian'), findsOneWidget);
        expect(find.text('Buket Romantic'), findsOneWidget);
        expect(find.text('Bunga Meja Elegan'), findsOneWidget);

        await tester.tap(find.widgetWithText(FilterChip, 'Bunga meja'));
        await tester.pumpAndSettle();

        expect(find.text('Bunga Meja Elegan'), findsOneWidget);
        expect(find.text('Buket Romantic'), findsNothing);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });

    testWidgets('form komposisi memvalidasi jumlah tangkai minimal 1', (
      tester,
    ) async {
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
        final flowerService = FlowerService(
          database: db,
          clock: () => fixedNow,
        );
        await flowerService.createFlower(
          name: 'Mawar',
          pricePerStem: 10000,
          stockStems: 50,
        );
      });

      try {
        var submitted = false;
        await tester.pumpWidget(
          wrapWithApp(
            db,
            Scaffold(
              body: ArrangementFormDialog(
                onSubmit: (_) async {
                  submitted = true;
                },
              ),
            ),
          ),
        );
        await pumpUntilSettledWithRealAsync(tester);

        await tester.enterText(
          find.byKey(const Key('arrangement_name_field')),
          'Buket Test',
        );
        await tester.enterText(
          find.byKey(const Key('arrangement_price_field')),
          '150000',
        );

        await tester.tap(
          find.byKey(const Key('add_composition_flower_button')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('composition_stems_field_0')),
          '0',
        );
        await tester.tap(find.byKey(const Key('arrangement_submit_button')));
        await tester.pump();

        expect(find.text('Min 1'), findsOneWidget);
        expect(submitted, isFalse);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });
  });
}
