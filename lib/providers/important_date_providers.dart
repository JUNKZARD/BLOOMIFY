import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/important_date.dart';
import '../services/important_date_service.dart';
import 'database_provider.dart';

final importantDateServiceProvider = FutureProvider<ImportantDateService>((
  ref,
) async {
  final db = await ref.watch(databaseProvider.future);
  return ImportantDateService(database: db);
});

/// Daftar tanggal penting aktif beserta nama pelanggannya.
final importantDateListProvider = FutureProvider<List<ImportantDate>>((
  ref,
) async {
  final service = await ref.watch(importantDateServiceProvider.future);
  return service.getAllImportantDates();
});

/// Detail satu tanggal penting berdasarkan ID.
final importantDateDetailProvider = FutureProvider.family<ImportantDate?, int>((
  ref,
  importantDateId,
) async {
  final service = await ref.watch(importantDateServiceProvider.future);
  return service.getImportantDateById(importantDateId);
});
