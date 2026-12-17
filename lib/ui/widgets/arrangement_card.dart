import 'package:flutter/material.dart';

import '../../models/arrangement_composition.dart';
import '../theme/bloomify_theme.dart';
import 'formatters.dart';

class ArrangementCard extends StatelessWidget {
  const ArrangementCard({
    super.key,
    required this.detail,
    required this.onEdit,
    required this.onArchive,
  });

  final ArrangementDetail detail;
  final VoidCallback onEdit;
  final VoidCallback onArchive;

  @override
  Widget build(BuildContext context) {
    final arrangement = detail.arrangement;
    final totalStems = detail.composition.fold<int>(
      0,
      (sum, item) => sum + item.stemsPerUnit,
    );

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
                        arrangement.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: BloomifyTheme.darkCharcoal,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formatRupiah(arrangement.price),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: BloomifyTheme.dustyRose,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _StatusBadge(isActive: arrangement.isActive),
                    const SizedBox(height: 6),
                    _CategoryBadge(label: arrangement.type.displayName),
                  ],
                ),
              ],
            ),
            if ((arrangement.description ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                arrangement.description!,
                style: const TextStyle(
                  fontSize: 13,
                  color: BloomifyTheme.mutedCharcoal,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'Komposisi ($totalStems tangkai)',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: BloomifyTheme.mutedCharcoal,
              ),
            ),
            const SizedBox(height: 6),
            if (detail.composition.isEmpty)
              const Text(
                'Belum ada komposisi bunga',
                style: TextStyle(
                  fontSize: 12,
                  color: BloomifyTheme.mutedCharcoal,
                ),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: detail.composition
                    .map(
                      (item) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: BloomifyTheme.warmCream,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: BloomifyTheme.softBorder),
                        ),
                        child: Text(
                          '${item.stemsPerUnit} ${item.flowerName}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: BloomifyTheme.darkCharcoal,
                          ),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit'),
                ),
                if (arrangement.isActive) ...[
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: onArchive,
                    icon: const Icon(Icons.archive_outlined, size: 18),
                    label: const Text('Arsipkan'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryBadge extends StatelessWidget {
  const _CategoryBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: BloomifyTheme.dustyRose.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: BloomifyTheme.dustyRose,
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final color = isActive
        ? BloomifyTheme.sageGreen
        : BloomifyTheme.mutedCharcoal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isActive ? 'Aktif' : 'Arsip',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
