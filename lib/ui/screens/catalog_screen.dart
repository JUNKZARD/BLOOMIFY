import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/arrangement_composition.dart';
import '../../models/arrangement_type.dart';
import '../../providers/catalog_providers.dart';
import '../widgets/arrangement_card.dart';
import '../widgets/arrangement_form_dialog.dart';
import '../widgets/state_views.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  ArrangementType? _selectedCategory;
  bool _showArchived = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _invalidateCatalogProviders([int? arrangementId]) {
    ref.invalidate(arrangementListProvider);
    ref.invalidate(arrangementCatalogDetailsProvider);
    if (arrangementId != null) {
      ref.invalidate(arrangementDetailProvider(arrangementId));
    }
  }

  Future<void> _openCreateArrangementDialog() async {
    final service = await ref.read(catalogServiceProvider.future);
    if (!mounted) return;

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ArrangementFormDialog(
        onSubmit: (result) async {
          await service.createArrangement(
            name: result.name,
            type: result.type,
            price: result.price,
            description: result.description,
            composition: result.composition,
          );
        },
      ),
    );

    if (saved == true) {
      _invalidateCatalogProviders();
    }
  }

  Future<void> _openEditArrangementDialog(ArrangementDetail detail) async {
    final service = await ref.read(catalogServiceProvider.future);
    final arrangementId = detail.arrangement.id;
    if (!mounted || arrangementId == null) return;

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ArrangementFormDialog(
        initialDetail: detail,
        onSubmit: (result) async {
          await service.updateArrangement(
            id: arrangementId,
            name: result.name,
            type: result.type,
            price: result.price,
            description: result.description,
          );
          await service.updateArrangementComposition(
            arrangementId: arrangementId,
            composition: result.composition,
          );
        },
      ),
    );

    if (saved == true) {
      _invalidateCatalogProviders(arrangementId);
    }
  }

  Future<void> _confirmArchiveArrangement(ArrangementDetail detail) async {
    final arrangementId = detail.arrangement.id;
    if (arrangementId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Arsipkan Produk'),
        content: Text(
          'Arsipkan "${detail.arrangement.name}"? Pesanan lama yang memakai produk ini tidak akan berubah.',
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

    final service = await ref.read(catalogServiceProvider.future);
    await service.archiveArrangement(arrangementId);
    _invalidateCatalogProviders(arrangementId);
  }

  @override
  Widget build(BuildContext context) {
    final catalogAsync = ref.watch(arrangementCatalogDetailsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Katalog Rangkaian')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_arrangement_fab'),
        onPressed: _openCreateArrangementDialog,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Rangkaian'),
      ),
      body: catalogAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorStateView(
          message: 'Gagal memuat katalog rangkaian: $error',
          onRetry: () => ref.invalidate(arrangementCatalogDetailsProvider),
        ),
        data: (details) {
          final query = _searchQuery.trim().toLowerCase();
          final filtered = details
              .where((detail) {
                if (!_showArchived && !detail.arrangement.isActive) {
                  return false;
                }
                if (_selectedCategory != null &&
                    detail.arrangement.type != _selectedCategory) {
                  return false;
                }
                if (query.isNotEmpty &&
                    !detail.arrangement.name.toLowerCase().contains(query)) {
                  return false;
                }
                return true;
              })
              .toList(growable: false);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      key: const Key('catalog_search_field'),
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Cari nama rangkaian...',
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
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          FilterChip(
                            label: const Text('Semua'),
                            selected: _selectedCategory == null,
                            onSelected: (_) =>
                                setState(() => _selectedCategory = null),
                          ),
                          const SizedBox(width: 8),
                          for (final type in ArrangementType.values) ...[
                            FilterChip(
                              label: Text(type.displayName),
                              selected: _selectedCategory == type,
                              onSelected: (_) =>
                                  setState(() => _selectedCategory = type),
                            ),
                            const SizedBox(width: 8),
                          ],
                          FilterChip(
                            label: const Text('Tampilkan Arsip'),
                            selected: _showArchived,
                            onSelected: (selected) =>
                                setState(() => _showArchived = selected),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyStateView(
                        icon: Icons.spa_outlined,
                        title: details.isEmpty
                            ? 'Belum Ada Produk Katalog'
                            : 'Produk Tidak Ditemukan',
                        message: details.isEmpty
                            ? 'Tambahkan rangkaian buket, bunga meja, atau papan ucapan pertama.'
                            : 'Coba ubah filter kategori atau kata kunci pencarian.',
                        actionLabel: details.isEmpty
                            ? 'Tambah Rangkaian'
                            : null,
                        onAction: details.isEmpty
                            ? _openCreateArrangementDialog
                            : null,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, index) {
                          final detail = filtered[index];
                          return ArrangementCard(
                            detail: detail,
                            onEdit: () => _openEditArrangementDialog(detail),
                            onArchive: () => _confirmArchiveArrangement(detail),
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
