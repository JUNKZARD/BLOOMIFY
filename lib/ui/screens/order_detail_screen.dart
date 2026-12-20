import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/business_rule_exception.dart';
import '../../models/order_status.dart';
import '../../providers/flower_providers.dart';
import '../../providers/order_providers.dart';
import '../../providers/report_providers.dart';
import '../theme/bloomify_theme.dart';
import '../widgets/formatters.dart';
import '../widgets/order_status_badge.dart';
import '../widgets/state_views.dart';

class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final int orderId;

  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  bool _isProcessingAction = false;

  void _invalidateAfterOrderChange() {
    ref.invalidate(orderListProvider);
    ref.invalidate(orderDetailProvider(widget.orderId));
    ref.invalidate(flowerListProvider);
    ref.invalidate(flowerStockProvider);
    ref.invalidate(dashboardSummaryProvider);
    ref.invalidate(salesReportProvider);
  }

  Future<void> _handleProcessOrder() async {
    setState(() => _isProcessingAction = true);
    try {
      final service = await ref.read(orderServiceProvider.future);
      final result = await service.processOrder(widget.orderId);
      _invalidateAfterOrderChange();

      if (!mounted) return;
      if (result.processed) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(result.message)));
      } else {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Pesanan Ditolak'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(result.message),
                const SizedBox(height: 10),
                for (final shortage in result.shortages)
                  Text(
                    '• ${shortage.flowerName}: kurang ${shortage.shortageStems} tangkai (tersedia ${shortage.availableStems})',
                    style: const TextStyle(fontSize: 13),
                  ),
              ],
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Tutup'),
              ),
            ],
          ),
        );
      }
    } on BusinessRuleException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _isProcessingAction = false);
    }
  }

  Future<void> _runStatusAction(
    Future<void> Function() action,
    String successMessage,
  ) async {
    setState(() => _isProcessingAction = true);
    try {
      await action();
      _invalidateAfterOrderChange();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(successMessage)));
      }
    } on BusinessRuleException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _isProcessingAction = false);
    }
  }

  Future<void> _confirmCancelOrder(OrderStatus currentStatus) async {
    final willRestoreStock = currentStatus.hasDeductedStock;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Batalkan Pesanan'),
        content: Text(
          willRestoreStock
              ? 'Pesanan ini sudah mengurangi stok. Membatalkan pesanan akan mengembalikan stok bunga ke inventori. Lanjutkan?'
              : 'Batalkan pesanan ini?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final service = await ref.read(orderServiceProvider.future);
    await _runStatusAction(
      () => service.cancelOrder(widget.orderId, reason: 'Dibatalkan admin'),
      'Pesanan berhasil dibatalkan.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(orderDetailProvider(widget.orderId));

    return Scaffold(
      appBar: AppBar(title: Text('Detail Pesanan #${widget.orderId}')),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorStateView(
          message: 'Gagal memuat detail pesanan: $error',
          onRetry: () => ref.invalidate(orderDetailProvider(widget.orderId)),
        ),
        data: (detail) {
          if (detail == null) {
            return const EmptyStateView(
              icon: Icons.receipt_long_outlined,
              title: 'Pesanan Tidak Ditemukan',
              message: 'Data pesanan yang diminta tidak tersedia.',
            );
          }

          final order = detail.order;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          OrderStatusBadge(status: order.status),
                          const SizedBox(width: 8),
                          DeliveryStatusBadge(status: order.deliveryStatus),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        order.customerName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: BloomifyTheme.darkCharcoal,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        order.customerPhone,
                        style: const TextStyle(
                          color: BloomifyTheme.mutedCharcoal,
                        ),
                      ),
                      const Divider(height: 24),
                      Text(
                        'Jadwal Kirim: ${formatDateTime(order.deliveryAt)}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Alamat: ${order.deliveryAddress} (${order.deliveryDistanceKm.toStringAsFixed(1)} km)',
                      ),
                      if (order.greetingCard.trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: BloomifyTheme.warmCream,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: BloomifyTheme.softBorder),
                          ),
                          child: Text('Kartu Ucapan: "${order.greetingCard}"'),
                        ),
                      ],
                      if ((order.rejectionReason ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Catatan: ${order.rejectionReason}',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Rincian Item',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      for (final itemDetail in detail.items) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${itemDetail.item.quantity}x ${itemDetail.item.nameSnapshot} (${itemDetail.item.arrangementType.displayName})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Text(formatRupiah(itemDetail.item.lineTotal)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: itemDetail.flowers
                              .map(
                                (f) => Chip(
                                  label: Text(
                                    '${f.stemsRequired} ${f.flowerNameSnapshot}',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                              )
                              .toList(growable: false),
                        ),
                        const Divider(height: 18),
                      ],
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Subtotal'),
                          Text(formatRupiah(order.subtotal)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Ongkir'),
                          Text(formatRupiah(order.shippingFee)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            formatRupiah(order.total),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: BloomifyTheme.dustyRose,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (order.status == OrderStatus.pending) ...[
                FilledButton.icon(
                  key: const Key('process_order_button'),
                  onPressed: _isProcessingAction ? null : _handleProcessOrder,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Proses Pesanan & Potong Stok'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('cancel_order_button'),
                  onPressed: _isProcessingAction
                      ? null
                      : () => _confirmCancelOrder(order.status),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Batalkan Pesanan'),
                ),
              ] else if (order.status == OrderStatus.processing) ...[
                FilledButton.icon(
                  key: const Key('mark_ready_button'),
                  onPressed: _isProcessingAction
                      ? null
                      : () async {
                          final service = await ref.read(
                            orderServiceProvider.future,
                          );
                          await _runStatusAction(
                            () => service.markReady(widget.orderId),
                            'Pesanan ditandai siap.',
                          );
                        },
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Tandai Siap'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('cancel_order_button'),
                  onPressed: _isProcessingAction
                      ? null
                      : () => _confirmCancelOrder(order.status),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Batalkan Pesanan (Retur Stok)'),
                ),
              ] else if (order.status == OrderStatus.ready &&
                  order.deliveryStatus == DeliveryStatus.waiting) ...[
                FilledButton.icon(
                  key: const Key('start_delivery_button'),
                  onPressed: _isProcessingAction
                      ? null
                      : () async {
                          final service = await ref.read(
                            orderServiceProvider.future,
                          );
                          await _runStatusAction(
                            () => service.startDelivery(widget.orderId),
                            'Pengiriman dimulai.',
                          );
                        },
                  icon: const Icon(Icons.local_shipping_outlined),
                  label: const Text('Mulai Pengiriman'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('cancel_order_button'),
                  onPressed: _isProcessingAction
                      ? null
                      : () => _confirmCancelOrder(order.status),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Batalkan Pesanan (Retur Stok)'),
                ),
              ] else if (order.status == OrderStatus.ready &&
                  order.deliveryStatus == DeliveryStatus.onDelivery) ...[
                FilledButton.icon(
                  key: const Key('mark_delivered_button'),
                  onPressed: _isProcessingAction
                      ? null
                      : () async {
                          final service = await ref.read(
                            orderServiceProvider.future,
                          );
                          await _runStatusAction(
                            () => service.markDelivered(widget.orderId),
                            'Pesanan selesai dikirim.',
                          );
                        },
                  icon: const Icon(Icons.done_all_rounded),
                  label: const Text('Selesai Dikirim'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
