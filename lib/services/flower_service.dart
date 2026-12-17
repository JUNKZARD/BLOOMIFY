import 'package:sqflite/sqflite.dart';

import '../models/business_rule_exception.dart';
import '../models/flower.dart';

class FlowerService {
  FlowerService({required Database database, DateTime Function()? clock})
    : _database = database,
      _clock = clock ?? DateTime.now;

  final Database _database;
  final DateTime Function() _clock;

  /// Menambahkan jenis bunga baru. Jika stok awal > 0, mencatat stock_movements
  /// dalam transaksi yang sama.
  Future<int> createFlower({
    required String name,
    required int pricePerStem,
    required int stockStems,
    String unit = 'tangkai',
    int lowStockThreshold = 5,
  }) async {
    final trimmedName = name.trim();
    final trimmedUnit = unit.trim();

    if (trimmedName.isEmpty) {
      throw const BusinessRuleException(
        code: 'EMPTY_FLOWER_NAME',
        message: 'Nama bunga wajib diisi.',
      );
    }
    if (trimmedUnit.isEmpty) {
      throw const BusinessRuleException(
        code: 'EMPTY_FLOWER_UNIT',
        message: 'Satuan bunga wajib diisi.',
      );
    }
    if (pricePerStem < 0) {
      throw const BusinessRuleException(
        code: 'INVALID_FLOWER_PRICE',
        message: 'Harga per tangkai tidak boleh negatif.',
      );
    }
    if (stockStems < 0) {
      throw const BusinessRuleException(
        code: 'INVALID_FLOWER_STOCK',
        message: 'Jumlah stok bunga tidak boleh negatif.',
      );
    }
    if (lowStockThreshold < 0) {
      throw const BusinessRuleException(
        code: 'INVALID_LOW_STOCK_THRESHOLD',
        message: 'Batas stok minimum tidak boleh negatif.',
      );
    }

    return _database.transaction((txn) async {
      final existing = await txn.query(
        'flowers',
        columns: ['id'],
        where: 'name = ?',
        whereArgs: [trimmedName],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        throw BusinessRuleException(
          code: 'DUPLICATE_FLOWER_NAME',
          message: 'Bunga dengan nama "$trimmedName" sudah terdaftar.',
        );
      }

      final nowMillis = _clock().millisecondsSinceEpoch;
      final flowerId = await txn.insert('flowers', {
        'name': trimmedName,
        'price_per_stem': pricePerStem,
        'stock_stems': stockStems,
        'unit': trimmedUnit,
        'low_stock_threshold': lowStockThreshold,
        'is_active': 1,
        'created_at': nowMillis,
      });

      if (stockStems > 0) {
        await txn.insert('stock_movements', {
          'flower_id': flowerId,
          'order_id': null,
          'quantity_change': stockStems,
          'reason': 'initial_stock',
          'created_at': nowMillis,
        });
      }

      return flowerId;
    });
  }

  /// Mengambil daftar bunga. Secara default hanya mengembalikan bunga aktif.
  Future<List<Flower>> getAllFlowers({bool includeArchived = false}) async {
    final rows = await _database.query(
      'flowers',
      where: includeArchived ? null : 'is_active = 1',
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map(Flower.fromMap).toList(growable: false);
  }

  /// Mengambil detail satu bunga berdasarkan [id], atau null jika tidak ada.
  Future<Flower?> getFlowerById(int id) async {
    final rows = await _database.query(
      'flowers',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Flower.fromMap(rows.first);
  }

  /// Memperbarui metadata bunga (nama, harga, satuan, batas stok minimum).
  /// Perubahan stok harus melalui [adjustStock] agar tercatat di stock_movements.
  Future<void> updateFlower({
    required int id,
    required String name,
    required int pricePerStem,
    String unit = 'tangkai',
    int lowStockThreshold = 5,
  }) async {
    final trimmedName = name.trim();
    final trimmedUnit = unit.trim();

    if (trimmedName.isEmpty) {
      throw const BusinessRuleException(
        code: 'EMPTY_FLOWER_NAME',
        message: 'Nama bunga wajib diisi.',
      );
    }
    if (trimmedUnit.isEmpty) {
      throw const BusinessRuleException(
        code: 'EMPTY_FLOWER_UNIT',
        message: 'Satuan bunga wajib diisi.',
      );
    }
    if (pricePerStem < 0) {
      throw const BusinessRuleException(
        code: 'INVALID_FLOWER_PRICE',
        message: 'Harga per tangkai tidak boleh negatif.',
      );
    }
    if (lowStockThreshold < 0) {
      throw const BusinessRuleException(
        code: 'INVALID_LOW_STOCK_THRESHOLD',
        message: 'Batas stok minimum tidak boleh negatif.',
      );
    }

    await _database.transaction((txn) async {
      final current = await txn.query(
        'flowers',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (current.isEmpty) {
        throw StateError('Bunga dengan ID $id tidak ditemukan.');
      }

      final duplicate = await txn.query(
        'flowers',
        columns: ['id'],
        where: 'name = ? AND id != ?',
        whereArgs: [trimmedName, id],
        limit: 1,
      );
      if (duplicate.isNotEmpty) {
        throw BusinessRuleException(
          code: 'DUPLICATE_FLOWER_NAME',
          message: 'Bunga dengan nama "$trimmedName" sudah terdaftar.',
        );
      }

      await txn.update(
        'flowers',
        {
          'name': trimmedName,
          'price_per_stem': pricePerStem,
          'unit': trimmedUnit,
          'low_stock_threshold': lowStockThreshold,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  /// Menyesuaikan stok bunga secara atomik dan mencatatnya di stock_movements.
  /// Menolak perubahan yang menyebabkan stok menjadi negatif.
  Future<int> adjustStock({
    required int flowerId,
    required int quantityChange,
    required String reason,
  }) async {
    if (quantityChange == 0) {
      throw const BusinessRuleException(
        code: 'ZERO_STOCK_ADJUSTMENT',
        message: 'Perubahan stok tidak boleh bernilai nol.',
      );
    }
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw const BusinessRuleException(
        code: 'EMPTY_STOCK_REASON',
        message: 'Alasan perubahan stok wajib diisi.',
      );
    }

    return _database.transaction((txn) async {
      final rows = await txn.query(
        'flowers',
        columns: ['id', 'stock_stems'],
        where: 'id = ?',
        whereArgs: [flowerId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw StateError('Bunga dengan ID $flowerId tidak ditemukan.');
      }

      final currentStock = (rows.first['stock_stems'] as num).toInt();
      final newStock = currentStock + quantityChange;
      if (newStock < 0) {
        throw const BusinessRuleException(
          code: 'NEGATIVE_STOCK_NOT_ALLOWED',
          message: 'Stok bunga tidak boleh negatif setelah perubahan.',
        );
      }

      await txn.update(
        'flowers',
        {'stock_stems': newStock},
        where: 'id = ?',
        whereArgs: [flowerId],
      );

      await txn.insert('stock_movements', {
        'flower_id': flowerId,
        'order_id': null,
        'quantity_change': quantityChange,
        'reason': trimmedReason,
        'created_at': _clock().millisecondsSinceEpoch,
      });

      return newStock;
    });
  }

  /// Mengarsipkan bunga (soft delete) tanpa menghapus data historis transaksi.
  Future<void> archiveFlower(int id) async {
    final updated = await _database.update(
      'flowers',
      {'is_active': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    if (updated != 1) {
      throw StateError('Bunga dengan ID $id tidak ditemukan.');
    }
  }
}
