import 'package:flutter/material.dart';

import '../../models/order.dart';
import '../theme/bloomify_theme.dart';
import 'formatters.dart';
import 'order_status_badge.dart';

class OrderCard extends StatelessWidget {
  const OrderCard({super.key, required this.order, required this.onTap});

  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '#${order.id ?? '-'} • ${order.customerName}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: BloomifyTheme.darkCharcoal,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          order.customerPhone,
                          style: const TextStyle(
                            fontSize: 13,
                            color: BloomifyTheme.mutedCharcoal,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      OrderStatusBadge(status: order.status),
                      const SizedBox(height: 6),
                      DeliveryStatusBadge(status: order.deliveryStatus),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.schedule,
                    size: 16,
                    color: BloomifyTheme.mutedCharcoal,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Kirim: ${formatDateTime(order.deliveryAt)}',
                      style: const TextStyle(
                        fontSize: 13,
                        color: BloomifyTheme.darkCharcoal,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 16,
                    color: BloomifyTheme.mutedCharcoal,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${order.deliveryAddress} (${order.deliveryDistanceKm.toStringAsFixed(1)} km)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: BloomifyTheme.mutedCharcoal,
                      ),
                    ),
                  ),
                ],
              ),
              if (order.greetingCard.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: BloomifyTheme.warmCream,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: BloomifyTheme.softBorder),
                  ),
                  child: Text(
                    '"${order.greetingCard}"',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: BloomifyTheme.darkCharcoal,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    formatRupiah(order.total),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: BloomifyTheme.dustyRose,
                    ),
                  ),
                  const Row(
                    children: [
                      Text(
                        'Detail',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: BloomifyTheme.dustyRose,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: BloomifyTheme.dustyRose,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
