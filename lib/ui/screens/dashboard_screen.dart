import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/order_status.dart';
import '../../providers/catalog_providers.dart';
import '../../providers/flower_providers.dart';
import '../../providers/order_providers.dart';
import '../theme/bloomify_theme.dart';
import '../widgets/summary_stat_card.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flowersAsync = ref.watch(flowerListProvider);
    final arrangementsAsync = ref.watch(arrangementListProvider);
    final ordersAsync = ref.watch(orderListProvider);

    final flowerCount = flowersAsync.maybeWhen(
      data: (items) => items.length.toString(),
      orElse: () => '-',
    );
    final lowStockCount = flowersAsync.maybeWhen(
      data: (items) => items
          .where((flower) => flower.stockStems <= flower.lowStockThreshold)
          .length
          .toString(),
      orElse: () => '-',
    );
    final catalogCount = arrangementsAsync.maybeWhen(
      data: (items) => items.length.toString(),
      orElse: () => '-',
    );
    final activeOrderCount = ordersAsync.maybeWhen(
      data: (items) => items
          .where(
            (o) =>
                o.status == OrderStatus.pending ||
                o.status == OrderStatus.processing ||
                o.status == OrderStatus.ready,
          )
          .length
          .toString(),
      orElse: () => '-',
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Bloomify')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Ringkasan Toko Bunga',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: BloomifyTheme.darkCharcoal,
            ),
          ),
          const SizedBox(height: 12),
          SummaryStatCard(
            label: 'Jenis Bunga Aktif',
            value: flowerCount,
            icon: Icons.local_florist_outlined,
            accentColor: BloomifyTheme.dustyRose,
          ),
          const SizedBox(height: 10),
          SummaryStatCard(
            label: 'Stok Menipis',
            value: lowStockCount,
            icon: Icons.warning_amber_rounded,
            accentColor: BloomifyTheme.warningAmber,
          ),
          const SizedBox(height: 10),
          SummaryStatCard(
            label: 'Produk Katalog Aktif',
            value: catalogCount,
            icon: Icons.spa_outlined,
            accentColor: BloomifyTheme.sageGreen,
          ),
          const SizedBox(height: 10),
          SummaryStatCard(
            label: 'Pesanan Aktif',
            value: activeOrderCount,
            icon: Icons.receipt_long_outlined,
            accentColor: BloomifyTheme.dustyRose,
          ),
          const SizedBox(height: 24),
          const Text(
            'Menu Pengelolaan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: BloomifyTheme.darkCharcoal,
            ),
          ),
          const SizedBox(height: 12),
          _NavTile(
            title: 'Inventori Bunga',
            subtitle:
                'Kelola jenis bunga, harga tangkai, dan stok masuk/keluar',
            icon: Icons.inventory_2_outlined,
            onTap: () => context.go('/inventory'),
          ),
          const SizedBox(height: 10),
          _NavTile(
            title: 'Katalog Rangkaian',
            subtitle: 'Kelola buket, bunga meja, papan ucapan, dan komposisi',
            icon: Icons.storefront_outlined,
            onTap: () => context.go('/catalog'),
          ),
          const SizedBox(height: 10),
          _NavTile(
            title: 'Pesanan',
            subtitle: 'Kelola pesanan masuk, pemrosesan stok, dan pengiriman',
            icon: Icons.receipt_long_outlined,
            onTap: () => context.go('/orders'),
          ),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: BloomifyTheme.dustyRose.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: BloomifyTheme.dustyRose),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: BloomifyTheme.darkCharcoal,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
            fontSize: 12,
            color: BloomifyTheme.mutedCharcoal,
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
