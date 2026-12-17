import 'package:bloomify/main.dart';
import 'package:bloomify/providers/database_provider.dart';
import 'package:bloomify/services/database_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('BloomifyApp menampilkan dashboard dan navigasi utama', (
    WidgetTester tester,
  ) async {
    late Database db;
    await tester.runAsync(() async {
      db = await openDatabase(
        inMemoryDatabasePath,
        singleInstance: false,
        version: DatabaseService.databaseVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: DatabaseService.onCreate,
      );
    });

    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWith((ref) async => db)],
          child: const BloomifyApp(),
        ),
      );

      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bloomify'), findsOneWidget);
      expect(find.text('Inventori Bunga'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Katalog Rangkaian'), 200);
      expect(find.text('Katalog Rangkaian'), findsOneWidget);
    } finally {
      await tester.runAsync(() => db.close());
    }
  });
}
