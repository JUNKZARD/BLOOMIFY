import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/flower.dart';
import '../services/flower_service.dart';
import 'database_provider.dart';

final flowerServiceProvider = FutureProvider<FlowerService>((ref) async {
  final db = await ref.watch(databaseProvider.future);
  return FlowerService(database: db);
});

/// Daftar bunga aktif (`AsyncValue<List<Flower>>`).
final flowerListProvider = FutureProvider<List<Flower>>((ref) async {
  final service = await ref.watch(flowerServiceProvider.future);
  return service.getAllFlowers();
});

/// Detail satu bunga berdasarkan ID (`AsyncValue<Flower?>`).
final flowerDetailProvider = FutureProvider.family<Flower?, int>((
  ref,
  flowerId,
) async {
  final service = await ref.watch(flowerServiceProvider.future);
  return service.getFlowerById(flowerId);
});

/// Daftar stok bunga aktif diurutkan dari stok terendah (`AsyncValue<List<Flower>>`).
final flowerStockProvider = FutureProvider<List<Flower>>((ref) async {
  final flowers = await ref.watch(flowerListProvider.future);
  final sorted = List<Flower>.of(flowers)
    ..sort((a, b) => a.stockStems.compareTo(b.stockStems));
  return List.unmodifiable(sorted);
});
