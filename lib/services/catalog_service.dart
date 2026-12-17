import 'package:sqflite/sqflite.dart';

import '../models/arrangement.dart';
import '../models/arrangement_composition.dart';
import '../models/arrangement_type.dart';
import '../models/business_rule_exception.dart';

class CatalogService {
  CatalogService({required Database database, DateTime Function()? clock})
    : _database = database,
      _clock = clock ?? DateTime.now;

  final Database _database;
  final DateTime Function() _clock;

  /// Membuat produk rangkaian baru beserta komposisi bunganya secara atomik.
  Future<int> createArrangement({
    required String name,
    required ArrangementType type,
    required int price,
    String? description,
    String? imagePath,
    List<ArrangementFlowerInput> composition = const [],
    bool requiresFlowers = true,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const BusinessRuleException(
        code: 'EMPTY_ARRANGEMENT_NAME',
        message: 'Nama rangkaian wajib diisi.',
      );
    }
    if (price < 0) {
      throw const BusinessRuleException(
        code: 'INVALID_ARRANGEMENT_PRICE',
        message: 'Harga rangkaian tidak boleh negatif.',
      );
    }

    return _database.transaction((txn) async {
      await _validateComposition(
        txn,
        composition: composition,
        requiresFlowers: requiresFlowers,
      );

      final arrangementId = await txn.insert('arrangements', {
        'name': trimmedName,
        'type': type.dbValue,
        'price': price,
        'description': description?.trim(),
        'image_path': imagePath?.trim(),
        'is_active': 1,
        'created_at': _clock().millisecondsSinceEpoch,
      });

      for (final item in composition) {
        await txn.insert('arrangement_flowers', {
          'arrangement_id': arrangementId,
          'flower_id': item.flowerId,
          'stems_per_unit': item.stemsPerUnit,
        });
      }

      return arrangementId;
    });
  }

  /// Mengambil daftar rangkaian katalog. Secara default hanya produk aktif.
  Future<List<Arrangement>> getAllArrangements({
    bool includeArchived = false,
    ArrangementType? type,
  }) async {
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (!includeArchived) {
      whereClauses.add('is_active = 1');
    }
    if (type != null) {
      whereClauses.add('type = ?');
      whereArgs.add(type.dbValue);
    }

    final rows = await _database.query(
      'arrangements',
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(Arrangement.fromMap).toList(growable: false);
  }

  /// Mengambil seluruh rangkaian beserta komposisi bunganya.
  Future<List<ArrangementDetail>> getAllArrangementsWithComposition({
    bool includeArchived = false,
  }) async {
    final arrangements = await getAllArrangements(
      includeArchived: includeArchived,
    );
    final details = <ArrangementDetail>[];
    for (final arrangement in arrangements) {
      final id = arrangement.id;
      if (id == null) continue;
      final detail = await getArrangementById(id);
      if (detail != null) {
        details.add(detail);
      }
    }
    return details;
  }

  /// Mengambil detail rangkaian beserta komposisi bunganya, atau null jika tidak ada.
  Future<ArrangementDetail?> getArrangementById(int id) async {
    final rows = await _database.query(
      'arrangements',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final arrangement = Arrangement.fromMap(rows.first);
    final compositionRows = await _database.rawQuery(
      '''
      SELECT
        af.arrangement_id,
        af.flower_id,
        af.stems_per_unit,
        f.name AS flower_name,
        f.unit AS unit,
        f.is_active AS flower_is_active
      FROM arrangement_flowers af
      INNER JOIN flowers f ON f.id = af.flower_id
      WHERE af.arrangement_id = ?
      ORDER BY f.name COLLATE NOCASE ASC
      ''',
      [id],
    );

    return ArrangementDetail(
      arrangement: arrangement,
      composition: compositionRows
          .map(ArrangementFlowerItem.fromMap)
          .toList(growable: false),
    );
  }

  /// Memperbarui data dasar rangkaian tanpa mengubah snapshot pesanan lama.
  Future<void> updateArrangement({
    required int id,
    required String name,
    required ArrangementType type,
    required int price,
    String? description,
    String? imagePath,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const BusinessRuleException(
        code: 'EMPTY_ARRANGEMENT_NAME',
        message: 'Nama rangkaian wajib diisi.',
      );
    }
    if (price < 0) {
      throw const BusinessRuleException(
        code: 'INVALID_ARRANGEMENT_PRICE',
        message: 'Harga rangkaian tidak boleh negatif.',
      );
    }

    final updated = await _database.update(
      'arrangements',
      {
        'name': trimmedName,
        'type': type.dbValue,
        'price': price,
        'description': description?.trim(),
        'image_path': imagePath?.trim(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    if (updated != 1) {
      throw StateError('Rangkaian dengan ID $id tidak ditemukan.');
    }
  }

  /// Memperbarui komposisi bunga rangkaian secara atomik dalam transaksi SQLite.
  /// Tidak mengubah snapshot kebutuhan bunga pada pesanan yang sudah dibuat.
  Future<void> updateArrangementComposition({
    required int arrangementId,
    required List<ArrangementFlowerInput> composition,
    bool requiresFlowers = true,
  }) async {
    await _database.transaction((txn) async {
      final existing = await txn.query(
        'arrangements',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [arrangementId],
        limit: 1,
      );
      if (existing.isEmpty) {
        throw StateError('Rangkaian dengan ID $arrangementId tidak ditemukan.');
      }

      await _validateComposition(
        txn,
        composition: composition,
        requiresFlowers: requiresFlowers,
      );

      await txn.delete(
        'arrangement_flowers',
        where: 'arrangement_id = ?',
        whereArgs: [arrangementId],
      );

      for (final item in composition) {
        await txn.insert('arrangement_flowers', {
          'arrangement_id': arrangementId,
          'flower_id': item.flowerId,
          'stems_per_unit': item.stemsPerUnit,
        });
      }
    });
  }

  /// Mengarsipkan produk rangkaian (soft delete).
  Future<void> archiveArrangement(int id) async {
    final updated = await _database.update(
      'arrangements',
      {'is_active': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    if (updated != 1) {
      throw StateError('Rangkaian dengan ID $id tidak ditemukan.');
    }
  }

  Future<void> _validateComposition(
    Transaction txn, {
    required List<ArrangementFlowerInput> composition,
    required bool requiresFlowers,
  }) async {
    if (requiresFlowers && composition.isEmpty) {
      throw const BusinessRuleException(
        code: 'EMPTY_ARRANGEMENT_COMPOSITION',
        message: 'Komposisi bunga tidak boleh kosong untuk produk ini.',
      );
    }

    final seenFlowerIds = <int>{};
    for (final item in composition) {
      if (item.stemsPerUnit <= 0) {
        throw const BusinessRuleException(
          code: 'INVALID_STEM_QUANTITY',
          message: 'Jumlah tangkai wajib lebih dari nol.',
        );
      }
      if (!seenFlowerIds.add(item.flowerId)) {
        throw BusinessRuleException(
          code: 'DUPLICATE_COMPOSITION_FLOWER',
          message: 'Bunga ID ${item.flowerId} tercantum lebih dari sekali.',
        );
      }

      final flowerRows = await txn.query(
        'flowers',
        columns: ['id', 'name', 'is_active'],
        where: 'id = ?',
        whereArgs: [item.flowerId],
        limit: 1,
      );
      if (flowerRows.isEmpty) {
        throw BusinessRuleException(
          code: 'FLOWER_NOT_FOUND',
          message: 'Bunga ID ${item.flowerId} tidak ditemukan.',
        );
      }

      final isActive = (flowerRows.first['is_active'] as num).toInt() == 1;
      if (!isActive) {
        throw BusinessRuleException(
          code: 'ARCHIVED_FLOWER_NOT_ALLOWED',
          message:
              'Bunga "${flowerRows.first['name']}" sudah diarsipkan dan tidak dapat dipilih.',
        );
      }
    }
  }
}
