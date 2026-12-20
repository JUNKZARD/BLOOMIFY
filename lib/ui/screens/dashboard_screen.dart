import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/dashboard_summary.dart';
import '../../models/flower.dart';
import '../../models/important_date.dart';
import '../../providers/important_date_providers.dart';
import '../../providers/report_providers.dart';
import '../../services/reminder_logic.dart';
import '../theme/bloomify_theme.dart';
import '../widgets/formatters.dart';
import '../widgets/order_card.dart';
import '../widgets/responsive_grid.dart';
import '../widgets/state_views.dart';
import '../widgets/summary_stat_card.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key, this.now});

  /// Opsional untuk pengujian agar reminder relatif terhadap waktu tetap.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(dashboardSummaryProvider);
    final importantDatesAsync = ref.watch(importantDateListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bloomify'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang ringkasan',
            onPressed: () => ref.invalidate(dashboardSummaryProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: summaryAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorStateView(
          message: 'Gagal memuat ringkasan dashboard: $error',
          onRetry: () => ref.invalidate(dashboardSummaryProvider),
        ),
        data: (summary) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _TodaySalesCard(summary: summary),
            const SizedBox(height: 16),
            const _SectionHeader(title: 'Menu Pengelolaan'),
            const SizedBox(height: 10),
            ResponsiveGrid(
              minItemWidth: 150,
              maxColumns: 4,
              children: [
                _QuickNavCard(
                  title: 'Inventori Bunga',
                  icon: Icons.inventory_2_outlined,
                  onTap: () => context.go('/inventory'),
                ),
                _QuickNavCard(
                  title: 'Katalog Rangkaian',
                  icon: Icons.storefront_outlined,
                  onTap: () => context.go('/catalog'),
                ),
                _QuickNavCard(
                  title: 'Pesanan',
                  icon: Icons.receipt_long_outlined,
                  onTap: () => context.go('/orders'),
                ),
                _QuickNavCard(
                  title: 'Laporan Penjualan',
                  icon: Icons.bar_chart_rounded,
                  onTap: () => context.go('/reports'),
                ),
                _QuickNavCard(
                  title: 'Important Dates',
                  icon: Icons.notifications_active_outlined,
                  onTap: () => context.go('/important-dates'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const _SectionHeader(title: 'Pengingat Tanggal Penting'),
            const SizedBox(height: 10),
            _DashboardImportantDates(
              datesAsync: importantDatesAsync,
              now: now ?? DateTime.now(),
            ),
            const SizedBox(height: 20),
            const _SectionHeader(title: 'Status Pesanan'),
            const SizedBox(height: 10),
            ResponsiveGrid(
              minItemWidth: 150,
              maxColumns: 4,
              children: [
                SummaryStatCard(
                  label: 'Transaksi Selesai',
                  value: '${summary.todayCompletedCount}',
                  subtitle: 'Hari ini',
                  icon: Icons.task_alt_rounded,
                  accentColor: BloomifyTheme.sageGreen,
                ),
                SummaryStatCard(
                  label: 'Menunggu Proses',
                  value: '${summary.pendingCount}',
                  subtitle: 'Pesanan pending',
                  icon: Icons.hourglass_top_rounded,
                  accentColor: BloomifyTheme.warningAmber,
                ),
                SummaryStatCard(
                  label: 'Diproses',
                  value: '${summary.processingCount}',
                  subtitle: 'Sedang dirangkai',
                  icon: Icons.content_cut_rounded,
                  accentColor: BloomifyTheme.dustyRose,
                ),
                SummaryStatCard(
                  label: 'Dalam Pengiriman',
                  value: '${summary.inDeliveryCount}',
                  subtitle: 'Diantar ke pelanggan',
                  icon: Icons.local_shipping_outlined,
                  accentColor: BloomifyTheme.dustyRose,
                ),
              ],
            ),
            const SizedBox(height: 20),
            const _SectionHeader(title: 'Ringkasan Stok Bunga'),
            const SizedBox(height: 10),
            ResponsiveGrid(
              minItemWidth: 140,
              maxColumns: 3,
              children: [
                SummaryStatCard(
                  label: 'Total Stok Bunga',
                  value: '${summary.totalStockStems}',
                  subtitle: 'tangkai tersedia',
                  icon: Icons.inventory_2_outlined,
                  accentColor: BloomifyTheme.sageGreen,
                ),
                SummaryStatCard(
                  label: 'Jenis Bunga Aktif',
                  value: '${summary.activeFlowerCount}',
                  subtitle: 'jenis bunga',
                  icon: Icons.local_florist_outlined,
                  accentColor: BloomifyTheme.dustyRose,
                ),
                SummaryStatCard(
                  label: 'Stok Menipis',
                  value: '${summary.lowStockCount}',
                  subtitle: 'perlu segera restok',
                  icon: Icons.warning_amber_rounded,
                  accentColor: BloomifyTheme.warningAmber,
                ),
              ],
            ),
            const SizedBox(height: 20),
            const _SectionHeader(title: 'Daftar Stok Menipis'),
            const SizedBox(height: 10),
            if (summary.lowStockFlowers.isEmpty)
              const _InfoCard(
                icon: Icons.check_circle_outline_rounded,
                message: 'Semua stok bunga berada di atas batas minimum.',
              )
            else ...[
              for (final flower in summary.lowStockFlowers.take(5)) ...[
                _LowStockTile(flower: flower),
                const SizedBox(height: 8),
              ],
              if (summary.lowStockFlowers.length > 5)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => context.go('/inventory'),
                    child: const Text('Lihat Semua di Inventori'),
                  ),
                ),
            ],
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const _SectionHeader(title: 'Pesanan Terbaru'),
                if (summary.recentOrders.isNotEmpty)
                  TextButton(
                    onPressed: () => context.go('/orders'),
                    child: const Text('Lihat Semua'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (summary.recentOrders.isEmpty)
              const _InfoCard(
                icon: Icons.receipt_long_outlined,
                message: 'Belum ada pesanan masuk.',
              )
            else
              for (final order in summary.recentOrders) ...[
                OrderCard(
                  order: order,
                  onTap: () {
                    if (order.id != null) {
                      context.push('/orders/${order.id}');
                    }
                  },
                ),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }
}

class _TodaySalesCard extends StatelessWidget {
  const _TodaySalesCard({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: BloomifyTheme.dustyRose.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.payments_outlined,
                    color: BloomifyTheme.dustyRose,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Penjualan Hari Ini',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: BloomifyTheme.mutedCharcoal,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Hanya pesanan berstatus selesai',
                        style: TextStyle(
                          fontSize: 11,
                          color: BloomifyTheme.mutedCharcoal,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              formatRupiah(summary.todayRevenue),
              key: const Key('dashboard_today_revenue'),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: BloomifyTheme.darkCharcoal,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${summary.todayCompletedCount} transaksi selesai hari ini',
              style: const TextStyle(
                fontSize: 12,
                color: BloomifyTheme.mutedCharcoal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: BloomifyTheme.darkCharcoal,
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: BloomifyTheme.sageGreen),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontSize: 13,
                  color: BloomifyTheme.mutedCharcoal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LowStockTile extends StatelessWidget {
  const _LowStockTile({required this.flower});

  final Flower flower;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.go('/inventory'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: BloomifyTheme.warningAmber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: BloomifyTheme.warningAmber,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      flower.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: BloomifyTheme.darkCharcoal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tersisa ${flower.stockStems} ${flower.unit} (minimum ${flower.lowStockThreshold})',
                      style: const TextStyle(
                        fontSize: 12,
                        color: BloomifyTheme.mutedCharcoal,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: BloomifyTheme.mutedCharcoal,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickNavCard extends StatelessWidget {
  const _QuickNavCard({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: BloomifyTheme.dustyRose.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: BloomifyTheme.dustyRose, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: BloomifyTheme.darkCharcoal,
                ),
              ),
            ],
          ),
        ),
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
                    Expanded(
                      child: Text(
                        todayEvents == 0
                            ? 'Tidak ada event hari ini'
                            : '$todayEvents event hari ini',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: BloomifyTheme.darkCharcoal,
                        ),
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
                    label: const Text('Lihat Pengingat'),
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
