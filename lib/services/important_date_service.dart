import 'package:sqflite/sqflite.dart';

import '../models/business_rule_exception.dart';
import '../models/important_date.dart';

class ImportantDateService {
  ImportantDateService({required Database database, DateTime Function()? clock})
    : _database = database,
      _clock = clock ?? DateTime.now;

  final Database _database;
  final DateTime Function() _clock;

  static const String _selectWithCustomer = '''
    SELECT
      d.id,
      d.customer_id,
      d.event_type,
      d.title,
      d.date_at,
      d.note,
      d.is_recurring,
      d.is_active,
      d.created_at,
      c.name AS customer_name
    FROM important_dates d
    INNER JOIN customers c ON c.id = d.customer_id
  ''';

  Future<int> createImportantDate({
    int? customerId,
    ImportantDateType? eventType,
    required String title,
    DateTime? date,
    String? note,
    bool? isRecurringYearly,
  }) async {
    _validateCustomerId(customerId);
    _validateEventType(eventType);
    final trimmedTitle = _validateTitle(title);
    final normalizedDate = _validateDate(date);
    final normalizedNote = _normalizeNote(note);
    final recurring = isRecurringYearly ?? eventType!.defaultsToRecurring;

    return _database.transaction((txn) async {
      await _ensureCustomerExists(txn, customerId!);
      return txn.insert('important_dates', {
        'customer_id': customerId,
        'event_type': eventType!.dbValue,
        'title': trimmedTitle,
        'date_at': normalizedDate.millisecondsSinceEpoch,
        'note': normalizedNote,
        'is_recurring': recurring ? 1 : 0,
        'is_active': 1,
        'created_at': _clock().millisecondsSinceEpoch,
      });
    });
  }

  /// Mengambil daftar tanggal penting beserta nama pelanggan dari JOIN.
  /// Secara default hanya data aktif (belum diarsipkan).
  Future<List<ImportantDate>> getAllImportantDates({
    bool includeArchived = false,
    ImportantDateType? eventType,
    String? customerSearch,
  }) async {
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (!includeArchived) {
      whereClauses.add('d.is_active = 1');
    }
    if (eventType != null) {
      whereClauses.add('d.event_type = ?');
      whereArgs.add(eventType.dbValue);
    }
    final query = customerSearch?.trim() ?? '';
    if (query.isNotEmpty) {
      whereClauses.add('(c.name LIKE ? OR c.phone LIKE ?)');
      whereArgs.addAll(['%$query%', '%$query%']);
    }

    final rows = await _database.rawQuery(
      '$_selectWithCustomer'
      '${whereClauses.isEmpty ? '' : ' WHERE ${whereClauses.join(' AND ')}'}'
      ' ORDER BY d.date_at ASC, d.id ASC',
      whereArgs,
    );
    return rows.map(ImportantDate.fromMap).toList(growable: false);
  }

  /// Mengambil satu tanggal penting berdasarkan ID (termasuk yang diarsipkan).
  Future<ImportantDate?> getImportantDateById(int id) async {
    final rows = await _database.rawQuery(
      '$_selectWithCustomer WHERE d.id = ? LIMIT 1',
      [id],
    );
    if (rows.isEmpty) return null;
    return ImportantDate.fromMap(rows.first);
  }

  Future<void> updateImportantDate({
    required int id,
    required int customerId,
    required ImportantDateType eventType,
    required String title,
    required DateTime date,
    String? note,
    bool? isRecurringYearly,
  }) async {
    if (customerId <= 0) {
      throw const BusinessRuleException(
        code: 'CUSTOMER_REQUIRED',
        message: 'Pelanggan wajib dipilih.',
      );
    }
    final trimmedTitle = _validateTitle(title);
    final normalizedDate = _validateDate(date);
    final normalizedNote = _normalizeNote(note);
    final recurring = isRecurringYearly ?? eventType.defaultsToRecurring;

    await _database.transaction((txn) async {
      final existing = await txn.query(
        'important_dates',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (existing.isEmpty) {
        throw StateError('Tanggal penting dengan ID $id tidak ditemukan.');
      }

      await _ensureCustomerExists(txn, customerId);

      await txn.update(
        'important_dates',
        {
          'customer_id': customerId,
          'event_type': eventType.dbValue,
          'title': trimmedTitle,
          'date_at': normalizedDate.millisecondsSinceEpoch,
          'note': normalizedNote,
          'is_recurring': recurring ? 1 : 0,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  /// Mengarsipkan tanggal penting (soft delete via `is_active = 0`).
  Future<void> archiveImportantDate(int id) async {
    final updated = await _database.update(
      'important_dates',
      {'is_active': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    if (updated != 1) {
      throw StateError('Tanggal penting dengan ID $id tidak ditemukan.');
    }
  }

  void _validateCustomerId(int? customerId) {
    if (customerId == null || customerId <= 0) {
      throw const BusinessRuleException(
        code: 'CUSTOMER_REQUIRED',
        message: 'Pelanggan wajib dipilih.',
      );
    }
  }

  void _validateEventType(ImportantDateType? eventType) {
    if (eventType == null) {
      throw const BusinessRuleException(
        code: 'EVENT_TYPE_REQUIRED',
        message: 'Kategori event wajib dipilih.',
      );
    }
  }

  String _validateTitle(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw const BusinessRuleException(
        code: 'EMPTY_EVENT_TITLE',
        message: 'Judul event wajib diisi.',
      );
    }
    return trimmed;
  }

  DateTime _validateDate(DateTime? date) {
    if (date == null) {
      throw const BusinessRuleException(
        code: 'INVALID_EVENT_DATE',
        message: 'Tanggal penting wajib diisi.',
      );
    }
    if (date.year < 1 || date.year > 9999) {
      throw const BusinessRuleException(
        code: 'INVALID_EVENT_DATE',
        message: 'Tanggal penting tidak valid.',
      );
    }
    return DateTime(date.year, date.month, date.day);
  }

  String? _normalizeNote(String? note) {
    final trimmed = note?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  Future<void> _ensureCustomerExists(
    DatabaseExecutor executor,
    int customerId,
  ) async {
    final rows = await executor.query(
      'customers',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [customerId],
      limit: 1,
    );
    if (rows.isEmpty) {
      throw const BusinessRuleException(
        code: 'CUSTOMER_NOT_FOUND',
        message: 'Pelanggan yang dipilih tidak ditemukan.',
      );
    }
  }
}
