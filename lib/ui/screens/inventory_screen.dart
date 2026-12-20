import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/flower.dart';
import '../../providers/catalog_providers.dart';
import '../../providers/flower_providers.dart';
import '../../providers/report_providers.dart';
import '../theme/bloomify_theme.dart';
import '../widgets/flower_card.dart';
import '../widgets/flower_form_dialog.dart';
import '../widgets/state_views.dart';
import '../widgets/stock_adjust_dialog.dart';
import '../widgets/summary_stat_card.dart';

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _invalidateFlowerProviders([int? flowerId]) {
    ref.invalidate(flowerListProvider);
    ref.invalidate(flowerStockProvider);
    ref.invalidate(arrangementCatalogDetailsProvider);
    ref.invalidate(dashboardSummaryProvider);
    if (flowerId != null) {
      ref.invalidate(flowerDetailProvider(flowerId));
    }
  }

  Future<void> _openCreateFlowerDialog() async {
    final service = await ref.read(flowerServiceProvider.future);
    if (!mounted) return;

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => FlowerFormDialog(
        onSubmit: (result) async {
          await service.createFlower(
            name: result.name,
            pricePerStem: result.pricePerStem,
            stockStems: result.stockStems,
            unit: result.unit,
            lowStockThreshold: result.lowStockThreshold,
          );
        },
      ),
    );

    if (saved == true) {
      _invalidateFlowerProviders();
    }
  }

  Future<void> _openEditFlowerDialog(Flower flower) async {
    final service = await ref.read(flowerServiceProvider.future);
    if (!mounted || flower.id == null) return;

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => FlowerFormDialog(
        initialFlower: flower,
        onSubmit: (result) async {
          await service.updateFlower(
            id: flower.id!,
            name: result.name,
            pricePerStem: result.pricePerStem,
            unit: result.unit,
            lowStockThreshold: result.lowStockThreshold,
          );
        },
      ),
    );

    if (saved == true) {
      _invalidateFlowerProviders(flower.id);
    }
  }

  Future<void> _openStockAdjustDialog(Flower flower, bool isAddition) async {
    final service = await ref.read(flowerServiceProvider.future);
    if (!mounted || flower.id == null) return;

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => StockAdjustDialog(
        flower: flower,
        isAddition: isAddition,
        onAdjust: (quantityChange, reason) async {
          await service.adjustStock(
            flowerId: flower.id!,
            quantityChange: quantityChange,
            reason: reason,
          );
        },
      ),
    );

    if (saved == true) {
      _invalidateFlowerProviders(flower.id);
    }
  }

  Future<void> _confirmArchiveFlower(Flower flower) async {
    if (flower.id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Arsipkan Bunga'),
        content: Text(
          'Arsipkan "${flower.name}"? Data historis transaksi tetap tersimpan, namun bunga tidak lagi muncul di daftar aktif.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Arsipkan'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final service = await ref.read(flowerServiceProvider.future);
    await service.archiveFlower(flower.id!);
    _invalidateFlowerProviders(flower.id);
  }

  @override
  Widget build(BuildContext context) {
    final flowersAsync = ref.watch(flowerListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Inventori Bunga')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_flower_fab'),
        onPressed: _openCreateFlowerDialog,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Bunga'),
      ),
      body: flowersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorStateView(
          message: 'Gagal memuat inventori bunga: $error',
          onRetry: () => ref.invalidate(flowerListProvider),
        ),
        data: (flowers) {
          final lowStockCount = flowers
              .where((f) => f.stockStems <= f.lowStockThreshold)
              .length;

          final query = _searchQuery.trim().toLowerCase();
          final filtered = query.isEmpty
              ? flowers
              : flowers
                    .where((f) => f.name.toLowerCase().contains(query))
                    .toList(growable: false);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SummaryStatCard(
                            label: 'Jenis Bunga',
                            value: '${flowers.length}',
                            icon: Icons.local_florist_outlined,
                            accentColor: BloomifyTheme.dustyRose,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SummaryStatCard(
                            label: 'Stok Menipis',
                            value: '$lowStockCount',
                            icon: Icons.warning_amber_rounded,
                            accentColor: BloomifyTheme.warningAmber,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('inventory_search_field'),
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Cari nama bunga...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchQuery.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                                icon: const Icon(Icons.clear),
                              ),
                      ),
                      onChanged: (value) =>
                          setState(() => _searchQuery = value),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyStateView(
                        icon: Icons.local_florist_outlined,
                        title: flowers.isEmpty
                            ? 'Belum Ada Data Bunga'
                            : 'Bunga Tidak Ditemukan',
                        message: flowers.isEmpty
                            ? 'Tambahkan stok bunga pertama untuk mulai mengelola inventori.'
                            : 'Tidak ada bunga yang cocok dengan kata kunci "$_searchQuery".',
                        actionLabel: flowers.isEmpty ? 'Tambah Bunga' : null,
                        onAction: flowers.isEmpty
                            ? _openCreateFlowerDialog
                            : null,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, index) {
                          final flower = filtered[index];
                          return FlowerCard(
                            flower: flower,
                            onAddStock: () =>
                                _openStockAdjustDialog(flower, true),
                            onReduceStock: () =>
                                _openStockAdjustDialog(flower, false),
                            onEdit: () => _openEditFlowerDialog(flower),
                            onArchive: () => _confirmArchiveFlower(flower),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
