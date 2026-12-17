import 'package:flutter/material.dart';

import '../../models/order_status.dart';
import '../theme/bloomify_theme.dart';

String orderStatusLabel(OrderStatus status) => switch (status) {
  OrderStatus.pending => 'Menunggu',
  OrderStatus.processing => 'Diproses',
  OrderStatus.ready => 'Siap',
  OrderStatus.completed => 'Selesai',
  OrderStatus.rejected => 'Ditolak',
  OrderStatus.cancelled => 'Dibatalkan',
};

String deliveryStatusLabel(DeliveryStatus status) => switch (status) {
  DeliveryStatus.waiting => 'Menunggu Kirim',
  DeliveryStatus.onDelivery => 'Dalam Pengiriman',
  DeliveryStatus.delivered => 'Terkirim',
};

class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      OrderStatus.pending => BloomifyTheme.warningAmber,
      OrderStatus.processing => BloomifyTheme.dustyRose,
      OrderStatus.ready => BloomifyTheme.sageGreen,
      OrderStatus.completed => BloomifyTheme.sageGreen,
      OrderStatus.rejected => Theme.of(context).colorScheme.error,
      OrderStatus.cancelled => BloomifyTheme.mutedCharcoal,
    };

    return _StatusPill(label: orderStatusLabel(status), color: color);
  }
}

class DeliveryStatusBadge extends StatelessWidget {
  const DeliveryStatusBadge({super.key, required this.status});

  final DeliveryStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      DeliveryStatus.waiting => BloomifyTheme.mutedCharcoal,
      DeliveryStatus.onDelivery => BloomifyTheme.dustyRose,
      DeliveryStatus.delivered => BloomifyTheme.sageGreen,
    };

    return _StatusPill(label: deliveryStatusLabel(status), color: color);
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
