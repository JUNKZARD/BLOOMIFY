import 'package:bloomify/models/important_date.dart';
import 'package:bloomify/services/reminder_logic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixedNow = DateTime(2026, 12, 18, 10);

  ImportantDate makeDate({
    int id = 1,
    int customerId = 1,
    ImportantDateType type = ImportantDateType.birthday,
    String title = 'Ulang Tahun',
    required DateTime date,
    String? note,
    bool? recurring,
    bool isActive = true,
    String? customerName = 'Sinta',
  }) {
    return ImportantDate(
      id: id,
      customerId: customerId,
      eventType: type,
      title: title,
      date: date,
      note: note,
      isRecurringYearly: recurring,
      isActive: isActive,
      customerName: customerName,
    );
  }

  group('ReminderLogic - getNextOccurrence & getDaysUntilEvent', () {
    test('event hari ini terdeteksi walaupun jam referensi berbeda', () {
      final event = makeDate(
        type: ImportantDateType.birthday,
        date: DateTime(1990, 12, 18),
      );
      final lateReference = DateTime(2026, 12, 18, 23, 59);

      expect(ReminderLogic.isEventToday(event, lateReference), isTrue);
      expect(ReminderLogic.getDaysUntilEvent(event, lateReference), 0);
      expect(
        ReminderLogic.getNextOccurrence(event, lateReference),
        DateTime(2026, 12, 18),
      );

      final earlyReference = DateTime(2026, 12, 18, 0, 1);
      expect(ReminderLogic.isEventToday(event, earlyReference), isTrue);
      expect(ReminderLogic.getDaysUntilEvent(event, earlyReference), 0);
    });

    test('event besok terhitung 1 hari lagi', () {
      final event = makeDate(
        type: ImportantDateType.anniversary,
        date: DateTime(2015, 12, 19),
      );

      expect(ReminderLogic.isEventToday(event, fixedNow), isFalse);
      expect(ReminderLogic.getDaysUntilEvent(event, fixedNow), 1);
      expect(
        ReminderLogic.getNextOccurrence(event, fixedNow),
        DateTime(2026, 12, 19),
      );
    });

    test(
      'event sudah lewat tetapi recurring memakai occurrence berikutnya',
      () {
        final event = makeDate(
          type: ImportantDateType.anniversary,
          date: DateTime(2010, 1, 10),
        );

        expect(
          ReminderLogic.getNextOccurrence(event, fixedNow),
          DateTime(2027, 1, 10),
        );
        expect(ReminderLogic.getDaysUntilEvent(event, fixedNow), 23);
        expect(ReminderLogic.isEventToday(event, fixedNow), isFalse);
      },
    );

    test('perhitungan pergantian tahun berjalan dengan benar', () {
      final newYear = makeDate(
        type: ImportantDateType.birthday,
        date: DateTime(2000, 1, 1),
      );
      final yearEnd = makeDate(
        id: 2,
        type: ImportantDateType.birthday,
        date: DateTime(1995, 12, 30),
      );
      final reference = DateTime(2026, 12, 30, 22, 15);

      expect(
        ReminderLogic.getNextOccurrence(newYear, reference),
        DateTime(2027, 1, 1),
      );
      expect(ReminderLogic.getDaysUntilEvent(newYear, reference), 2);
      expect(ReminderLogic.isEventToday(yearEnd, reference), isTrue);
    });

    test('birthday dan anniversary default recurring yearly', () {
      final birthday = makeDate(
        type: ImportantDateType.birthday,
        date: DateTime(1990, 6, 1),
      );
      final anniversary = makeDate(
        type: ImportantDateType.anniversary,
        date: DateTime(2018, 6, 1),
      );
      final custom = makeDate(
        type: ImportantDateType.custom,
        date: DateTime(2027, 6, 1),
      );

      expect(birthday.isRecurringYearly, isTrue);
      expect(anniversary.isRecurringYearly, isTrue);
      expect(custom.isRecurringYearly, isFalse);

      expect(
        ReminderLogic.getNextOccurrence(birthday, fixedNow),
        DateTime(2027, 6, 1),
      );
      expect(
        ReminderLogic.getNextOccurrence(anniversary, fixedNow),
        DateTime(2027, 6, 1),
      );
      expect(
        ReminderLogic.getNextOccurrence(custom, fixedNow),
        DateTime(2027, 6, 1),
      );
    });

    test('custom event non-recurring memakai tanggal asli dan bisa lewat', () {
      final futureCustom = makeDate(
        type: ImportantDateType.custom,
        date: DateTime(2026, 12, 20),
      );
      final pastCustom = makeDate(
        id: 2,
        type: ImportantDateType.custom,
        date: DateTime(2026, 12, 17),
      );

      expect(
        ReminderLogic.getNextOccurrence(futureCustom, fixedNow),
        DateTime(2026, 12, 20),
      );
      expect(ReminderLogic.getDaysUntilEvent(futureCustom, fixedNow), 2);
      expect(
        ReminderLogic.getNextOccurrence(pastCustom, fixedNow),
        DateTime(2026, 12, 17),
      );
      expect(ReminderLogic.getDaysUntilEvent(pastCustom, fixedNow), -1);
    });

    test('tanggal 29 Februari memakai 28 Februari pada tahun non-kabisat', () {
      final leapBirthday = makeDate(
        type: ImportantDateType.birthday,
        date: DateTime(2024, 2, 29),
      );

      // Tahun kabisat: tetap 29 Februari.
      expect(
        ReminderLogic.getNextOccurrence(leapBirthday, DateTime(2024, 1, 15)),
        DateTime(2024, 2, 29),
      );
      expect(
        ReminderLogic.isEventToday(leapBirthday, DateTime(2024, 2, 29)),
        isTrue,
      );

      // Tahun non-kabisat: occurrence 28 Februari.
      expect(
        ReminderLogic.getNextOccurrence(leapBirthday, DateTime(2025, 1, 15)),
        DateTime(2025, 2, 28),
      );
      expect(
        ReminderLogic.isEventToday(leapBirthday, DateTime(2025, 2, 28)),
        isTrue,
      );
      expect(
        ReminderLogic.isEventToday(leapBirthday, DateTime(2025, 3, 1)),
        isFalse,
      );
      expect(
        ReminderLogic.getNextOccurrence(leapBirthday, DateTime(2025, 3, 1)),
        DateTime(2026, 2, 28),
      );
      expect(
        ReminderLogic.getNextOccurrence(leapBirthday, DateTime(2027, 3, 1)),
        DateTime(2028, 2, 29),
      );
    });

    test('perhitungan sisa hari memakai selisih hari kalender', () {
      final event = makeDate(
        type: ImportantDateType.custom,
        date: DateTime(2026, 12, 25),
        recurring: false,
      );

      expect(
        ReminderLogic.getDaysUntilEvent(event, DateTime(2026, 12, 18, 23, 59)),
        7,
      );
      expect(
        ReminderLogic.getDaysUntilEvent(event, DateTime(2026, 12, 18, 0, 1)),
        7,
      );
      expect(
        ReminderLogic.getDaysUntilEvent(event, DateTime(2026, 12, 25, 23, 59)),
        0,
      );
    });
  });

  group('ReminderLogic - filter & upcoming', () {
    test('filterByEventType menyaring Birthday, Anniversary, dan Custom', () {
      final dates = [
        makeDate(
          id: 1,
          type: ImportantDateType.birthday,
          title: 'Ultah Sinta',
          date: DateTime(1990, 1, 1),
        ),
        makeDate(
          id: 2,
          type: ImportantDateType.anniversary,
          title: 'Anniversary Sinta',
          date: DateTime(2015, 2, 2),
        ),
        makeDate(
          id: 3,
          type: ImportantDateType.custom,
          title: 'Lamaran',
          date: DateTime(2027, 3, 3),
        ),
      ];

      expect(ReminderLogic.filterByEventType(dates, null), hasLength(3));
      expect(
        ReminderLogic.filterByEventType(
          dates,
          ImportantDateType.birthday,
        ).map((date) => date.title),
        ['Ultah Sinta'],
      );
      expect(
        ReminderLogic.filterByEventType(
          dates,
          ImportantDateType.anniversary,
        ).map((date) => date.title),
        ['Anniversary Sinta'],
      );
      expect(
        ReminderLogic.filterByEventType(
          dates,
          ImportantDateType.custom,
        ).map((date) => date.title),
        ['Lamaran'],
      );
    });

    test('getUpcomingDates mengurutkan reminder dari tanggal terdekat', () {
      final dates = [
        makeDate(
          id: 1,
          title: '10 hari lagi',
          date: DateTime(2026, 12, 28),
          type: ImportantDateType.custom,
          recurring: false,
        ),
        makeDate(
          id: 2,
          title: 'Hari ini',
          date: DateTime(1990, 12, 18),
          type: ImportantDateType.birthday,
        ),
        makeDate(
          id: 3,
          title: 'Besok',
          date: DateTime(2026, 12, 19),
          type: ImportantDateType.custom,
          recurring: false,
        ),
        makeDate(
          id: 4,
          title: '3 hari lagi',
          date: DateTime(2015, 12, 21),
          type: ImportantDateType.anniversary,
        ),
        makeDate(
          id: 5,
          title: 'Sudah lewat',
          date: DateTime(2026, 12, 17),
          type: ImportantDateType.custom,
          recurring: false,
        ),
        makeDate(
          id: 6,
          title: 'Diarsipkan',
          date: DateTime(2026, 12, 18),
          type: ImportantDateType.custom,
          recurring: false,
          isActive: false,
        ),
      ];

      final upcoming = ReminderLogic.getUpcomingDates(
        dates,
        referenceDate: fixedNow,
      );

      expect(upcoming.map((item) => item.importantDate.title).toList(), [
        'Hari ini',
        'Besok',
        '3 hari lagi',
        '10 hari lagi',
      ]);
      expect(upcoming.map((item) => item.daysUntil).toList(), [0, 1, 3, 10]);
      expect(upcoming.first.isToday, isTrue);

      final limited = ReminderLogic.getUpcomingDates(
        dates,
        referenceDate: fixedNow,
        limit: 2,
      );
      expect(limited.map((item) => item.importantDate.title), [
        'Hari ini',
        'Besok',
      ]);

      final typed = ReminderLogic.getUpcomingDates(
        dates,
        referenceDate: fixedNow,
        eventType: ImportantDateType.anniversary,
      );
      expect(typed.map((item) => item.importantDate.title), ['3 hari lagi']);
    });
  });
}
