import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/order_status.dart';
import '../../providers/order_providers.dart';
import '../theme/bloomify_theme.dart';
import '../widgets/order_card.dart';
import '../widgets/order_status_badge.dart';
import '../widgets/state_views.dart';
import '../widgets/summary_stat_card.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  OrderStatus? _selectedStatus;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(orderListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Pesanan')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_order_fab'),
        onPressed: () => context.push('/orders/new'),
        icon: const Icon(Icons.add),
        label: const Text('Buat Pesanan'),
      ),
      body: ordersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorStateView(
          message: 'Gagal memuat daftar pesanan: $error',
          onRetry: () => ref.invalidate(orderListProvider),
        ),
        data: (orders) {
          final pendingCount = orders
              .where((o) => o.status == OrderStatus.pending)
              .length;
          final activeProcessCount = orders
              .where(
                (o) =>
                    o.status == OrderStatus.processing ||
                    o.status == OrderStatus.ready,
              )
              .length;

          final query = _searchQuery.trim().toLowerCase();
          final filtered = orders
              .where((order) {
                if (_selectedStatus != null &&
                    order.status != _selectedStatus) {
                  return false;
                }
                if (query.isNotEmpty &&
                    !order.customerName.toLowerCase().contains(query) &&
                    !order.customerPhone.toLowerCase().contains(query)) {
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
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SummaryStatCard(
                            label: 'Menunggu Proses',
                            value: '$pendingCount',
                            icon: Icons.hourglass_top_rounded,
                            accentColor: BloomifyTheme.warningAmber,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SummaryStatCard(
                            label: 'Diproses / Siap',
                            value: '$activeProcessCount',
                            icon: Icons.local_shipping_outlined,
                            accentColor: BloomifyTheme.sageGreen,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('orders_search_field'),
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Cari nama pelanggan atau no. HP...',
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
                            selected: _selectedStatus == null,
                            onSelected: (_) =>
                                setState(() => _selectedStatus = null),
                          ),
                          const SizedBox(width: 8),
                          for (final status in OrderStatus.values) ...[
                            FilterChip(
                              label: Text(orderStatusLabel(status)),
                              selected: _selectedStatus == status,
                              onSelected: (_) =>
                                  setState(() => _selectedStatus = status),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyStateView(
                        icon: Icons.receipt_long_outlined,
                        title: orders.isEmpty
                            ? 'Belum Ada Pesanan'
                            : 'Pesanan Tidak Ditemukan',
                        message: orders.isEmpty
                            ? 'Buat pesanan pertama dari katalog atau buket custom.'
                            : 'Tidak ada pesanan yang cocok dengan filter saat ini.',
                        actionLabel: orders.isEmpty ? 'Buat Pesanan' : null,
                        onAction: orders.isEmpty
                            ? () => context.push('/orders/new')
                            : null,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, index) {
                          final order = filtered[index];
                          return OrderCard(
                            order: order,
                            onTap: () {
                              if (order.id != null) {
                                context.push('/orders/${order.id}');
                              }
                            },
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
