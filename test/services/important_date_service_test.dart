import 'dart:io';

import 'package:bloomify/models/business_rule_exception.dart';
import 'package:bloomify/models/important_date.dart';
import 'package:bloomify/providers/customer_providers.dart';
import 'package:bloomify/providers/database_provider.dart';
import 'package:bloomify/providers/important_date_providers.dart';
import 'package:bloomify/services/customer_service.dart';
import 'package:bloomify/services/database_service.dart';
import 'package:bloomify/services/important_date_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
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
      onUpgrade: DatabaseService.onUpgrade,
    );
  }

  late Database db;
  late CustomerService customerService;
  late ImportantDateService importantDateService;

  setUp(() async {
    db = await openInMemoryDb();
    customerService = CustomerService(database: db, clock: () => fixedNow);
    importantDateService = ImportantDateService(
      database: db,
      clock: () => fixedNow,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> addCustomer(String name, {String phone = '08123456789'}) {
    return customerService.createCustomer(
      name: name,
      phone: phone,
      email: '$name@example.com'.toLowerCase(),
      address: 'Denpasar',
    );
  }

  group('CustomerService & relasi pelanggan', () {
    test('membuat, membaca, mencari pelanggan, dan validasi input', () async {
      final sintaId = await addCustomer('Sinta', phone: '081111111111');
      final budiId = await addCustomer('Budi', phone: '082222222222');

      final all = await customerService.getAllCustomers();
      expect(all.map((customer) => customer.name), ['Budi', 'Sinta']);

      final searched = await customerService.getAllCustomers(search: 'sin');
      expect(searched.single.id, sintaId);
      expect(searched.single.phone, '081111111111');

      final byId = await customerService.getCustomerById(budiId);
      expect(byId?.name, 'Budi');
      expect(await customerService.getCustomerById(999), isNull);

      await expectLater(
        customerService.createCustomer(name: '  ', phone: '0812'),
        throwsA(
          isA<BusinessRuleException>().having(
            (e) => e.code,
            'code',
            'EMPTY_CUSTOMER_NAME',
          ),
        ),
      );
      await expectLater(
        customerService.createCustomer(name: 'Rina', phone: ' '),
        throwsA(
          isA<BusinessRuleException>().having(
            (e) => e.code,
            'code',
            'EMPTY_CUSTOMER_PHONE',
          ),
        ),
      );
    });

    test(
      'customer relation: nama pelanggan di-JOIN dan customer ID harus ada',
      () async {
        final sintaId = await addCustomer('Sinta');

        final dateId = await importantDateService.createImportantDate(
          customerId: sintaId,
          eventType: ImportantDateType.birthday,
          title: 'Ulang Tahun Sinta',
          date: DateTime(1990, 5, 1),
        );
        final saved = await importantDateService.getImportantDateById(dateId);
        expect(saved?.customerName, 'Sinta');

        await expectLater(
          importantDateService.createImportantDate(
            customerId: 999,
            eventType: ImportantDateType.birthday,
            title: 'Tidak Ada Pelanggan',
            date: DateTime(2027, 1, 1),
          ),
          throwsA(
            isA<BusinessRuleException>().having(
              (e) => e.code,
              'code',
              'CUSTOMER_NOT_FOUND',
            ),
          ),
        );

        // Menghapus pelanggan akan cascade ke important_dates.
        await db.delete('customers', where: 'id = ?', whereArgs: [sintaId]);
        expect(await importantDateService.getAllImportantDates(), isEmpty);
      },
    );
  });

  group('ImportantDateService CRUD & validasi', () {
    test(
      'create important date dengan default recurring per kategori',
      () async {
        final sintaId = await addCustomer('Sinta');

        final birthdayId = await importantDateService.createImportantDate(
          customerId: sintaId,
          eventType: ImportantDateType.birthday,
          title: '  Ulang Tahun Sinta  ',
          date: DateTime(1990, 5, 10, 14, 30),
          note: '  Suka bunga lily  ',
        );
        final anniversaryId = await importantDateService.createImportantDate(
          customerId: sintaId,
          eventType: ImportantDateType.anniversary,
          title: 'Anniversary Pernikahan',
          date: DateTime(2018, 8, 17),
          note: '   ',
        );
        final customId = await importantDateService.createImportantDate(
          customerId: sintaId,
          eventType: ImportantDateType.custom,
          title: 'Lamaran',
          date: DateTime(2027, 2, 14),
        );
        final recurringCustomId = await importantDateService
            .createImportantDate(
              customerId: sintaId,
              eventType: ImportantDateType.custom,
              title: 'Hari Ibu',
              date: DateTime(2026, 12, 22),
              isRecurringYearly: true,
            );

        final birthday = await importantDateService.getImportantDateById(
          birthdayId,
        );
        expect(birthday?.title, 'Ulang Tahun Sinta');
        expect(birthday?.eventType, ImportantDateType.birthday);
        expect(birthday?.isRecurringYearly, isTrue);
        expect(birthday?.isActive, isTrue);
        expect(birthday?.note, 'Suka bunga lily');
        expect(birthday?.customerName, 'Sinta');
        expect(birthday?.date, DateTime(1990, 5, 10));
        expect(birthday?.createdAt, fixedNow);

        final anniversary = await importantDateService.getImportantDateById(
          anniversaryId,
        );
        expect(anniversary?.eventType, ImportantDateType.anniversary);
        expect(anniversary?.isRecurringYearly, isTrue);
        expect(anniversary?.note, isNull);

        final custom = await importantDateService.getImportantDateById(
          customId,
        );
        expect(custom?.eventType, ImportantDateType.custom);
        expect(custom?.isRecurringYearly, isFalse);

        final recurringCustom = await importantDateService.getImportantDateById(
          recurringCustomId,
        );
        expect(recurringCustom?.isRecurringYearly, isTrue);
      },
    );

    test('validasi create: pelanggan, kategori, judul, dan tanggal', () async {
      final sintaId = await addCustomer('Sinta');

      await expectLater(
        importantDateService.createImportantDate(
          customerId: null,
          eventType: ImportantDateType.birthday,
          title: 'Ultah',
          date: DateTime(2027, 1, 1),
        ),
        throwsA(
          isA<BusinessRuleException>().having(
            (e) => e.code,
            'code',
            'CUSTOMER_REQUIRED',
          ),
        ),
      );
      await expectLater(
        importantDateService.createImportantDate(
          customerId: sintaId,
          eventType: null,
          title: 'Ultah',
          date: DateTime(2027, 1, 1),
        ),
        throwsA(
          isA<BusinessRuleException>().having(
            (e) => e.code,
            'code',
            'EVENT_TYPE_REQUIRED',
          ),
        ),
      );
      await expectLater(
        importantDateService.createImportantDate(
          customerId: sintaId,
          eventType: ImportantDateType.birthday,
          title: '   ',
          date: DateTime(2027, 1, 1),
        ),
        throwsA(
          isA<BusinessRuleException>().having(
            (e) => e.code,
            'code',
            'EMPTY_EVENT_TITLE',
          ),
        ),
      );
      await expectLater(
        importantDateService.createImportantDate(
          customerId: sintaId,
          eventType: ImportantDateType.birthday,
          title: 'Ultah',
          date: null,
        ),
        throwsA(
          isA<BusinessRuleException>().having(
            (e) => e.code,
            'code',
            'INVALID_EVENT_DATE',
          ),
        ),
      );
    });

    test(
      'read important dates mendukung filter kategori dan pencarian',
      () async {
        final sintaId = await addCustomer('Sinta');
        final budiId = await addCustomer('Budi', phone: '089999999999');

        await importantDateService.createImportantDate(
          customerId: sintaId,
          eventType: ImportantDateType.birthday,
          title: 'Ultah Sinta',
          date: DateTime(1990, 1, 1),
        );
        await importantDateService.createImportantDate(
          customerId: budiId,
          eventType: ImportantDateType.anniversary,
          title: 'Anniversary Budi',
          date: DateTime(2018, 2, 2),
        );
        await importantDateService.createImportantDate(
          customerId: sintaId,
          eventType: ImportantDateType.custom,
          title: 'Lamaran Sinta',
          date: DateTime(2027, 3, 3),
        );

        expect(await importantDateService.getAllImportantDates(), hasLength(3));
        expect(
          (await importantDateService.getAllImportantDates(
            eventType: ImportantDateType.birthday,
          )).map((date) => date.title),
          ['Ultah Sinta'],
        );
        expect(
          (await importantDateService.getAllImportantDates(
            customerSearch: 'budi',
          )).map((date) => date.title),
          ['Anniversary Budi'],
        );
        expect(
          (await importantDateService.getAllImportantDates(
            customerSearch: '089999',
          )).map((date) => date.title),
          ['Anniversary Budi'],
        );
        expect(await importantDateService.getImportantDateById(999), isNull);
      },
    );

    test('update important date mengubah seluruh data', () async {
      final sintaId = await addCustomer('Sinta');
      final budiId = await addCustomer('Budi');

      final dateId = await importantDateService.createImportantDate(
        customerId: sintaId,
        eventType: ImportantDateType.birthday,
        title: 'Ultah Sinta',
        date: DateTime(1990, 1, 1),
        note: 'Catatan lama',
      );

      await importantDateService.updateImportantDate(
        id: dateId,
        customerId: budiId,
        eventType: ImportantDateType.custom,
        title: '  Acara Keluarga  ',
        date: DateTime(2027, 4, 5, 9, 15),
        note: '  Catatan baru  ',
        isRecurringYearly: true,
      );

      final updated = await importantDateService.getImportantDateById(dateId);
      expect(updated?.customerId, budiId);
      expect(updated?.customerName, 'Budi');
      expect(updated?.eventType, ImportantDateType.custom);
      expect(updated?.title, 'Acara Keluarga');
      expect(updated?.date, DateTime(2027, 4, 5));
      expect(updated?.note, 'Catatan baru');
      expect(updated?.isRecurringYearly, isTrue);

      await expectLater(
        importantDateService.updateImportantDate(
          id: 999,
          customerId: budiId,
          eventType: ImportantDateType.birthday,
          title: 'Tidak Ada',
          date: DateTime(2027, 1, 1),
        ),
        throwsStateError,
      );
      await expectLater(
        importantDateService.updateImportantDate(
          id: dateId,
          customerId: 999,
          eventType: ImportantDateType.custom,
          title: 'Pelanggan Hilang',
          date: DateTime(2027, 1, 1),
        ),
        throwsA(
          isA<BusinessRuleException>().having(
            (e) => e.code,
            'code',
            'CUSTOMER_NOT_FOUND',
          ),
        ),
      );
    });

    test('archive important date menyembunyikan dari daftar aktif', () async {
      final sintaId = await addCustomer('Sinta');
      final dateId = await importantDateService.createImportantDate(
        customerId: sintaId,
        eventType: ImportantDateType.birthday,
        title: 'Ultah Sinta',
        date: DateTime(1990, 1, 1),
      );

      await importantDateService.archiveImportantDate(dateId);

      expect(await importantDateService.getAllImportantDates(), isEmpty);
      final archived = await importantDateService.getAllImportantDates(
        includeArchived: true,
      );
      expect(archived, hasLength(1));
      expect(archived.single.isActive, isFalse);
      expect(
        (await importantDateService.getImportantDateById(dateId))?.isActive,
        isFalse,
      );

      await expectLater(
        importantDateService.archiveImportantDate(999),
        throwsStateError,
      );
    });
  });

  group('Persistence & Riverpod providers', () {
    test(
      'data pelanggan dan important date bertahan setelah close & reopen',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'bloomify_important_dates_test_',
        );
        final dbPath = p.join(tempDir.path, 'bloomify_dates_persist.db');

        try {
          final db1 = await openDatabase(
            dbPath,
            version: DatabaseService.databaseVersion,
            onConfigure: (db) async {
              await db.execute('PRAGMA foreign_keys = ON');
            },
            onCreate: DatabaseService.onCreate,
            onUpgrade: DatabaseService.onUpgrade,
          );

          final customer1 = CustomerService(
            database: db1,
            clock: () => fixedNow,
          );
          final important1 = ImportantDateService(
            database: db1,
            clock: () => fixedNow,
          );
          final customerId = await customer1.createCustomer(
            name: 'Sinta',
            phone: '08123456789',
            address: 'Denpasar',
          );
          await important1.createImportantDate(
            customerId: customerId,
            eventType: ImportantDateType.birthday,
            title: 'Ulang Tahun Sinta',
            date: DateTime(1990, 5, 10),
            note: 'Kirim buket lily',
          );
          await db1.close();

          final db2 = await openDatabase(
            dbPath,
            version: DatabaseService.databaseVersion,
            onConfigure: (db) async {
              await db.execute('PRAGMA foreign_keys = ON');
            },
            onCreate: DatabaseService.onCreate,
            onUpgrade: DatabaseService.onUpgrade,
          );

          final important2 = ImportantDateService(
            database: db2,
            clock: () => fixedNow,
          );
          final saved = await important2.getAllImportantDates();
          expect(saved, hasLength(1));
          expect(saved.single.customerName, 'Sinta');
          expect(saved.single.title, 'Ulang Tahun Sinta');
          expect(saved.single.eventType, ImportantDateType.birthday);
          expect(saved.single.isRecurringYearly, isTrue);
          expect(saved.single.note, 'Kirim buket lily');
          expect(saved.single.date, DateTime(1990, 5, 10));
          expect(saved.single.createdAt, fixedNow);

          final customers = await CustomerService(
            database: db2,
          ).getAllCustomers();
          expect(customers.single.phone, '08123456789');

          await db2.close();
        } finally {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        }
      },
    );

    test(
      'customerListProvider dan importantDateListProvider membaca SQLite',
      () async {
        final sintaId = await addCustomer('Sinta');
        await importantDateService.createImportantDate(
          customerId: sintaId,
          eventType: ImportantDateType.birthday,
          title: 'Ultah Sinta',
          date: DateTime(1990, 5, 10),
        );

        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWith((ref) async => db),
            customerServiceProvider.overrideWith(
              (ref) async =>
                  CustomerService(database: db, clock: () => fixedNow),
            ),
            importantDateServiceProvider.overrideWith(
              (ref) async =>
                  ImportantDateService(database: db, clock: () => fixedNow),
            ),
          ],
        );
        addTearDown(container.dispose);

        final customers = await container.read(customerListProvider.future);
        expect(customers.single.name, 'Sinta');

        final dates = await container.read(importantDateListProvider.future);
        expect(dates.single.title, 'Ultah Sinta');
        expect(dates.single.customerName, 'Sinta');
      },
    );
  });
}
