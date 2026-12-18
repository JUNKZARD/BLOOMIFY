import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/sales_report.dart';
import '../../providers/report_providers.dart';
import '../theme/bloomify_theme.dart';
import '../widgets/formatters.dart';
import '../widgets/responsive_grid.dart';
import '../widgets/state_views.dart';
import '../widgets/summary_stat_card.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key, this.initialNow});

  /// Opsional untuk pengujian agar rentang periode deterministik.
  final DateTime? initialNow;

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  late ReportPeriod _period;
  late DateRange _range;

  DateTime get _now => widget.initialNow ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _period = ReportPeriod.today;
    _range = DateRange.forPeriod(ReportPeriod.today, now: _now);
  }

  Future<void> _onPeriodSelected(ReportPeriod period) async {
    if (period == ReportPeriod.custom) {
      await _pickCustomRange();
      return;
    }
    setState(() {
      _period = period;
      _range = DateRange.forPeriod(period, now: _now);
    });
  }

  Future<void> _pickCustomRange() async {
    final today = DateRange.startOfDay(_now);
    final firstDate = DateTime(2020, 1, 1);
    var initialStart = DateRange.startOfDay(_range.start);
    var initialEnd = _range.endInclusive;
    if (initialStart.isBefore(firstDate)) initialStart = firstDate;
    if (initialEnd.isAfter(today)) initialEnd = today;
    if (initialEnd.isBefore(initialStart)) initialEnd = initialStart;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: today,
      initialDateRange: DateTimeRange(start: initialStart, end: initialEnd),
      helpText: 'Pilih rentang tanggal laporan',
      saveText: 'Terapkan',
      cancelText: 'Batal',
      confirmText: 'Terapkan',
    );
    if (picked == null || !mounted) return;

    setState(() {
      _period = ReportPeriod.custom;
      _range = DateRange.forPeriod(
        ReportPeriod.custom,
        now: _now,
        customStart: picked.start,
        customEnd: picked.end,
      );
    });
  }

  String _rangeLabel(DateRange range) {
    final start = range.start;
    final end = range.endInclusive;
    final isSameDay =
        start.year == end.year &&
        start.month == end.month &&
        start.day == end.day;
    if (isSameDay) return 'Periode: ${formatDate(start)}';
    return 'Periode: ${formatDate(start)} – ${formatDate(end)}';
  }

  @override
  Widget build(BuildContext context) {
    final reportAsync = ref.watch(salesReportProvider(_range));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Penjualan'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang laporan',
            onPressed: () => ref.invalidate(salesReportProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final period in ReportPeriod.values) ...[
                        FilterChip(
                          key: Key('report_period_${period.name}'),
                          label: Text(period.label),
                          selected: _period == period,
                          onSelected: (_) => _onPeriodSelected(period),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.date_range_outlined,
                      size: 16,
                      color: BloomifyTheme.mutedCharcoal,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _rangeLabel(_range),
                        key: const Key('report_range_label'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: BloomifyTheme.mutedCharcoal,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: reportAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => ErrorStateView(
                message: 'Gagal memuat laporan penjualan: $error',
                onRetry: () => ref.invalidate(salesReportProvider(_range)),
              ),
              data: (report) {
                if (!report.hasSales) {
                  return const EmptyStateView(
                    icon: Icons.bar_chart_rounded,
                    title: 'Belum Ada Penjualan',
                    message:
                        'Tidak ada pesanan selesai pada periode ini. Coba pilih periode lain.',
                  );
                }
                return _ReportContent(report: report);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportContent extends StatelessWidget {
  const _ReportContent({required this.report});

  final SalesReport report;

  @override
  Widget build(BuildContext context) {
    final summary = report.summary;
    final topByQuantity = report.productsByQuantity
        .take(5)
        .toList(growable: false);
    final topByRevenue = report.productsByRevenue
        .take(5)
        .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        ResponsiveGrid(
          minItemWidth: 200,
          maxColumns: 3,
          children: [
            SummaryStatCard(
              label: 'Total Pendapatan',
              value: formatRupiah(summary.totalRevenue),
              subtitle: 'Termasuk ongkir',
              icon: Icons.payments_outlined,
              accentColor: BloomifyTheme.dustyRose,
            ),
            SummaryStatCard(
              label: 'Transaksi Berhasil',
              value: '${summary.transactionCount}',
              subtitle: 'Pesanan selesai',
              icon: Icons.receipt_long_outlined,
              accentColor: BloomifyTheme.sageGreen,
            ),
            SummaryStatCard(
              label: 'Rata-rata Transaksi',
              value: formatRupiah(summary.averageTransactionValue),
              subtitle: 'Per pesanan selesai',
              icon: Icons.analytics_outlined,
              accentColor: BloomifyTheme.warningAmber,
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SalesChartCard(points: report.dailySales),
        const SizedBox(height: 12),
        _ProductRankingCard(
          title: 'Produk Terlaris',
          subtitle: 'Berdasarkan jumlah terjual',
          icon: Icons.local_fire_department_outlined,
          products: topByQuantity,
          metricBuilder: (product) => '${product.quantitySold} terjual',
          secondaryBuilder: (product) => formatRupiah(product.revenue),
          metricColor: BloomifyTheme.dustyRose,
        ),
        const SizedBox(height: 12),
        _ProductRankingCard(
          title: 'Pendapatan Produk Tertinggi',
          subtitle: 'Berdasarkan total pendapatan produk',
          icon: Icons.emoji_events_outlined,
          products: topByRevenue,
          metricBuilder: (product) => formatRupiah(product.revenue),
          secondaryBuilder: (product) => '${product.quantitySold} terjual',
          metricColor: BloomifyTheme.sageGreen,
        ),
      ],
    );
  }
}

class _SalesChartCard extends StatelessWidget {
  const _SalesChartCard({required this.points});

  final List<DailySalesPoint> points;

  String _compactRupiah(double value) {
    final amount = value.round();
    if (amount >= 1000000) {
      final jt = amount / 1000000;
      final label = jt == jt.roundToDouble()
          ? jt.round().toString()
          : jt.toStringAsFixed(1);
      return '${label}jt';
    }
    if (amount >= 1000) {
      final rb = amount / 1000;
      final label = rb == rb.roundToDouble()
          ? rb.round().toString()
          : rb.toStringAsFixed(1);
      return '${label}rb';
    }
    return '$amount';
  }

  String _shortDate(DateTime date) => '${date.day}/${date.month}';

  BarChartData _chartData(double maxY) {
    final labelStep = points.length <= 7 ? 1 : (points.length / 7).ceil();
    final barWidth = points.length <= 7
        ? 18.0
        : (points.length <= 15 ? 12.0 : 8.0);

    return BarChartData(
      minY: 0,
      maxY: maxY,
      alignment: BarChartAlignment.spaceEvenly,
      groupsSpace: 12,
      gridData: FlGridData(
        show: true,
        drawVerticalLine: false,
        getDrawingHorizontalLine: (value) =>
            const FlLine(color: BloomifyTheme.softBorder, strokeWidth: 1),
      ),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        show: true,
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 46,
            getTitlesWidget: (value, meta) => SideTitleWidget(
              meta: meta,
              space: 6,
              child: Text(
                _compactRupiah(value),
                style: const TextStyle(
                  fontSize: 10,
                  color: BloomifyTheme.mutedCharcoal,
                ),
              ),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 26,
            interval: 1,
            getTitlesWidget: (value, meta) {
              final index = value.round();
              if (index < 0 || index >= points.length) {
                return const SizedBox.shrink();
              }
              final isLast = index == points.length - 1;
              if (index % labelStep != 0 && !isLast) {
                return const SizedBox.shrink();
              }
              return SideTitleWidget(
                meta: meta,
                space: 6,
                child: Text(
                  _shortDate(points[index].date),
                  style: const TextStyle(
                    fontSize: 10,
                    color: BloomifyTheme.mutedCharcoal,
                  ),
                ),
              );
            },
          ),
        ),
      ),
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          getTooltipColor: (group) => BloomifyTheme.darkCharcoal,
          fitInsideHorizontally: true,
          fitInsideVertically: true,
          getTooltipItem: (group, groupIndex, rod, rodIndex) {
            final point = points[group.x];
            return BarTooltipItem(
              '${_shortDate(point.date)}\n${formatRupiah(point.revenue)}',
              const TextStyle(
                color: BloomifyTheme.pureWhite,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            );
          },
        ),
      ),
      barGroups: [
        for (var i = 0; i < points.length; i++)
          BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: points[i].revenue.toDouble(),
                width: barWidth,
                color: BloomifyTheme.dustyRose,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(6),
                ),
              ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxRevenue = points.fold<int>(
      0,
      (currentMax, point) => math.max(currentMax, point.revenue),
    );
    final maxY = maxRevenue <= 0 ? 1.0 : maxRevenue * 1.2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Grafik Penjualan',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: BloomifyTheme.darkCharcoal,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Pendapatan harian dari pesanan selesai',
              style: TextStyle(
                fontSize: 12,
                color: BloomifyTheme.mutedCharcoal,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 220,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final chartWidth = math.max(
                    constraints.maxWidth,
                    points.length * 36.0,
                  );
                  final chart = SizedBox(
                    width: chartWidth,
                    height: constraints.maxHeight,
                    child: BarChart(_chartData(maxY)),
                  );
                  if (chartWidth <= constraints.maxWidth) return chart;
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: chart,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductRankingCard extends StatelessWidget {
  const _ProductRankingCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.products,
    required this.metricBuilder,
    required this.secondaryBuilder,
    required this.metricColor,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<ProductSales> products;
  final String Function(ProductSales product) metricBuilder;
  final String Function(ProductSales product) secondaryBuilder;
  final Color metricColor;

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
                Icon(icon, size: 20, color: metricColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: BloomifyTheme.darkCharcoal,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: BloomifyTheme.mutedCharcoal,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (products.isEmpty)
              const Text(
                'Belum ada data produk untuk periode ini.',
                style: TextStyle(
                  fontSize: 13,
                  color: BloomifyTheme.mutedCharcoal,
                ),
              )
            else
              for (var i = 0; i < products.length; i++) ...[
                if (i > 0) const Divider(height: 18),
                Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: metricColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: metricColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            products[i].productName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: BloomifyTheme.darkCharcoal,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            secondaryBuilder(products[i]),
                            style: const TextStyle(
                              fontSize: 12,
                              color: BloomifyTheme.mutedCharcoal,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      metricBuilder(products[i]),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: metricColor,
                      ),
                    ),
                  ],
                ),
              ],
          ],
        ),
      ),
    );
  }
}
