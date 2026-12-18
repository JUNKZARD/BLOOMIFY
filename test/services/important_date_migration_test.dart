import 'dart:io';

import 'package:bloomify/models/important_date.dart';
import 'package:bloomify/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  final fixedNow = DateTime(2026, 12, 18, 10);

  test(
    'migrasi database v2 -> v3 menambah kolom important_dates dan mempertahankan data lama',
    () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'bloomify_migration_v3_test_',
      );
      final dbPath = p.join(tempDir.path, 'bloomify_v2.db');

      try {
        final dbV2 = await openDatabase(
          dbPath,
          version: 2,
          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
          },
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE customers (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                phone TEXT NOT NULL,
                email TEXT,
                address TEXT,
                created_at INTEGER NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE important_dates (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                customer_id INTEGER NOT NULL,
                title TEXT NOT NULL,
                date_at INTEGER NOT NULL,
                note TEXT,
                FOREIGN KEY (customer_id) REFERENCES customers(id) ON DELETE CASCADE
              )
            ''');
          },
        );

        final customerId = await dbV2.insert('customers', {
          'name': 'Sinta',
          'phone': '08123456789',
          'created_at': fixedNow.millisecondsSinceEpoch,
        });
        final oldDateId = await dbV2.insert('important_dates', {
          'customer_id': customerId,
          'title': 'Anniversary Lama',
          'date_at': DateTime(2020, 2, 14).millisecondsSinceEpoch,
          'note': 'Data sebelum migrasi',
        });
        await dbV2.close();

        final dbV3 = await openDatabase(
          dbPath,
          version: DatabaseService.databaseVersion,
          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
          },
          onCreate: DatabaseService.onCreate,
          onUpgrade: DatabaseService.onUpgrade,
        );

        final columns = await dbV3.rawQuery(
          'PRAGMA table_info(important_dates)',
        );
        final columnNames = columns
            .map((column) => column['name'] as String)
            .toSet();
        expect(
          columnNames,
          containsAll([
            'event_type',
            'is_recurring',
            'is_active',
            'created_at',
          ]),
        );

        final rows = await dbV3.query(
          'important_dates',
          where: 'id = ?',
          whereArgs: [oldDateId],
        );
        final oldDate = ImportantDate.fromMap(rows.single);
        expect(oldDate.title, 'Anniversary Lama');
        expect(oldDate.note, 'Data sebelum migrasi');
        expect(oldDate.eventType, ImportantDateType.custom);
        expect(oldDate.isRecurringYearly, isFalse);
        expect(oldDate.isActive, isTrue);
        expect(oldDate.date, DateTime(2020, 2, 14));

        final newDateId = await dbV3.insert(
          'important_dates',
          ImportantDate(
            customerId: customerId,
            eventType: ImportantDateType.birthday,
            title: 'Ulang Tahun Baru',
            date: DateTime(1990, 5, 10),
            isRecurringYearly: true,
            createdAt: fixedNow,
          ).toMap(includeId: false),
        );
        final newRow = (await dbV3.query(
          'important_dates',
          where: 'id = ?',
          whereArgs: [newDateId],
        )).single;
        final newDate = ImportantDate.fromMap(newRow);
        expect(newDate.eventType, ImportantDateType.birthday);
        expect(newDate.isRecurringYearly, isTrue);
        expect(newDate.isActive, isTrue);
        expect(newDate.createdAt, fixedNow);

        // onUpgrade aman dipanggil ulang untuk versi yang sama.
        await DatabaseService.onUpgrade(dbV3, 2, 3);
        final columnsAfterSecondUpgrade = await dbV3.rawQuery(
          'PRAGMA table_info(important_dates)',
        );
        expect(columnsAfterSecondUpgrade.length, columns.length);

        await dbV3.close();
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    },
  );

  test(
    'database baru v3 langsung memiliki kolom important_dates lengkap',
    () async {
      final db = await openDatabase(
        inMemoryDatabasePath,
        singleInstance: false,
        version: DatabaseService.databaseVersion,
        onCreate: DatabaseService.onCreate,
      );

      try {
        final columns = await db.rawQuery('PRAGMA table_info(important_dates)');
        final names = columns.map((column) => column['name'] as String).toSet();
        expect(
          names,
          containsAll([
            'customer_id',
            'event_type',
            'title',
            'date_at',
            'note',
            'is_recurring',
            'is_active',
            'created_at',
          ]),
        );
      } finally {
        await db.close();
      }
    },
  );
}
