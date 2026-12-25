import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/arrangement.dart';
import '../../models/business_rule_exception.dart';
import '../../models/flower.dart';
import '../../models/flower_selection.dart';
import '../../models/order_draft.dart';
import '../../providers/catalog_providers.dart';
import '../../providers/flower_providers.dart';
import '../../providers/order_providers.dart';
import '../../providers/report_providers.dart';
import '../../services/business_rules.dart';
import '../theme/bloomify_theme.dart';
import '../widgets/formatters.dart';

class CreateOrderScreen extends ConsumerStatefulWidget {
  const CreateOrderScreen({super.key, this.initialNow});

  final DateTime? initialNow;

  @override
  ConsumerState<CreateOrderScreen> createState() => _CreateOrderScreenState();
}

class _CreateOrderScreenState extends ConsumerState<CreateOrderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _distanceController = TextEditingController(text: '5');
  final _greetingController = TextEditingController();
  final _customNameController = TextEditingController(text: 'Buket Custom');

  late DateTime _deliveryAt;
  final List<_CatalogOrderLine> _catalogLines = [];
  final List<_CustomFlowerLine> _customFlowerLines = [];
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final now = widget.initialNow ?? DateTime.now();
    _deliveryAt = now.add(const Duration(hours: 5));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _distanceController.dispose();
    _greetingController.dispose();
    _customNameController.dispose();
    for (final line in _catalogLines) {
      line.qtyController.dispose();
    }
    for (final line in _customFlowerLines) {
      line.stemsController.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDeliveryDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _deliveryAt,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_deliveryAt),
    );
    if (pickedTime == null || !mounted) return;

    setState(() {
      _deliveryAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
  }

  void _addCatalogLine(List<Arrangement> arrangements) {
    if (arrangements.isEmpty) return;
    setState(() {
      _catalogLines.add(
        _CatalogOrderLine(
          arrangementId: arrangements.first.id!,
          qtyController: TextEditingController(text: '1'),
        ),
      );
    });
  }

  void _addCustomFlowerLine(List<Flower> flowers) {
    if (flowers.isEmpty) return;
    final used = _customFlowerLines.map((e) => e.flowerId).toSet();
    final available = flowers
        .where((f) => f.id != null && !used.contains(f.id))
        .toList(growable: false);
    if (available.isEmpty) return;

    setState(() {
      _customFlowerLines.add(
        _CustomFlowerLine(
          flowerId: available.first.id!,
          stemsController: TextEditingController(text: '1'),
        ),
      );
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_catalogLines.isEmpty && _customFlowerLines.isEmpty) {
      setState(() {
        _errorMessage =
            'Tambahkan minimal satu produk katalog atau buket custom.';
      });
      return;
    }

    final items = <OrderItemDraft>[];
    for (final line in _catalogLines) {
      final qty = int.tryParse(line.qtyController.text.trim()) ?? 0;
      items.add(
        OrderItemDraft.catalog(
          arrangementId: line.arrangementId,
          quantity: qty,
        ),
      );
    }

    if (_customFlowerLines.isNotEmpty) {
      final customFlowers = _customFlowerLines
          .map(
            (line) => CustomFlowerQuantity(
              flowerId: line.flowerId,
              stemsPerBouquet:
                  int.tryParse(line.stemsController.text.trim()) ?? 0,
            ),
          )
          .toList(growable: false);
      items.add(
        OrderItemDraft.customBouquet(
          name: _customNameController.text.trim(),
          flowers: customFlowers,
        ),
      );
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final service = await ref.read(orderServiceProvider.future);
      await service.createOrder(
        CreateOrderRequest(
          customerName: _nameController.text.trim(),
          customerPhone: _phoneController.text.trim(),
          deliveryAddress: _addressController.text.trim(),
          deliveryDistanceKm: double.parse(_distanceController.text.trim()),
          deliveryAt: _deliveryAt,
          greetingCard: _greetingController.text,
          items: items,
        ),
      );

      ref.invalidate(orderListProvider);
      ref.invalidate(dashboardSummaryProvider);
      if (mounted) Navigator.of(context).pop(true);
    } on BusinessRuleException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Gagal membuat pesanan: $e');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final arrangementsAsync = ref.watch(arrangementListProvider);
    final flowersAsync = ref.watch(flowerListProvider);

    final greetingCount = BusinessRules.greetingCharacterCount(
      _greetingController.text,
    );
    final distanceKm = double.tryParse(_distanceController.text.trim());
    final shippingFee =
        (distanceKm != null && distanceKm.isFinite && distanceKm >= 0)
        ? BusinessRules.calculateShippingFee(distanceKm)
        : 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Buat Pesanan')),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_errorMessage != null) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
              const Text(
                'Data Pelanggan & Pengiriman',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: BloomifyTheme.darkCharcoal,
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('order_customer_name_field'),
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Nama Pelanggan'),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? 'Nama pelanggan wajib diisi.'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('order_customer_phone_field'),
                controller: _phoneController,
                decoration: const InputDecoration(labelText: 'Nomor Telepon'),
                keyboardType: TextInputType.phone,
                validator: (v) => (v ?? '').trim().isEmpty
                    ? 'Nomor telepon wajib diisi.'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('order_delivery_address_field'),
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Alamat Pengiriman',
                ),
                maxLines: 2,
                validator: (v) => (v ?? '').trim().isEmpty
                    ? 'Alamat pengiriman wajib diisi.'
                    : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const Key('order_distance_field'),
                      controller: _distanceController,
                      decoration: const InputDecoration(
                        labelText: 'Jarak (km)',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      validator: (v) {
                        final parsed = double.tryParse((v ?? '').trim());
                        if (parsed == null || !parsed.isFinite || parsed < 0) {
                          return 'Jarak tidak valid.';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: _pickDeliveryDateTime,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Jadwal Kirim',
                          suffixIcon: Icon(Icons.calendar_today, size: 18),
                        ),
                        child: Text(
                          formatDateTime(_deliveryAt),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('order_greeting_field'),
                controller: _greetingController,
                decoration: InputDecoration(
                  labelText: 'Kartu Ucapan (Opsional)',
                  helperText:
                      '$greetingCount/${BusinessRules.maxGreetingCharacters} karakter',
                ),
                maxLines: 2,
                onChanged: (_) => setState(() {}),
                validator: (v) {
                  final count = BusinessRules.greetingCharacterCount(v ?? '');
                  if (count > BusinessRules.maxGreetingCharacters) {
                    return 'Kartu ucapan maksimal 150 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              arrangementsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Text('Gagal memuat katalog: $err'),
                data: (arrangements) {
                  final arrangementMap = {
                    for (final a in arrangements)
                      if (a.id != null) a.id!: a,
                  };

                  return flowersAsync.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (err, _) => Text('Gagal memuat bunga: $err'),
                    data: (flowers) {
                      final flowerMap = {
                        for (final f in flowers)
                          if (f.id != null) f.id!: f,
                      };

                      var subtotal = 0;
                      for (final line in _catalogLines) {
                        final arr = arrangementMap[line.arrangementId];
                        final qty =
                            int.tryParse(line.qtyController.text.trim()) ?? 0;
                        if (arr != null && qty > 0) {
                          subtotal += arr.price * qty;
                        }
                      }
                      if (_customFlowerLines.isNotEmpty) {
                        final selections = <FlowerSelection>[];
                        var validCustom = true;
                        for (final line in _customFlowerLines) {
                          final flower = flowerMap[line.flowerId];
                          final stems =
                              int.tryParse(line.stemsController.text.trim()) ??
                              0;
                          if (flower == null || stems <= 0) {
                            validCustom = false;
                            break;
                          }
                          selections.add(
                            FlowerSelection(
                              flowerId: flower.id!,
                              flowerName: flower.name,
                              stems: stems,
                              pricePerStem: flower.pricePerStem,
                            ),
                          );
                        }
                        if (validCustom && selections.isNotEmpty) {
                          subtotal += BusinessRules.calculateCustomBouquetPrice(
                            selections,
                          );
                        }
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'Item Katalog',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: BloomifyTheme.darkCharcoal,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                key: const Key('add_catalog_item_button'),
                                onPressed: arrangements.isEmpty
                                    ? null
                                    : () => _addCatalogLine(arrangements),
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('Tambah Produk'),
                              ),
                            ],
                          ),
                          for (var i = 0; i < _catalogLines.length; i++) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: DropdownButtonFormField<int>(
                                    initialValue:
                                        _catalogLines[i].arrangementId,
                                    decoration: const InputDecoration(
                                      labelText: 'Rangkaian',
                                    ),
                                    items: arrangements
                                        .where((a) => a.id != null)
                                        .map(
                                          (a) => DropdownMenuItem(
                                            value: a.id!,
                                            child: Text(
                                              '${a.name} (${formatRupiah(a.price)})',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(growable: false),
                                    onChanged: (value) {
                                      if (value != null) {
                                        setState(
                                          () => _catalogLines[i].arrangementId =
                                              value,
                                        );
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    controller: _catalogLines[i].qtyController,
                                    decoration: const InputDecoration(
                                      labelText: 'Qty',
                                    ),
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {}),
                                    validator: (v) {
                                      final parsed = int.tryParse(
                                        (v ?? '').trim(),
                                      );
                                      if (parsed == null || parsed <= 0) {
                                        return 'Min 1';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    setState(() {
                                      final removed = _catalogLines.removeAt(i);
                                      removed.qtyController.dispose();
                                    });
                                  },
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Expanded(
                                child: Text(
                                  'Buket Custom (+Rp25.000 wrapping)',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: BloomifyTheme.darkCharcoal,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton.icon(
                                key: const Key('add_custom_flower_button'),
                                onPressed: flowers.isEmpty
                                    ? null
                                    : () => _addCustomFlowerLine(flowers),
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('Tambah Bunga'),
                              ),
                            ],
                          ),
                          if (_customFlowerLines.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _customNameController,
                              decoration: const InputDecoration(
                                labelText: 'Nama Buket Custom',
                              ),
                            ),
                          ],
                          for (
                            var i = 0;
                            i < _customFlowerLines.length;
                            i++
                          ) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: DropdownButtonFormField<int>(
                                    initialValue:
                                        _customFlowerLines[i].flowerId,
                                    decoration: const InputDecoration(
                                      labelText: 'Bunga',
                                    ),
                                    items: flowers
                                        .where((f) => f.id != null)
                                        .map(
                                          (f) => DropdownMenuItem(
                                            value: f.id!,
                                            child: Text(
                                              '${f.name} (${formatRupiah(f.pricePerStem)})',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(growable: false),
                                    onChanged: (value) {
                                      if (value != null) {
                                        setState(
                                          () => _customFlowerLines[i].flowerId =
                                              value,
                                        );
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    key: Key('custom_stems_field_$i'),
                                    controller:
                                        _customFlowerLines[i].stemsController,
                                    decoration: const InputDecoration(
                                      labelText: 'Tangkai',
                                    ),
                                    keyboardType: TextInputType.number,
                                    onChanged: (_) => setState(() {}),
                                    validator: (v) {
                                      final parsed = int.tryParse(
                                        (v ?? '').trim(),
                                      );
                                      if (parsed == null || parsed <= 0) {
                                        return 'Min 1';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    setState(() {
                                      final removed = _customFlowerLines
                                          .removeAt(i);
                                      removed.stemsController.dispose();
                                    });
                                  },
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 20),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  _PriceRow(
                                    label: 'Subtotal',
                                    value: formatRupiah(subtotal),
                                  ),
                                  const SizedBox(height: 6),
                                  _PriceRow(
                                    label: 'Ongkir',
                                    value: formatRupiah(shippingFee),
                                  ),
                                  const Divider(height: 18),
                                  _PriceRow(
                                    label: 'Total',
                                    value: formatRupiah(subtotal + shippingFee),
                                    isBold: true,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              key: const Key('create_order_submit_button'),
                              onPressed: _isSubmitting ? null : _submit,
                              child: Text(
                                _isSubmitting
                                    ? 'Menyimpan...'
                                    : 'Simpan Pesanan',
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogOrderLine {
  _CatalogOrderLine({required this.arrangementId, required this.qtyController});

  int arrangementId;
  final TextEditingController qtyController;
}

class _CustomFlowerLine {
  _CustomFlowerLine({required this.flowerId, required this.stemsController});

  int flowerId;
  final TextEditingController stemsController;
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.label,
    required this.value,
    this.isBold = false,
  });

  final String label;
  final String value;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: isBold ? 16 : 14,
      fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
      color: isBold ? BloomifyTheme.dustyRose : BloomifyTheme.darkCharcoal,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: style),
        Text(value, style: style),
      ],
    );
  }
}
