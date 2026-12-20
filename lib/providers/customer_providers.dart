import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/customer.dart';
import '../services/customer_service.dart';
import 'database_provider.dart';

final customerServiceProvider = FutureProvider<CustomerService>((ref) async {
  final db = await ref.watch(databaseProvider.future);
  return CustomerService(database: db);
});

/// Daftar seluruh pelanggan dari SQLite (`AsyncValue<List<Customer>>`).
final customerListProvider = FutureProvider<List<Customer>>((ref) async {
  final service = await ref.watch(customerServiceProvider.future);
  return service.getAllCustomers();
});
