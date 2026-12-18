import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/important_date.dart';
import '../../models/order_status.dart';
import '../../providers/catalog_providers.dart';
import '../../providers/flower_providers.dart';
import '../../providers/important_date_providers.dart';
import '../../providers/order_providers.dart';
import '../../services/reminder_logic.dart';
import '../theme/bloomify_theme.dart';
import '../widgets/formatters.dart';
import '../widgets/summary_stat_card.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key, this.now});

  /// Opsional untuk pengujian agar reminder relatif terhadap waktu tetap.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flowersAsync = ref.watch(flowerListProvider);
    final arrangementsAsync = ref.watch(arrangementListProvider);
    final ordersAsync = ref.watch(orderListProvider);
    final importantDatesAsync = ref.watch(importantDateListProvider);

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
          const SizedBox(height: 10),
          _NavTile(
            title: 'Important Dates',
            subtitle:
                'Kelola pengingat ulang tahun, anniversary, dan acara pelanggan',
            icon: Icons.notifications_active_outlined,
            onTap: () => context.go('/important-dates'),
          ),
          const SizedBox(height: 24),
          const Text(
            'Pengingat Tanggal Penting',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: BloomifyTheme.darkCharcoal,
            ),
          ),
          const SizedBox(height: 12),
          _DashboardImportantDates(
            datesAsync: importantDatesAsync,
            now: now ?? DateTime.now(),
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

class _DashboardImportantDates extends StatelessWidget {
  const _DashboardImportantDates({required this.datesAsync, required this.now});

  final AsyncValue<List<ImportantDate>> datesAsync;
  final DateTime now;

  String _daysLabel(int days) => switch (days) {
    0 => 'Hari ini',
    1 => 'Besok',
    _ => '$days hari lagi',
  };

  IconData _typeIcon(ImportantDateType type) => switch (type) {
    ImportantDateType.birthday => Icons.cake_outlined,
    ImportantDateType.anniversary => Icons.favorite_border,
    ImportantDateType.custom => Icons.event_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: datesAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => const Text(
            'Gagal memuat pengingat tanggal penting.',
            style: TextStyle(fontSize: 13, color: BloomifyTheme.mutedCharcoal),
          ),
          data: (dates) {
            final upcoming = ReminderLogic.getUpcomingDates(
              dates,
              referenceDate: now,
            );
            final todayEvents = upcoming
                .where((item) => item.daysUntil == 0)
                .length;
            final nearest = upcoming.take(3).toList(growable: false);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.notifications_active_outlined,
                      size: 18,
                      color: BloomifyTheme.dustyRose,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      todayEvents == 0
                          ? 'Tidak ada event hari ini'
                          : '$todayEvents event hari ini',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: BloomifyTheme.darkCharcoal,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (nearest.isEmpty)
                  const Text(
                    'Belum ada pengingat tanggal penting. Tambahkan ulang tahun atau anniversary pelanggan.',
                    style: TextStyle(
                      fontSize: 12,
                      color: BloomifyTheme.mutedCharcoal,
                    ),
                  )
                else
                  for (final item in nearest) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: BloomifyTheme.dustyRose.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            _typeIcon(item.importantDate.eventType),
                            size: 17,
                            color: BloomifyTheme.dustyRose,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${item.importantDate.customerName ?? 'Pelanggan #${item.importantDate.customerId}'} • ${item.importantDate.title}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: BloomifyTheme.darkCharcoal,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${formatDate(item.occurrenceDate)} • ${_daysLabel(item.daysUntil)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: BloomifyTheme.mutedCharcoal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    key: const Key('dashboard_important_dates_button'),
                    onPressed: () => context.go('/important-dates'),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: const Text('Lihat Important Dates'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
