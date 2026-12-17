import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/arrangement_composition.dart';
import '../../models/arrangement_type.dart';
import '../../models/business_rule_exception.dart';
import '../../models/flower.dart';
import '../../providers/flower_providers.dart';
import '../theme/bloomify_theme.dart';
import 'formatters.dart';

class ArrangementFormResult {
  const ArrangementFormResult({
    required this.name,
    required this.type,
    required this.price,
    this.description,
    required this.composition,
  });

  final String name;
  final ArrangementType type;
  final int price;
  final String? description;
  final List<ArrangementFlowerInput> composition;
}

class ArrangementFormDialog extends ConsumerStatefulWidget {
  const ArrangementFormDialog({
    super.key,
    this.initialDetail,
    required this.onSubmit,
  });

  final ArrangementDetail? initialDetail;
  final Future<void> Function(ArrangementFormResult result) onSubmit;

  @override
  ConsumerState<ArrangementFormDialog> createState() =>
      _ArrangementFormDialogState();
}

class _ArrangementFormDialogState extends ConsumerState<ArrangementFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _descriptionController;

  late ArrangementType _selectedType;
  final List<_EditableCompositionRow> _rows = [];
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.initialDetail != null;

  @override
  void initState() {
    super.initState();
    final arrangement = widget.initialDetail?.arrangement;
    _nameController = TextEditingController(text: arrangement?.name ?? '');
    _priceController = TextEditingController(
      text: arrangement?.price.toString() ?? '',
    );
    _descriptionController = TextEditingController(
      text: arrangement?.description ?? '',
    );
    _selectedType = arrangement?.type ?? ArrangementType.bouquet;

    for (final item
        in widget.initialDetail?.composition ??
            const <ArrangementFlowerItem>[]) {
      _rows.add(
        _EditableCompositionRow(
          flowerId: item.flowerId,
          stemsController: TextEditingController(
            text: item.stemsPerUnit.toString(),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    for (final row in _rows) {
      row.stemsController.dispose();
    }
    super.dispose();
  }

  void _addFlowerRow(List<Flower> activeFlowers) {
    final usedIds = _rows.map((r) => r.flowerId).toSet();
    final available = activeFlowers
        .where((f) => f.id != null && !usedIds.contains(f.id))
        .toList(growable: false);

    if (available.isEmpty) {
      setState(() {
        _errorMessage = 'Semua bunga aktif sudah ada di dalam komposisi.';
      });
      return;
    }

    setState(() {
      _errorMessage = null;
      _rows.add(
        _EditableCompositionRow(
          flowerId: available.first.id!,
          stemsController: TextEditingController(text: '1'),
        ),
      );
    });
  }

  void _removeFlowerRow(int index) {
    setState(() {
      final removed = _rows.removeAt(index);
      removed.stemsController.dispose();
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_rows.isEmpty) {
      setState(() {
        _errorMessage = 'Komposisi bunga wajib diisi minimal 1 jenis bunga.';
      });
      return;
    }

    final composition = <ArrangementFlowerInput>[];
    final seenIds = <int>{};
    for (final row in _rows) {
      if (!seenIds.add(row.flowerId)) {
        setState(() {
          _errorMessage = 'Terdapat jenis bunga duplikat pada komposisi.';
        });
        return;
      }
      final stems = int.parse(row.stemsController.text.trim());
      composition.add(
        ArrangementFlowerInput(flowerId: row.flowerId, stemsPerUnit: stems),
      );
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await widget.onSubmit(
        ArrangementFormResult(
          name: _nameController.text.trim(),
          type: _selectedType,
          price: int.parse(_priceController.text.trim()),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          composition: composition,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on BusinessRuleException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Gagal menyimpan rangkaian: $e');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final flowersAsync = ref.watch(flowerListProvider);

    return AlertDialog(
      title: Text(_isEditing ? 'Edit Rangkaian' : 'Tambah Rangkaian'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_errorMessage != null) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
                TextFormField(
                  key: const Key('arrangement_name_field'),
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Nama Produk'),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Nama rangkaian wajib diisi.'
                      : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ArrangementType>(
                  key: const Key('arrangement_type_field'),
                  initialValue: _selectedType,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: ArrangementType.values
                      .map(
                        (type) => DropdownMenuItem(
                          value: type,
                          child: Text(type.displayName),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (value) {
                    if (value != null) setState(() => _selectedType = value);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('arrangement_price_field'),
                  controller: _priceController,
                  decoration: const InputDecoration(labelText: 'Harga (Rp)'),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    final parsed = int.tryParse((value ?? '').trim());
                    if (parsed == null) return 'Harga harus berupa angka.';
                    if (parsed < 0) return 'Harga tidak boleh negatif.';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('arrangement_description_field'),
                  controller: _descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi (Opsional)',
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                flowersAsync.when(
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (error, _) => Text(
                    'Gagal memuat daftar bunga: $error',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  data: (activeFlowers) {
                    final flowerMap = <int, Flower>{
                      for (final f in activeFlowers)
                        if (f.id != null) f.id!: f,
                    };

                    var totalStems = 0;
                    var flowerCostEstimate = 0;
                    for (final row in _rows) {
                      final stems =
                          int.tryParse(row.stemsController.text.trim()) ?? 0;
                      if (stems > 0) {
                        totalStems += stems;
                        final flower = flowerMap[row.flowerId];
                        if (flower != null) {
                          flowerCostEstimate += stems * flower.pricePerStem;
                        }
                      }
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Komposisi Bunga',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: BloomifyTheme.darkCharcoal,
                              ),
                            ),
                            TextButton.icon(
                              key: const Key('add_composition_flower_button'),
                              onPressed: activeFlowers.isEmpty
                                  ? null
                                  : () => _addFlowerRow(activeFlowers),
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('Tambah Bunga'),
                            ),
                          ],
                        ),
                        if (activeFlowers.isEmpty)
                          const Text(
                            'Belum ada bunga aktif di inventori.',
                            style: TextStyle(
                              fontSize: 12,
                              color: BloomifyTheme.mutedCharcoal,
                            ),
                          ),
                        for (var i = 0; i < _rows.length; i++) ...[
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 3,
                                child: DropdownButtonFormField<int>(
                                  initialValue:
                                      flowerMap.containsKey(_rows[i].flowerId)
                                      ? _rows[i].flowerId
                                      : null,
                                  decoration: const InputDecoration(
                                    labelText: 'Bunga',
                                  ),
                                  items: activeFlowers
                                      .where((f) => f.id != null)
                                      .map(
                                        (f) => DropdownMenuItem(
                                          value: f.id!,
                                          child: Text(f.name),
                                        ),
                                      )
                                      .toList(growable: false),
                                  onChanged: (value) {
                                    if (value != null) {
                                      setState(() => _rows[i].flowerId = value);
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  key: Key('composition_stems_field_$i'),
                                  controller: _rows[i].stemsController,
                                  decoration: const InputDecoration(
                                    labelText: 'Tangkai',
                                  ),
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setState(() {}),
                                  validator: (value) {
                                    final parsed = int.tryParse(
                                      (value ?? '').trim(),
                                    );
                                    if (parsed == null || parsed <= 0) {
                                      return 'Min 1';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              IconButton(
                                tooltip: 'Hapus komposisi',
                                onPressed: () => _removeFlowerRow(i),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ],
                        if (_rows.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: BloomifyTheme.warmCream,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: BloomifyTheme.softBorder,
                              ),
                            ),
                            child: Text(
                              'Kebutuhan: $totalStems tangkai • Estimasi bahan: ${formatRupiah(flowerCostEstimate)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: BloomifyTheme.darkCharcoal,
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('arrangement_submit_button'),
          onPressed: _isSubmitting ? null : _submit,
          child: Text(_isSubmitting ? 'Menyimpan...' : 'Simpan'),
        ),
      ],
    );
  }
}

class _EditableCompositionRow {
  _EditableCompositionRow({
    required this.flowerId,
    required this.stemsController,
  });

  int flowerId;
  final TextEditingController stemsController;
}
