import 'package:flutter/material.dart';

import '../../models/business_rule_exception.dart';
import '../../models/flower.dart';

class FlowerFormResult {
  const FlowerFormResult({
    required this.name,
    required this.pricePerStem,
    required this.stockStems,
    required this.unit,
    required this.lowStockThreshold,
  });

  final String name;
  final int pricePerStem;
  final int stockStems;
  final String unit;
  final int lowStockThreshold;
}

class FlowerFormDialog extends StatefulWidget {
  const FlowerFormDialog({
    super.key,
    this.initialFlower,
    required this.onSubmit,
  });

  final Flower? initialFlower;
  final Future<void> Function(FlowerFormResult result) onSubmit;

  @override
  State<FlowerFormDialog> createState() => _FlowerFormDialogState();
}

class _FlowerFormDialogState extends State<FlowerFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _stockController;
  late final TextEditingController _unitController;
  late final TextEditingController _thresholdController;

  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.initialFlower != null;

  @override
  void initState() {
    super.initState();
    final flower = widget.initialFlower;
    _nameController = TextEditingController(text: flower?.name ?? '');
    _priceController = TextEditingController(
      text: flower?.pricePerStem.toString() ?? '',
    );
    _stockController = TextEditingController(
      text: flower?.stockStems.toString() ?? '0',
    );
    _unitController = TextEditingController(text: flower?.unit ?? 'tangkai');
    _thresholdController = TextEditingController(
      text: (flower?.lowStockThreshold ?? 5).toString(),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _stockController.dispose();
    _unitController.dispose();
    _thresholdController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await widget.onSubmit(
        FlowerFormResult(
          name: _nameController.text.trim(),
          pricePerStem: int.parse(_priceController.text.trim()),
          stockStems: _isEditing
              ? widget.initialFlower!.stockStems
              : int.parse(_stockController.text.trim()),
          unit: _unitController.text.trim(),
          lowStockThreshold: int.parse(_thresholdController.text.trim()),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on BusinessRuleException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Gagal menyimpan bunga: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String? _validateNonNegativeInt(String? value, String fieldName) {
    final parsed = int.tryParse((value ?? '').trim());
    if (parsed == null) return '$fieldName harus berupa angka bulat.';
    if (parsed < 0) return '$fieldName tidak boleh negatif.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEditing ? 'Edit Bunga' : 'Tambah Bunga'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                key: const Key('flower_name_field'),
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Nama Bunga'),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'Nama bunga wajib diisi.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('flower_price_field'),
                controller: _priceController,
                decoration: const InputDecoration(
                  labelText: 'Harga per Tangkai (Rp)',
                ),
                keyboardType: TextInputType.number,
                validator: (v) =>
                    _validateNonNegativeInt(v, 'Harga per tangkai'),
              ),
              const SizedBox(height: 12),
              if (!_isEditing) ...[
                TextFormField(
                  key: const Key('flower_stock_field'),
                  controller: _stockController,
                  decoration: const InputDecoration(labelText: 'Stok Awal'),
                  keyboardType: TextInputType.number,
                  validator: (v) => _validateNonNegativeInt(v, 'Stok awal'),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                key: const Key('flower_unit_field'),
                controller: _unitController,
                decoration: const InputDecoration(labelText: 'Satuan'),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? 'Satuan bunga wajib diisi.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('flower_threshold_field'),
                controller: _thresholdController,
                decoration: const InputDecoration(
                  labelText: 'Batas Stok Menipis',
                ),
                keyboardType: TextInputType.number,
                validator: (v) =>
                    _validateNonNegativeInt(v, 'Batas stok menipis'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('flower_submit_button'),
          onPressed: _isSubmitting ? null : _submit,
          child: Text(_isSubmitting ? 'Menyimpan...' : 'Simpan'),
        ),
      ],
    );
  }
}
