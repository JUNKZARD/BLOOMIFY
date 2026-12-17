import 'package:flutter/material.dart';

import '../../models/flower.dart';
import '../theme/bloomify_theme.dart';
import 'formatters.dart';

class FlowerCard extends StatelessWidget {
  const FlowerCard({
    super.key,
    required this.flower,
    required this.onAddStock,
    required this.onReduceStock,
    required this.onEdit,
    required this.onArchive,
  });

  final Flower flower;
  final VoidCallback onAddStock;
  final VoidCallback onReduceStock;
  final VoidCallback onEdit;
  final VoidCallback onArchive;

  @override
  Widget build(BuildContext context) {
    final isLowStock = flower.stockStems <= flower.lowStockThreshold;

    return Card(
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
                        flower.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: BloomifyTheme.darkCharcoal,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${formatRupiah(flower.pricePerStem)} / ${flower.unit}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: BloomifyTheme.mutedCharcoal,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isLowStock)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: BloomifyTheme.warningAmber.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Stok Menipis',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: BloomifyTheme.warningAmber,
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: BloomifyTheme.sageGreen.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Stok Aman',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: BloomifyTheme.sageGreen,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Stok: ${flower.stockStems} ${flower.unit}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: BloomifyTheme.darkCharcoal,
                    ),
                  ),
                ),
                IconButton.outlined(
                  tooltip: 'Kurangi stok',
                  onPressed: onReduceStock,
                  icon: const Icon(Icons.remove, size: 18),
                ),
                const SizedBox(width: 6),
                IconButton.outlined(
                  tooltip: 'Tambah stok',
                  onPressed: onAddStock,
                  icon: const Icon(Icons.add, size: 18),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Edit bunga',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                ),
                IconButton(
                  tooltip: 'Arsipkan bunga',
                  onPressed: onArchive,
                  icon: const Icon(Icons.archive_outlined, size: 20),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
