import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/business_rule_exception.dart';
import '../../models/important_date.dart';
import '../../providers/important_date_providers.dart';
import '../../services/reminder_logic.dart';
import '../theme/bloomify_theme.dart';
import '../widgets/formatters.dart';
import '../widgets/important_date_form_dialog.dart';
import '../widgets/state_views.dart';
import '../widgets/summary_stat_card.dart';

class ImportantDatesScreen extends ConsumerStatefulWidget {
  const ImportantDatesScreen({super.key, this.initialNow});

  /// Opsional untuk pengujian agar perhitungan reminder deterministik.
  final DateTime? initialNow;

  @override
  ConsumerState<ImportantDatesScreen> createState() =>
      _ImportantDatesScreenState();
}

class _ImportantDatesScreenState extends ConsumerState<ImportantDatesScreen> {
  final _searchController = TextEditingController();
  late final DateTime _referenceNow;
  String _searchQuery = '';
  ImportantDateType? _selectedType;

  @override
  void initState() {
    super.initState();
    _referenceNow = widget.initialNow ?? DateTime.now();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _invalidateImportantDateProviders([int? importantDateId]) {
    ref.invalidate(importantDateListProvider);
    if (importantDateId != null) {
      ref.invalidate(importantDateDetailProvider(importantDateId));
    }
  }

  Future<void> _openCreateDialog() async {
    final service = await ref.read(importantDateServiceProvider.future);
    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ImportantDateFormDialog(
        now: _referenceNow,
        onSubmit: (result) async {
          await service.createImportantDate(
            customerId: result.customerId,
            eventType: result.eventType,
            title: result.title,
            date: result.date,
            note: result.note,
            isRecurringYearly: result.isRecurringYearly,
          );
        },
      ),
    );
    if (saved == true) {
      _invalidateImportantDateProviders();
    }
  }

  Future<void> _openEditDialog(ImportantDate importantDate) async {
    final id = importantDate.id;
    if (id == null) return;
    final service = await ref.read(importantDateServiceProvider.future);
    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ImportantDateFormDialog(
        initialImportantDate: importantDate,
        now: _referenceNow,
        onSubmit: (result) async {
          await service.updateImportantDate(
            id: id,
            customerId: result.customerId,
            eventType: result.eventType,
            title: result.title,
            date: result.date,
            note: result.note,
            isRecurringYearly: result.isRecurringYearly,
          );
        },
      ),
    );
    if (saved == true) {
      _invalidateImportantDateProviders(id);
    }
  }

  Future<void> _confirmArchive(ImportantDate importantDate) async {
    final id = importantDate.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Arsipkan Pengingat'),
        content: Text(
          'Arsipkan pengingat "${importantDate.title}" untuk ${importantDate.customerName ?? 'pelanggan'}? Pengingat tidak akan muncul di daftar aktif.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Arsipkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final service = await ref.read(importantDateServiceProvider.future);
      await service.archiveImportantDate(id);
      _invalidateImportantDateProviders(id);
    } on BusinessRuleException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengarsipkan pengingat: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final importantDatesAsync = ref.watch(importantDateListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Important Dates'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang pengingat',
            onPressed: () => ref.invalidate(importantDateListProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_important_date_fab'),
        onPressed: _openCreateDialog,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Pengingat'),
      ),
      body: importantDatesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorStateView(
          message: 'Gagal memuat pengingat tanggal penting: $error',
          onRetry: () => ref.invalidate(importantDateListProvider),
        ),
        data: (dates) {
          if (dates.isEmpty) {
            return EmptyStateView(
              icon: Icons.event_note_outlined,
              title: 'Belum Ada Pengingat',
              message:
                  'Tambahkan tanggal penting pelanggan seperti ulang tahun atau anniversary agar tidak terlewat.',
              actionLabel: 'Tambah Pengingat',
              onAction: _openCreateDialog,
            );
          }

          final allUpcoming = ReminderLogic.getUpcomingDates(
            dates,
            referenceDate: _referenceNow,
          );
          final todayCount = allUpcoming
              .where((item) => item.daysUntil == 0)
              .length;
          final sevenDayCount = allUpcoming
              .where((item) => item.daysUntil >= 0 && item.daysUntil <= 7)
              .length;

          final filteredUpcoming = ReminderLogic.getUpcomingDates(
            dates,
            referenceDate: _referenceNow,
            eventType: _selectedType,
          );
          final query = _searchQuery.trim().toLowerCase();
          final visible = query.isEmpty
              ? filteredUpcoming
              : filteredUpcoming
                    .where(
                      (item) => (item.importantDate.customerName ?? '')
                          .toLowerCase()
                          .contains(query),
                    )
                    .toList(growable: false);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SummaryStatCard(
                            label: 'Event Hari Ini',
                            value: '$todayCount',
                            subtitle: 'Pengingat hari ini',
                            icon: Icons.today_rounded,
                            accentColor: BloomifyTheme.dustyRose,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SummaryStatCard(
                            label: 'Event 7 Hari Mendatang',
                            value: '$sevenDayCount',
                            subtitle: 'Termasuk hari ini',
                            icon: Icons.event_available_outlined,
                            accentColor: BloomifyTheme.sageGreen,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      key: const Key('important_date_search_field'),
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Cari nama pelanggan...',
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
                            key: const Key('important_date_filter_all'),
                            label: const Text('Semua'),
                            selected: _selectedType == null,
                            onSelected: (_) =>
                                setState(() => _selectedType = null),
                          ),
                          const SizedBox(width: 8),
                          for (final type in ImportantDateType.values) ...[
                            FilterChip(
                              key: Key('important_date_filter_${type.dbValue}'),
                              label: Text(type.displayName),
                              selected: _selectedType == type,
                              onSelected: (_) =>
                                  setState(() => _selectedType = type),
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
                child: visible.isEmpty
                    ? const EmptyStateView(
                        icon: Icons.search_off_rounded,
                        title: 'Pengingat Tidak Ditemukan',
                        message:
                            'Tidak ada pengingat yang cocok dengan filter atau pencarian.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, index) {
                          final item = visible[index];
                          final date = item.importantDate;
                          return _ImportantDateCard(
                            item: item,
                            onEdit: () => _openEditDialog(date),
                            onArchive: () => _confirmArchive(date),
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

class _ImportantDateCard extends StatelessWidget {
  const _ImportantDateCard({
    required this.item,
    required this.onEdit,
    required this.onArchive,
  });

  final UpcomingImportantDate item;
  final VoidCallback onEdit;
  final VoidCallback onArchive;

  Color _typeColor(ImportantDateType type) => switch (type) {
    ImportantDateType.birthday => BloomifyTheme.dustyRose,
    ImportantDateType.anniversary => BloomifyTheme.sageGreen,
    ImportantDateType.custom => BloomifyTheme.warningAmber,
  };

  IconData _typeIcon(ImportantDateType type) => switch (type) {
    ImportantDateType.birthday => Icons.cake_outlined,
    ImportantDateType.anniversary => Icons.favorite_border,
    ImportantDateType.custom => Icons.event_outlined,
  };

  String _daysLabel(int days) => switch (days) {
    0 => 'Hari ini',
    1 => 'Besok',
    _ when days > 1 => '$days hari lagi',
    _ => 'Sudah lewat',
  };

  @override
  Widget build(BuildContext context) {
    final date = item.importantDate;
    final typeColor = _typeColor(date.eventType);
    final isToday = item.isToday;

    return Card(
      key: Key('important_date_card_${date.id}'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: typeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _typeIcon(date.eventType),
                    color: typeColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        date.customerName ?? 'Pelanggan #${date.customerId}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: BloomifyTheme.darkCharcoal,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: typeColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              date.eventType.displayName,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: typeColor,
                              ),
                            ),
                          ),
                          if (date.isRecurringYearly)
                            const Text(
                              'Tahunan',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: BloomifyTheme.mutedCharcoal,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        date.title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: BloomifyTheme.darkCharcoal,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.calendar_today_outlined,
                                size: 14,
                                color: BloomifyTheme.mutedCharcoal,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                formatDate(item.occurrenceDate),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: BloomifyTheme.mutedCharcoal,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isToday
                                  ? BloomifyTheme.dustyRose.withValues(
                                      alpha: 0.14,
                                    )
                                  : BloomifyTheme.softBorder.withValues(
                                      alpha: 0.6,
                                    ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _daysLabel(item.daysUntil),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isToday
                                    ? BloomifyTheme.dustyRose
                                    : BloomifyTheme.darkCharcoal,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (date.note != null &&
                          date.note!.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.notes_rounded,
                              size: 15,
                              color: BloomifyTheme.mutedCharcoal,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                date.note!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: BloomifyTheme.mutedCharcoal,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  key: Key('edit_important_date_${date.id}'),
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Edit'),
                ),
                TextButton.icon(
                  key: Key('archive_important_date_${date.id}'),
                  onPressed: onArchive,
                  icon: const Icon(Icons.archive_outlined, size: 18),
                  label: const Text('Arsipkan'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
