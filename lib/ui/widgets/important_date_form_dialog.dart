import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/business_rule_exception.dart';
import '../../models/customer.dart';
import '../../models/important_date.dart';
import '../../providers/customer_providers.dart';
import '../theme/bloomify_theme.dart';
import 'formatters.dart';

class ImportantDateFormResult {
  const ImportantDateFormResult({
    required this.customerId,
    required this.eventType,
    required this.title,
    required this.date,
    this.note,
    required this.isRecurringYearly,
  });

  final int customerId;
  final ImportantDateType eventType;
  final String title;
  final DateTime date;
  final String? note;
  final bool isRecurringYearly;
}

class ImportantDateFormDialog extends ConsumerStatefulWidget {
  const ImportantDateFormDialog({
    super.key,
    this.initialImportantDate,
    required this.onSubmit,
    this.now,
  });

  final ImportantDate? initialImportantDate;
  final Future<void> Function(ImportantDateFormResult result) onSubmit;
  final DateTime? now;

  @override
  ConsumerState<ImportantDateFormDialog> createState() =>
      _ImportantDateFormDialogState();
}

class _ImportantDateFormDialogState
    extends ConsumerState<ImportantDateFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  late final TextEditingController _dateController;

  int? _selectedCustomerId;
  ImportantDateType? _selectedEventType;
  DateTime? _selectedDate;
  bool _isRecurringYearly = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  bool get _isEditing => widget.initialImportantDate != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialImportantDate;
    _selectedCustomerId = initial?.customerId;
    _selectedEventType = initial?.eventType;
    _selectedDate = initial == null
        ? null
        : DateTime(initial.date.year, initial.date.month, initial.date.day);
    _isRecurringYearly = initial?.isRecurringYearly ?? false;
    _titleController = TextEditingController(text: initial?.title ?? '');
    _noteController = TextEditingController(text: initial?.note ?? '');
    _dateController = TextEditingController(
      text: _selectedDate == null ? '' : formatDate(_selectedDate!),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = widget.now ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime(now.year, now.month, now.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Pilih tanggal penting',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked == null || !mounted) return;
    final normalized = DateTime(picked.year, picked.month, picked.day);
    setState(() {
      _selectedDate = normalized;
      _dateController.text = formatDate(normalized);
    });
  }

  Future<void> _openAddCustomerDialog() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _CustomerFormDialog(
        onSubmit: (data) async {
          final service = await ref.read(customerServiceProvider.future);
          await service.createCustomer(
            name: data.name,
            phone: data.phone,
            email: data.email,
            address: data.address,
          );
          ref.invalidate(customerListProvider);
        },
      ),
    );
    if (saved == true && mounted) {
      setState(() {
        _errorMessage = null;
      });
    }
  }

  Future<void> _submit() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;
    if (_selectedCustomerId == null ||
        _selectedEventType == null ||
        _selectedDate == null) {
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final trimmedNote = _noteController.text.trim();
    try {
      await widget.onSubmit(
        ImportantDateFormResult(
          customerId: _selectedCustomerId!,
          eventType: _selectedEventType!,
          title: _titleController.text.trim(),
          date: _selectedDate!,
          note: trimmedNote.isEmpty ? null : trimmedNote,
          isRecurringYearly: _isRecurringYearly,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on BusinessRuleException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Gagal menyimpan pengingat: $e');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(customerListProvider);

    return AlertDialog(
      title: Text(_isEditing ? 'Edit Pengingat' : 'Tambah Pengingat'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: customersAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Gagal memuat daftar pelanggan: $error',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => ref.invalidate(customerListProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba Lagi'),
                ),
              ],
            ),
            data: (customers) => _buildForm(customers),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('important_date_submit_button'),
          onPressed: _isSubmitting ? null : _submit,
          child: Text(_isSubmitting ? 'Menyimpan...' : 'Simpan'),
        ),
      ],
    );
  }

  Widget _buildForm(List<Customer> customers) {
    final validCustomerIds = customers
        .where((customer) => customer.id != null)
        .map((customer) => customer.id!)
        .toSet();
    final dropdownCustomerValue =
        _selectedCustomerId != null &&
            validCustomerIds.contains(_selectedCustomerId)
        ? _selectedCustomerId
        : null;

    return Form(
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
          DropdownButtonFormField<int>(
            key: const Key('important_date_customer_field'),
            initialValue: dropdownCustomerValue,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Pelanggan'),
            hint: const Text('Pilih pelanggan'),
            items: customers
                .where((customer) => customer.id != null)
                .map(
                  (customer) => DropdownMenuItem<int>(
                    value: customer.id!,
                    child: Text(
                      '${customer.name} (${customer.phone})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(growable: false),
            validator: (value) =>
                value == null ? 'Pelanggan wajib dipilih.' : null,
            onChanged: _isSubmitting
                ? null
                : (value) => setState(() => _selectedCustomerId = value),
          ),
          if (customers.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6, left: 4),
              child: Text(
                'Belum ada pelanggan. Tambahkan pelanggan terlebih dahulu.',
                style: TextStyle(
                  fontSize: 12,
                  color: BloomifyTheme.mutedCharcoal,
                ),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('important_date_add_customer_button'),
              onPressed: _isSubmitting ? null : _openAddCustomerDialog,
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
              label: const Text('Tambah Pelanggan Baru'),
            ),
          ),
          const SizedBox(height: 4),
          DropdownButtonFormField<ImportantDateType>(
            key: const Key('important_date_type_field'),
            initialValue: _selectedEventType,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Kategori Event'),
            hint: const Text('Pilih kategori'),
            items: ImportantDateType.values
                .map(
                  (type) => DropdownMenuItem<ImportantDateType>(
                    value: type,
                    child: Text(type.displayName),
                  ),
                )
                .toList(growable: false),
            validator: (value) =>
                value == null ? 'Kategori event wajib dipilih.' : null,
            onChanged: _isSubmitting
                ? null
                : (value) {
                    if (value == null) return;
                    setState(() {
                      _selectedEventType = value;
                      _isRecurringYearly = value.defaultsToRecurring;
                    });
                  },
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('important_date_title_field'),
            controller: _titleController,
            decoration: const InputDecoration(labelText: 'Judul Event'),
            validator: (value) => (value ?? '').trim().isEmpty
                ? 'Judul event wajib diisi.'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('important_date_date_field'),
            controller: _dateController,
            readOnly: true,
            onTap: _isSubmitting ? null : _pickDate,
            decoration: const InputDecoration(
              labelText: 'Tanggal Penting',
              hintText: 'Pilih tanggal',
              suffixIcon: Icon(Icons.calendar_month_outlined),
            ),
            validator: (_) =>
                _selectedDate == null ? 'Tanggal penting wajib diisi.' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('important_date_note_field'),
            controller: _noteController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Catatan (opsional)',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('important_date_recurring_switch'),
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Ulangi Setiap Tahun',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              _selectedEventType == null
                  ? 'Pilih kategori event terlebih dahulu.'
                  : _selectedEventType == ImportantDateType.custom
                  ? 'Aktifkan untuk event berulang setiap tahun.'
                  : 'Otomatis aktif untuk ${_selectedEventType!.displayName}.',
              style: const TextStyle(
                fontSize: 12,
                color: BloomifyTheme.mutedCharcoal,
              ),
            ),
            value:
                _selectedEventType != null &&
                    _selectedEventType != ImportantDateType.custom
                ? true
                : _isRecurringYearly,
            onChanged: _isSubmitting || _selectedEventType == null
                ? null
                : (value) {
                    if (_selectedEventType != ImportantDateType.custom) return;
                    setState(() => _isRecurringYearly = value);
                  },
          ),
        ],
      ),
    );
  }
}

class _CustomerFormData {
  const _CustomerFormData({
    required this.name,
    required this.phone,
    this.email,
    this.address,
  });

  final String name;
  final String phone;
  final String? email;
  final String? address;
}

class _CustomerFormDialog extends StatefulWidget {
  const _CustomerFormDialog({required this.onSubmit});

  final Future<void> Function(_CustomerFormData data) onSubmit;

  @override
  State<_CustomerFormDialog> createState() => _CustomerFormDialogState();
}

class _CustomerFormDialogState extends State<_CustomerFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      final email = _emailController.text.trim();
      final address = _addressController.text.trim();
      await widget.onSubmit(
        _CustomerFormData(
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          email: email.isEmpty ? null : email,
          address: address.isEmpty ? null : address,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on BusinessRuleException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Gagal menyimpan pelanggan: $e');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tambah Pelanggan'),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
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
                  key: const Key('customer_name_field'),
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Pelanggan',
                  ),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Nama pelanggan wajib diisi.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('customer_phone_field'),
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Nomor Telepon'),
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Nomor telepon pelanggan wajib diisi.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('customer_email_field'),
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email (opsional)',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('customer_address_field'),
                  controller: _addressController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alamat (opsional)',
                  ),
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
          key: const Key('customer_submit_button'),
          onPressed: _isSubmitting ? null : _submit,
          child: Text(_isSubmitting ? 'Menyimpan...' : 'Simpan'),
        ),
      ],
    );
  }
}
