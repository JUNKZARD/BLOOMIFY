import 'package:flutter/material.dart';

import '../../models/business_rule_exception.dart';
import '../../models/flower.dart';

class StockAdjustDialog extends StatefulWidget {
  const StockAdjustDialog({
    super.key,
    required this.flower,
    required this.isAddition,
    required this.onAdjust,
  });

  final Flower flower;
  final bool isAddition;
  final Future<void> Function(int quantityChange, String reason) onAdjust;

  @override
  State<StockAdjustDialog> createState() => _StockAdjustDialogState();
}

class _StockAdjustDialogState extends State<StockAdjustDialog> {
  final _formKey = GlobalKey<FormState>();
  final _qtyController = TextEditingController();
  late final TextEditingController _reasonController;

  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController(
      text: widget.isAddition ? 'restock_supplier' : 'penyesuaian_stok',
    );
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final qty = int.parse(_qtyController.text.trim());
    final change = widget.isAddition ? qty : -qty;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await widget.onAdjust(change, _reasonController.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } on BusinessRuleException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Gagal menyesuaikan stok: $e');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final actionTitle = widget.isAddition ? 'Tambah Stok' : 'Kurangi Stok';
    return AlertDialog(
      title: Text('$actionTitle • ${widget.flower.name}'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Stok saat ini: ${widget.flower.stockStems} ${widget.flower.unit}',
            ),
            const SizedBox(height: 12),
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
              key: const Key('stock_adjust_qty_field'),
              controller: _qtyController,
              decoration: InputDecoration(
                labelText: 'Jumlah (${widget.flower.unit})',
              ),
              keyboardType: TextInputType.number,
              validator: (value) {
                final parsed = int.tryParse((value ?? '').trim());
                if (parsed == null || parsed <= 0) {
                  return 'Jumlah harus lebih dari 0.';
                }
                if (!widget.isAddition && parsed > widget.flower.stockStems) {
                  return 'Stok tidak boleh menjadi negatif.';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('stock_adjust_reason_field'),
              controller: _reasonController,
              decoration: const InputDecoration(labelText: 'Alasan'),
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'Alasan perubahan stok wajib diisi.'
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('stock_adjust_submit_button'),
          onPressed: _isSubmitting ? null : _submit,
          child: Text(_isSubmitting ? 'Menyimpan...' : 'Simpan'),
        ),
      ],
    );
  }
}
