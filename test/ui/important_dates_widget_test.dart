import 'package:bloomify/main.dart';
import 'package:bloomify/models/important_date.dart';
import 'package:bloomify/providers/database_provider.dart';
import 'package:bloomify/router/app_router.dart';
import 'package:bloomify/services/customer_service.dart';
import 'package:bloomify/services/database_service.dart';
import 'package:bloomify/services/important_date_service.dart';
import 'package:bloomify/ui/screens/important_dates_screen.dart';
import 'package:bloomify/ui/theme/bloomify_theme.dart';
import 'package:bloomify/ui/widgets/summary_stat_card.dart';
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
      onUpgrade: DatabaseService.onUpgrade,
    );
  }

  Widget wrapWithApp(Database db, Widget child) {
    return ProviderScope(
      overrides: [databaseProvider.overrideWith((ref) async => db)],
      child: MaterialApp(theme: BloomifyTheme.light, home: child),
    );
  }

  Future<void> pumpUntilSettledWithRealAsync(WidgetTester tester) async {
    for (var i = 0; i < 2; i++) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump();
      await tester.pumpAndSettle();
    }
  }

  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> seedBaseData(Database db) async {
    final customerService = CustomerService(
      database: db,
      clock: () => fixedNow,
    );
    final importantDateService = ImportantDateService(
      database: db,
      clock: () => fixedNow,
    );

    final sintaId = await customerService.createCustomer(
      name: 'Sinta',
      phone: '08123456789',
    );
    final budiId = await customerService.createCustomer(
      name: 'Budi',
      phone: '08987654321',
    );

    await importantDateService.createImportantDate(
      customerId: sintaId,
      eventType: ImportantDateType.birthday,
      title: 'Ulang Tahun Sinta',
      date: DateTime(1990, 12, 18),
      note: 'Kirim buket mawar',
    );
    await importantDateService.createImportantDate(
      customerId: budiId,
      eventType: ImportantDateType.anniversary,
      title: 'Anniversary Budi',
      date: DateTime(2018, 12, 19),
    );
    await importantDateService.createImportantDate(
      customerId: sintaId,
      eventType: ImportantDateType.custom,
      title: 'Lamaran Sinta',
      date: DateTime(2026, 12, 25),
      note: 'Siapkan dekorasi',
    );
    await importantDateService.createImportantDate(
      customerId: budiId,
      eventType: ImportantDateType.custom,
      title: 'Acara Keluarga Budi',
      date: DateTime(2026, 12, 26),
    );
    // Event non-recurring yang sudah lewat harus disaring dari reminder.
    await importantDateService.createImportantDate(
      customerId: sintaId,
      eventType: ImportantDateType.custom,
      title: 'Event Sudah Lewat',
      date: DateTime(2026, 12, 10),
      isRecurringYearly: false,
    );
  }

  group('ImportantDatesScreen Widget Tests', () {
    testWidgets(
      'menampilkan ringkasan dan daftar reminder terdekat lengkap dengan detail card',
      (tester) async {
        useTallSurface(tester);
        late Database db;
        await tester.runAsync(() async {
          db = await openInMemoryDb();
          await seedBaseData(db);
        });

        try {
          await tester.pumpWidget(
            wrapWithApp(db, ImportantDatesScreen(initialNow: fixedNow)),
          );
          await pumpUntilSettledWithRealAsync(tester);

          expect(find.text('Important Dates'), findsOneWidget);

          final todayCard = find.ancestor(
            of: find.text('Event Hari Ini'),
            matching: find.byType(SummaryStatCard),
          );
          expect(
            find.descendant(of: todayCard, matching: find.text('1')),
            findsOneWidget,
          );

          final sevenDayCard = find.ancestor(
            of: find.text('Event 7 Hari Mendatang'),
            matching: find.byType(SummaryStatCard),
          );
          expect(
            find.descendant(of: sevenDayCard, matching: find.text('3')),
            findsOneWidget,
          );

          expect(find.text('Ulang Tahun Sinta'), findsOneWidget);
          expect(find.text('Anniversary Budi'), findsOneWidget);
          expect(find.text('Lamaran Sinta'), findsOneWidget);
          expect(find.text('Acara Keluarga Budi'), findsOneWidget);
          expect(find.text('Event Sudah Lewat'), findsNothing);

          // Card detail: nama pelanggan, jenis, tanggal, sisa hari, catatan.
          expect(find.text('Sinta'), findsWidgets);
          expect(find.text('Budi'), findsWidgets);
          expect(find.text('Birthday'), findsWidgets);
          expect(find.text('Anniversary'), findsWidgets);
          expect(find.text('Custom'), findsWidgets);
          expect(find.text('18 Des 2026'), findsOneWidget);
          expect(find.text('19 Des 2026'), findsOneWidget);
          expect(find.text('25 Des 2026'), findsOneWidget);
          expect(find.text('Hari ini'), findsOneWidget);
          expect(find.text('Besok'), findsOneWidget);
          expect(find.text('7 hari lagi'), findsOneWidget);
          expect(find.text('8 hari lagi'), findsOneWidget);
          expect(find.text('Kirim buket mawar'), findsOneWidget);
          expect(find.text('Siapkan dekorasi'), findsOneWidget);

          // Urutan card: hari ini -> besok -> 7 hari lagi -> 8 hari lagi.
          final todayTop = tester.getTopLeft(find.text('Ulang Tahun Sinta')).dy;
          final tomorrowTop = tester
              .getTopLeft(find.text('Anniversary Budi'))
              .dy;
          final weekTop = tester.getTopLeft(find.text('Lamaran Sinta')).dy;
          final nextWeekTop = tester
              .getTopLeft(find.text('Acara Keluarga Budi'))
              .dy;
          expect(todayTop, lessThan(tomorrowTop));
          expect(tomorrowTop, lessThan(weekTop));
          expect(weekTop, lessThan(nextWeekTop));
        } finally {
          await tester.runAsync(() => db.close());
        }
      },
    );

    testWidgets('menampilkan empty state saat belum ada pengingat', (
      tester,
    ) async {
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
      });

      try {
        await tester.pumpWidget(
          wrapWithApp(db, ImportantDatesScreen(initialNow: fixedNow)),
        );
        await pumpUntilSettledWithRealAsync(tester);

        expect(find.text('Important Dates'), findsOneWidget);
        expect(find.text('Belum Ada Pengingat'), findsOneWidget);
        expect(find.byKey(const Key('add_important_date_fab')), findsOneWidget);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });

    testWidgets('form menampilkan pesan validasi saat field wajib kosong', (
      tester,
    ) async {
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
      });

      try {
        await tester.pumpWidget(
          wrapWithApp(db, ImportantDatesScreen(initialNow: fixedNow)),
        );
        await pumpUntilSettledWithRealAsync(tester);

        await tester.tap(find.byKey(const Key('add_important_date_fab')));
        await pumpUntilSettledWithRealAsync(tester);

        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Tambah Pengingat'),
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            'Belum ada pelanggan. Tambahkan pelanggan terlebih dahulu.',
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('important_date_submit_button')));
        await tester.pumpAndSettle();

        expect(find.text('Pelanggan wajib dipilih.'), findsOneWidget);
        expect(find.text('Kategori event wajib dipilih.'), findsOneWidget);
        expect(find.text('Judul event wajib diisi.'), findsOneWidget);
        expect(find.text('Tanggal penting wajib diisi.'), findsOneWidget);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });

    testWidgets('form membuat pengingat baru dari pelanggan SQLite', (
      tester,
    ) async {
      useTallSurface(tester);
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
        await CustomerService(
          database: db,
          clock: () => fixedNow,
        ).createCustomer(name: 'Sinta', phone: '08123456789');
      });

      try {
        await tester.pumpWidget(
          wrapWithApp(db, ImportantDatesScreen(initialNow: fixedNow)),
        );
        await pumpUntilSettledWithRealAsync(tester);

        await tester.tap(find.byKey(const Key('add_important_date_fab')));
        await pumpUntilSettledWithRealAsync(tester);

        await tester.tap(
          find.byKey(const Key('important_date_customer_field')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sinta (08123456789)').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('important_date_type_field')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Birthday').last);
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<SwitchListTile>(
                find.byKey(const Key('important_date_recurring_switch')),
              )
              .value,
          isTrue,
        );

        await tester.enterText(
          find.byKey(const Key('important_date_title_field')),
          'Ulang Tahun Sinta',
        );
        await tester.enterText(
          find.byKey(const Key('important_date_note_field')),
          'Kirim buket',
        );

        await tester.tap(find.byKey(const Key('important_date_date_field')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('20'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pilih'));
        await tester.pumpAndSettle();

        expect(find.text('20 Des 2026'), findsOneWidget);

        await tester.tap(find.byKey(const Key('important_date_submit_button')));
        await pumpUntilSettledWithRealAsync(tester);

        expect(find.text('Ulang Tahun Sinta'), findsOneWidget);
        expect(find.text('20 Des 2026'), findsOneWidget);
        expect(find.text('2 hari lagi'), findsOneWidget);
        expect(find.text('Kirim buket'), findsOneWidget);

        final saved = await tester.runAsync(
          () => ImportantDateService(database: db).getAllImportantDates(),
        );
        expect(saved, hasLength(1));
        expect(saved!.single.title, 'Ulang Tahun Sinta');
        expect(saved.single.eventType, ImportantDateType.birthday);
        expect(saved.single.isRecurringYearly, isTrue);
        expect(saved.single.date, DateTime(2026, 12, 20));
      } finally {
        await tester.runAsync(() => db.close());
      }
    });

    testWidgets('filter kategori event dan pencarian pelanggan bekerja', (
      tester,
    ) async {
      useTallSurface(tester);
      late Database db;
      await tester.runAsync(() async {
        db = await openInMemoryDb();
        await seedBaseData(db);
      });

      try {
        await tester.pumpWidget(
          wrapWithApp(db, ImportantDatesScreen(initialNow: fixedNow)),
        );
        await pumpUntilSettledWithRealAsync(tester);

        expect(find.text('Ulang Tahun Sinta'), findsOneWidget);
        expect(find.text('Anniversary Budi'), findsOneWidget);
        expect(find.text('Lamaran Sinta'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('important_date_filter_birthday')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Ulang Tahun Sinta'), findsOneWidget);
        expect(find.text('Anniversary Budi'), findsNothing);
        expect(find.text('Lamaran Sinta'), findsNothing);

        await tester.tap(
          find.byKey(const Key('important_date_filter_anniversary')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Ulang Tahun Sinta'), findsNothing);
        expect(find.text('Anniversary Budi'), findsOneWidget);
        expect(find.text('Lamaran Sinta'), findsNothing);

        await tester.tap(find.byKey(const Key('important_date_filter_custom')));
        await tester.pumpAndSettle();
        expect(find.text('Ulang Tahun Sinta'), findsNothing);
        expect(find.text('Anniversary Budi'), findsNothing);
        expect(find.text('Lamaran Sinta'), findsOneWidget);
        expect(find.text('Acara Keluarga Budi'), findsOneWidget);

        await tester.tap(find.byKey(const Key('important_date_filter_all')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('important_date_search_field')),
          'budi',
        );
        await tester.pumpAndSettle();
        expect(find.text('Ulang Tahun Sinta'), findsNothing);
        expect(find.text('Anniversary Budi'), findsOneWidget);
        expect(find.text('Acara Keluarga Budi'), findsOneWidget);
        expect(find.text('Lamaran Sinta'), findsNothing);

        await tester.enterText(
          find.byKey(const Key('important_date_search_field')),
          'tidak-ada',
        );
        await tester.pumpAndSettle();
        expect(find.text('Pengingat Tidak Ditemukan'), findsOneWidget);
      } finally {
        await tester.runAsync(() => db.close());
      }
    });
  });

  group('Dashboard Important Dates Integration', () {
    testWidgets(
      'dashboard menampilkan event hari ini, maksimal 3 terdekat, dan navigasi ke Important Dates',
      (tester) async {
        useTallSurface(tester);
        late Database db;
        final now = DateTime.now();
        await tester.runAsync(() async {
          db = await openInMemoryDb();
          final customerService = CustomerService(database: db);
          final importantDateService = ImportantDateService(database: db);
          final sintaId = await customerService.createCustomer(
            name: 'Sinta',
            phone: '08123456789',
          );
          final budiId = await customerService.createCustomer(
            name: 'Budi',
            phone: '08987654321',
          );

          await importantDateService.createImportantDate(
            customerId: sintaId,
            eventType: ImportantDateType.birthday,
            title: 'Ulang Tahun Sinta',
            date: DateTime(1990, now.month, now.day),
          );
          await importantDateService.createImportantDate(
            customerId: budiId,
            eventType: ImportantDateType.anniversary,
            title: 'Anniversary Budi',
            date: DateTime(
              2018,
              now.month,
              now.day,
            ).add(const Duration(days: 1)),
          );
          await importantDateService.createImportantDate(
            customerId: sintaId,
            eventType: ImportantDateType.custom,
            title: 'Lamaran Sinta',
            date: DateTime(now.year, now.month, now.day + 2),
            isRecurringYearly: false,
          );
          await importantDateService.createImportantDate(
            customerId: budiId,
            eventType: ImportantDateType.custom,
            title: 'Acara Keluarga Budi',
            date: DateTime(now.year, now.month, now.day + 3),
            isRecurringYearly: false,
          );
        });

        try {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [databaseProvider.overrideWith((ref) async => db)],
              child: BloomifyApp(router: createBloomifyRouter()),
            ),
          );
          await pumpUntilSettledWithRealAsync(tester);

          expect(find.text('Bloomify'), findsOneWidget);
          expect(find.text('Pengingat Tanggal Penting'), findsOneWidget);
          expect(find.text('1 event hari ini'), findsOneWidget);
          expect(find.text('Sinta • Ulang Tahun Sinta'), findsOneWidget);
          expect(find.text('Budi • Anniversary Budi'), findsOneWidget);
          expect(find.text('Sinta • Lamaran Sinta'), findsOneWidget);
          expect(find.text('Budi • Acara Keluarga Budi'), findsNothing);

          await tester.ensureVisible(
            find.byKey(const Key('dashboard_important_dates_button')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const Key('dashboard_important_dates_button')),
          );
          await pumpUntilSettledWithRealAsync(tester);

          expect(find.text('Important Dates'), findsOneWidget);
          expect(find.text('Ulang Tahun Sinta'), findsOneWidget);
          expect(find.text('Acara Keluarga Budi'), findsOneWidget);
          expect(
            find.byKey(const Key('add_important_date_fab')),
            findsOneWidget,
          );
          expect(find.text('Pengingat'), findsOneWidget);
        } finally {
          await tester.runAsync(() => db.close());
        }
      },
    );
  });
}
