import '../models/important_date.dart';

/// Hasil perhitungan occurrence terdekat untuk sebuah important date.
class UpcomingImportantDate {
  const UpcomingImportantDate({
    required this.importantDate,
    required this.occurrenceDate,
    required this.daysUntil,
  });

  final ImportantDate importantDate;

  /// Tanggal occurrence berikutnya (sudah dinormalisasi ke tanggal lokal).
  final DateTime occurrenceDate;

  /// Selisih hari kalender dari tanggal referensi; 0 berarti hari ini.
  final int daysUntil;

  bool get isToday => daysUntil == 0;
}

/// Business logic murni untuk pengingat tanggal penting (tanpa widget/SQLite).
///
/// Kebijakan tanggal 29 Februari: pada tahun non-kabisat, occurrence dihitung
/// sebagai 28 Februari. Kebijakan ini dipakai konsisten oleh
/// [getNextOccurrence], [getDaysUntilEvent], [isEventToday], dan
/// [getUpcomingDates].
class ReminderLogic {
  const ReminderLogic._();

  /// Menghilangkan komponen jam/menit/detik dengan tanggal lokal.
  static DateTime normalizeDate(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static bool isLeapYear(int year) =>
      (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;

  static DateTime _occurrenceInYear(DateTime originalDate, int year) {
    final month = originalDate.month;
    final day = originalDate.day;
    if (month == 2 && day == 29 && !isLeapYear(year)) {
      return DateTime(year, 2, 28);
    }
    return DateTime(year, month, day);
  }

  static int _calendarDaysBetween(DateTime from, DateTime to) {
    final fromUtc = DateTime.utc(from.year, from.month, from.day);
    final toUtc = DateTime.utc(to.year, to.month, to.day);
    return toUtc.difference(fromUtc).inDays;
  }

  /// Mengembalikan occurrence terdekat pada atau setelah tanggal referensi.
  ///
  /// Untuk event non-recurring, tanggal asli dikembalikan apa adanya (bisa
  /// berada di masa lalu). Untuk event recurring, occurrence dihitung pada
  /// tahun berjalan, lalu loncat ke tahun berikutnya bila sudah lewat.
  static DateTime getNextOccurrence(
    ImportantDate importantDate,
    DateTime referenceDate,
  ) {
    final reference = normalizeDate(referenceDate);
    final original = normalizeDate(importantDate.date);

    if (!importantDate.isRecurringYearly) {
      return original;
    }

    var occurrence = _occurrenceInYear(original, reference.year);
    if (occurrence.isBefore(reference)) {
      occurrence = _occurrenceInYear(original, reference.year + 1);
    }
    return occurrence;
  }

  /// Selisih hari kalender menuju occurrence terdekat.
  ///
  /// Nilai 0 berarti hari ini, positif berarti beberapa hari lagi, dan negatif
  /// hanya mungkin untuk event non-recurring yang sudah lewat.
  static int getDaysUntilEvent(
    ImportantDate importantDate,
    DateTime referenceDate,
  ) {
    final reference = normalizeDate(referenceDate);
    final occurrence = getNextOccurrence(importantDate, reference);
    return _calendarDaysBetween(reference, occurrence);
  }

  static bool isEventToday(
    ImportantDate importantDate,
    DateTime referenceDate,
  ) => getDaysUntilEvent(importantDate, referenceDate) == 0;

  /// Memfilter daftar berdasarkan jenis event. `null` berarti semua jenis.
  static List<ImportantDate> filterByEventType(
    List<ImportantDate> dates,
    ImportantDateType? eventType,
  ) {
    if (eventType == null) return List.unmodifiable(dates);
    return List.unmodifiable(
      dates.where((date) => date.eventType == eventType),
    );
  }

  /// Daftar reminder aktif yang diurutkan dari tanggal terdekat.
  ///
  /// Event non-recurring yang sudah lewat tidak disertakan. Event hari ini
  /// (daysUntil == 0) selalu disertakan di urutan teratas.
  static List<UpcomingImportantDate> getUpcomingDates(
    List<ImportantDate> dates, {
    required DateTime referenceDate,
    ImportantDateType? eventType,
    int? limit,
    bool includeArchived = false,
  }) {
    final reference = normalizeDate(referenceDate);
    final filtered = <UpcomingImportantDate>[];

    for (final date in filterByEventType(dates, eventType)) {
      if (!includeArchived && !date.isActive) continue;
      final occurrence = getNextOccurrence(date, reference);
      final daysUntil = _calendarDaysBetween(reference, occurrence);
      if (!date.isRecurringYearly && daysUntil < 0) continue;
      filtered.add(
        UpcomingImportantDate(
          importantDate: date,
          occurrenceDate: occurrence,
          daysUntil: daysUntil,
        ),
      );
    }

    filtered.sort((a, b) {
      final daysCompare = a.daysUntil.compareTo(b.daysUntil);
      if (daysCompare != 0) return daysCompare;
      final dateCompare = a.occurrenceDate.compareTo(b.occurrenceDate);
      if (dateCompare != 0) return dateCompare;
      final customerCompare = (a.importantDate.customerName ?? '')
          .toLowerCase()
          .compareTo((b.importantDate.customerName ?? '').toLowerCase());
      if (customerCompare != 0) return customerCompare;
      final titleCompare = a.importantDate.title.toLowerCase().compareTo(
        b.importantDate.title.toLowerCase(),
      );
      if (titleCompare != 0) return titleCompare;
      return (a.importantDate.id ?? 0).compareTo(b.importantDate.id ?? 0);
    });

    final result = limit != null && limit >= 0 && filtered.length > limit
        ? filtered.sublist(0, limit)
        : filtered;
    return List.unmodifiable(result);
  }
}
