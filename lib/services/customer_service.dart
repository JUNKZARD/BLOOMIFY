import 'package:sqflite/sqflite.dart';

import '../models/business_rule_exception.dart';
import '../models/customer.dart';

class CustomerService {
  CustomerService({required Database database, DateTime Function()? clock})
    : _database = database,
      _clock = clock ?? DateTime.now;

  final Database _database;
  final DateTime Function() _clock;

  /// Menambahkan pelanggan baru ke tabel `customers`.
  Future<int> createCustomer({
    required String name,
    required String phone,
    String? email,
    String? address,
  }) async {
    final trimmedName = name.trim();
    final trimmedPhone = phone.trim();

    if (trimmedName.isEmpty) {
      throw const BusinessRuleException(
        code: 'EMPTY_CUSTOMER_NAME',
        message: 'Nama pelanggan wajib diisi.',
      );
    }
    if (trimmedPhone.isEmpty) {
      throw const BusinessRuleException(
        code: 'EMPTY_CUSTOMER_PHONE',
        message: 'Nomor telepon pelanggan wajib diisi.',
      );
    }

    final trimmedEmail = email?.trim();
    final trimmedAddress = address?.trim();

    return _database.insert('customers', {
      'name': trimmedName,
      'phone': trimmedPhone,
      'email': (trimmedEmail == null || trimmedEmail.isEmpty)
          ? null
          : trimmedEmail,
      'address': (trimmedAddress == null || trimmedAddress.isEmpty)
          ? null
          : trimmedAddress,
      'created_at': _clock().millisecondsSinceEpoch,
    });
  }

  /// Mengambil daftar pelanggan, opsional difilter nama/no. HP.
  Future<List<Customer>> getAllCustomers({String? search}) async {
    final query = search?.trim() ?? '';
    final rows = await _database.query(
      'customers',
      where: query.isEmpty ? null : 'name LIKE ? OR phone LIKE ?',
      whereArgs: query.isEmpty ? null : ['%$query%', '%$query%'],
      orderBy: 'name COLLATE NOCASE ASC, id ASC',
    );
    return rows.map(Customer.fromMap).toList(growable: false);
  }

  Future<Customer?> getCustomerById(int id) async {
    final rows = await _database.query(
      'customers',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Customer.fromMap(rows.first);
  }
}
