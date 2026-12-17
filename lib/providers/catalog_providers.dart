import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/arrangement.dart';
import '../models/arrangement_composition.dart';
import '../services/catalog_service.dart';
import 'database_provider.dart';

final catalogServiceProvider = FutureProvider<CatalogService>((ref) async {
  final db = await ref.watch(databaseProvider.future);
  return CatalogService(database: db);
});

/// Daftar rangkaian katalog aktif (`AsyncValue<List<Arrangement>>`).
final arrangementListProvider = FutureProvider<List<Arrangement>>((ref) async {
  final service = await ref.watch(catalogServiceProvider.future);
  return service.getAllArrangements();
});

/// Daftar seluruh rangkaian (aktif & arsip) beserta komposisinya (`AsyncValue<List<ArrangementDetail>>`).
final arrangementCatalogDetailsProvider =
    FutureProvider<List<ArrangementDetail>>((ref) async {
      final service = await ref.watch(catalogServiceProvider.future);
      return service.getAllArrangementsWithComposition(includeArchived: true);
    });

/// Detail rangkaian beserta komposisi bunganya (`AsyncValue<ArrangementDetail?>`).
final arrangementDetailProvider =
    FutureProvider.family<ArrangementDetail?, int>((ref, arrangementId) async {
      final service = await ref.watch(catalogServiceProvider.future);
      return service.getArrangementById(arrangementId);
    });
