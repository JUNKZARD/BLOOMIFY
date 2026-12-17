import 'package:sqflite/sqflite.dart';

import '../models/arrangement_type.dart';
import '../models/business_rule_exception.dart';
import '../models/flower_selection.dart';
import '../models/order.dart';
import '../models/order_detail.dart';
import '../models/order_draft.dart';
import '../models/order_item.dart';
import '../models/order_status.dart';
import 'business_rules.dart';

class StockShortage {
  const StockShortage({
    required this.flowerId,
    required this.flowerName,
    required this.requiredStems,
    required this.availableStems,
  });

  final int flowerId;
  final String flowerName;
  final int requiredStems;
  final int availableStems;

  int get shortageStems => requiredStems - availableStems;
}

class ProcessOrderResult {
  const ProcessOrderResult._({
    required this.processed,
    required this.message,
    this.shortages = const [],
  });

  final bool processed;
  final String message;
  final List<StockShortage> shortages;

  factory ProcessOrderResult.success() => const ProcessOrderResult._(
    processed: true,
    message: 'Pesanan berhasil diproses dan stok sudah diperbarui.',
  );

  factory ProcessOrderResult.rejected(List<StockShortage> shortages) =>
      ProcessOrderResult._(
        processed: false,
        message: 'Pesanan ditolak karena stok bunga tidak mencukupi.',
        shortages: List.unmodifiable(shortages),
      );
}

class OrderService {
  OrderService({required Database database, DateTime Function()? clock})
    : _database = database,
      _clock = clock ?? DateTime.now;

  final Database _database;
  final DateTime Function() _clock;

  /// Mengambil daftar pesanan, opsional difilter berdasarkan [status].
  Future<List<Order>> getAllOrders({OrderStatus? status}) async {
    final rows = await _database.query(
      'orders',
      where: status == null ? null : 'status = ?',
      whereArgs: status == null ? null : [status.dbValue],
      orderBy: 'delivery_at ASC, created_at DESC',
    );
    return rows.map(Order.fromMap).toList(growable: false);
  }

  /// Mengambil detail lengkap satu pesanan beserta item dan snapshot bunganya.
  Future<OrderDetail?> getOrderById(int orderId) async {
    final orderRows = await _database.query(
      'orders',
      where: 'id = ?',
      whereArgs: [orderId],
      limit: 1,
    );
    if (orderRows.isEmpty) return null;

    final order = Order.fromMap(orderRows.first);
    final itemRows = await _database.query(
      'order_items',
      where: 'order_id = ?',
      whereArgs: [orderId],
      orderBy: 'id ASC',
    );

    final items = <OrderItemDetail>[];
    for (final row in itemRows) {
      final item = OrderItem.fromMap(row);
      final flowerRows = await _database.query(
        'order_item_flowers',
        where: 'order_item_id = ?',
        whereArgs: [item.id],
        orderBy: 'id ASC',
      );
      items.add(
        OrderItemDetail(
          item: item,
          flowers: flowerRows
              .map(OrderFlowerRequirement.fromMap)
              .toList(growable: false),
        ),
      );
    }

    return OrderDetail(order: order, items: items);
  }

  /// Membuat pesanan beserta snapshot kebutuhan bunga. Stok belum dikurangi
  /// sampai [processOrder] dipanggil. Harga katalog dibaca dari database,
  /// sedangkan harga buket custom dihitung dari harga bunga saat transaksi.
  Future<int> createOrder(CreateOrderRequest request) async {
    if (request.customerName.trim().isEmpty ||
        request.customerPhone.trim().isEmpty ||
        request.deliveryAddress.trim().isEmpty) {
      throw const BusinessRuleException(
        code: 'INCOMPLETE_CUSTOMER_OR_DELIVERY_DATA',
        message: 'Nama, nomor telepon, dan alamat pengiriman wajib diisi.',
      );
    }
    if (request.items.isEmpty) {
      throw const BusinessRuleException(
        code: 'EMPTY_ORDER',
        message: 'Pesanan harus memiliki minimal satu rangkaian bunga.',
      );
    }

    BusinessRules.validateGreeting(request.greetingCard);
    final shippingFee = BusinessRules.calculateShippingFee(
      request.deliveryDistanceKm,
    );

    return _database.transaction((txn) async {
      final resolvedItems = <_ResolvedOrderItem>[];
      var subtotal = 0;

      for (final draft in request.items) {
        if (draft.quantity <= 0) {
          throw const BusinessRuleException(
            code: 'INVALID_ORDER_QUANTITY',
            message: 'Jumlah rangkaian harus lebih dari 0.',
          );
        }

        if (draft.arrangementId != null) {
          final arrangements = await txn.query(
            'arrangements',
            where: 'id = ? AND is_active = 1',
            whereArgs: [draft.arrangementId],
            limit: 1,
          );
          if (arrangements.isEmpty) {
            throw BusinessRuleException(
              code: 'ARRANGEMENT_NOT_FOUND',
              message:
                  'Rangkaian katalog ID ${draft.arrangementId} tidak ditemukan atau tidak aktif.',
            );
          }

          final arrangement = arrangements.first;
          final type = ArrangementType.fromDb(arrangement['type'] as String);
          BusinessRules.validateDeliverySchedule(
            type: type,
            deliveryAt: request.deliveryAt,
            now: _clock(),
          );

          final recipe = await txn.rawQuery(
            '''
            SELECT af.flower_id, af.stems_per_unit, f.name AS flower_name
            FROM arrangement_flowers af
            INNER JOIN flowers f ON f.id = af.flower_id
            WHERE af.arrangement_id = ?
            ''',
            [draft.arrangementId],
          );
          if (recipe.isEmpty) {
            throw BusinessRuleException(
              code: 'ARRANGEMENT_RECIPE_EMPTY',
              message:
                  'Komposisi bunga untuk ${arrangement['name']} belum diatur.',
            );
          }

          final requirements = recipe
              .map((row) {
                final stemsPerUnit = (row['stems_per_unit'] as num).toInt();
                return _ResolvedFlowerRequirement(
                  flowerId: (row['flower_id'] as num).toInt(),
                  flowerName: row['flower_name'] as String,
                  stemsRequired: stemsPerUnit * draft.quantity,
                );
              })
              .toList(growable: false);

          final unitPrice = (arrangement['price'] as num).toInt();
          final lineTotal = unitPrice * draft.quantity;
          resolvedItems.add(
            _ResolvedOrderItem(
              name: arrangement['name'] as String,
              type: type,
              quantity: draft.quantity,
              unitPrice: unitPrice,
              lineTotal: lineTotal,
              arrangementId: draft.arrangementId,
              requirements: requirements,
            ),
          );
          subtotal += lineTotal;
        } else {
          if (draft.customType != ArrangementType.bouquet ||
              draft.customFlowers.isEmpty) {
            throw const BusinessRuleException(
              code: 'INVALID_CUSTOM_BOUQUET',
              message: 'Buket custom harus memiliki minimal satu jenis bunga.',
            );
          }

          BusinessRules.validateDeliverySchedule(
            type: ArrangementType.bouquet,
            deliveryAt: request.deliveryAt,
            now: _clock(),
          );

          final selections = <FlowerSelection>[];
          final requirements = <_ResolvedFlowerRequirement>[];
          for (final selectedFlower in draft.customFlowers) {
            if (selectedFlower.stemsPerBouquet <= 0) {
              throw const BusinessRuleException(
                code: 'INVALID_STEM_QUANTITY',
                message: 'Jumlah tangkai setiap bunga harus lebih dari 0.',
              );
            }

            final flowers = await txn.query(
              'flowers',
              where: 'id = ? AND is_active = 1',
              whereArgs: [selectedFlower.flowerId],
              limit: 1,
            );
            if (flowers.isEmpty) {
              throw BusinessRuleException(
                code: 'FLOWER_NOT_FOUND',
                message:
                    'Jenis bunga ID ${selectedFlower.flowerId} tidak ditemukan atau sudah diarsipkan.',
              );
            }

            final flower = flowers.first;
            final flowerName = flower['name'] as String;
            final pricePerStem = (flower['price_per_stem'] as num).toInt();
            selections.add(
              FlowerSelection(
                flowerId: selectedFlower.flowerId,
                flowerName: flowerName,
                stems: selectedFlower.stemsPerBouquet,
                pricePerStem: pricePerStem,
              ),
            );
            requirements.add(
              _ResolvedFlowerRequirement(
                flowerId: selectedFlower.flowerId,
                flowerName: flowerName,
                stemsRequired: selectedFlower.stemsPerBouquet * draft.quantity,
              ),
            );
          }

          final unitPrice = BusinessRules.calculateCustomBouquetPrice(
            selections,
          );
          final lineTotal = unitPrice * draft.quantity;
          resolvedItems.add(
            _ResolvedOrderItem(
              name: (draft.customName ?? '').trim().isEmpty
                  ? 'Buket Custom'
                  : draft.customName!.trim(),
              type: ArrangementType.bouquet,
              quantity: draft.quantity,
              unitPrice: unitPrice,
              lineTotal: lineTotal,
              requirements: requirements,
            ),
          );
          subtotal += lineTotal;
        }
      }

      final nowMillis = _clock().millisecondsSinceEpoch;
      final orderId = await txn.insert('orders', {
        'customer_id': request.customerId,
        'customer_name': request.customerName.trim(),
        'customer_phone': request.customerPhone.trim(),
        'delivery_address': request.deliveryAddress.trim(),
        'delivery_distance_km': request.deliveryDistanceKm,
        'delivery_at': request.deliveryAt.millisecondsSinceEpoch,
        'greeting_card': request.greetingCard,
        'subtotal': subtotal,
        'shipping_fee': shippingFee,
        'total': subtotal + shippingFee,
        'status': 'pending',
        'delivery_status': 'waiting',
        'created_at': nowMillis,
      });

      for (final item in resolvedItems) {
        final orderItemId = await txn.insert('order_items', {
          'order_id': orderId,
          'arrangement_id': item.arrangementId,
          'name_snapshot': item.name,
          'arrangement_type': item.type.dbValue,
          'quantity': item.quantity,
          'unit_price': item.unitPrice,
          'line_total': item.lineTotal,
        });

        for (final requirement in item.requirements) {
          await txn.insert('order_item_flowers', {
            'order_item_id': orderItemId,
            'flower_id': requirement.flowerId,
            'flower_name_snapshot': requirement.flowerName,
            'stems_required': requirement.stemsRequired,
          });
        }
      }

      return orderId;
    });
  }

  /// Mengurangi stok sekali saja saat status pending berubah menjadi processing.
  /// Seluruh pemeriksaan dan perubahan stok berada dalam satu transaksi SQLite.
  Future<ProcessOrderResult> processOrder(int orderId) {
    return _database.transaction((txn) async {
      final orders = await txn.query(
        'orders',
        columns: ['id', 'status'],
        where: 'id = ?',
        whereArgs: [orderId],
        limit: 1,
      );

      if (orders.isEmpty) {
        throw StateError('Pesanan dengan ID $orderId tidak ditemukan.');
      }

      final status = orders.first['status'] as String;
      if (status != 'pending') {
        throw const BusinessRuleException(
          code: 'ORDER_NOT_PENDING',
          message: 'Hanya pesanan berstatus pending yang dapat diproses.',
        );
      }

      final requirements = await txn.rawQuery(
        '''
        SELECT
          oif.flower_id AS flower_id,
          MIN(oif.flower_name_snapshot) AS flower_name,
          SUM(oif.stems_required) AS required_stems
        FROM order_item_flowers oif
        INNER JOIN order_items oi ON oi.id = oif.order_item_id
        WHERE oi.order_id = ?
        GROUP BY oif.flower_id
        ''',
        [orderId],
      );

      if (requirements.isEmpty) {
        throw const BusinessRuleException(
          code: 'ORDER_HAS_NO_FLOWER_REQUIREMENTS',
          message: 'Pesanan tidak memiliki rincian kebutuhan stok bunga.',
        );
      }

      final shortages = <StockShortage>[];
      for (final requirement in requirements) {
        final flowerId = (requirement['flower_id'] as num).toInt();
        final requiredStems = (requirement['required_stems'] as num).toInt();
        final flowerRows = await txn.query(
          'flowers',
          columns: ['stock_stems'],
          where: 'id = ?',
          whereArgs: [flowerId],
          limit: 1,
        );

        final availableStems = flowerRows.isEmpty
            ? 0
            : (flowerRows.first['stock_stems'] as num).toInt();

        if (availableStems < requiredStems) {
          shortages.add(
            StockShortage(
              flowerId: flowerId,
              flowerName: requirement['flower_name'] as String,
              requiredStems: requiredStems,
              availableStems: availableStems,
            ),
          );
        }
      }

      if (shortages.isNotEmpty) {
        final reason = shortages
            .map(
              (item) =>
                  '${item.flowerName}: perlu ${item.requiredStems}, tersedia ${item.availableStems}',
            )
            .join('; ');

        await txn.update(
          'orders',
          {'status': 'rejected', 'rejection_reason': reason},
          where: 'id = ? AND status = ?',
          whereArgs: [orderId, 'pending'],
        );

        return ProcessOrderResult.rejected(shortages);
      }

      final nowMillis = _clock().millisecondsSinceEpoch;
      for (final requirement in requirements) {
        final flowerId = (requirement['flower_id'] as num).toInt();
        final requiredStems = (requirement['required_stems'] as num).toInt();

        final changedRows = await txn.rawUpdate(
          '''
          UPDATE flowers
          SET stock_stems = stock_stems - ?
          WHERE id = ? AND stock_stems >= ?
          ''',
          [requiredStems, flowerId, requiredStems],
        );

        if (changedRows != 1) {
          // Melempar error akan membatalkan seluruh perubahan dalam transaksi.
          throw StateError('Stok bunga berubah saat pesanan sedang diproses.');
        }

        await txn.insert('stock_movements', {
          'flower_id': flowerId,
          'order_id': orderId,
          'quantity_change': -requiredStems,
          'reason': 'order_processed',
          'created_at': nowMillis,
        });
      }

      final updatedOrders = await txn.update(
        'orders',
        {
          'status': 'processing',
          'processed_at': nowMillis,
          'rejection_reason': null,
        },
        where: 'id = ? AND status = ?',
        whereArgs: [orderId, 'pending'],
      );

      if (updatedOrders != 1) {
        throw StateError('Status pesanan berubah saat proses berlangsung.');
      }

      return ProcessOrderResult.success();
    });
  }

  /// Mengubah status pesanan dari processing menjadi ready.
  Future<void> markReady(int orderId) {
    return _database.transaction((txn) async {
      final order = await _fetchOrderStatuses(txn, orderId);
      final status = OrderStatus.fromDb(order['status'] as String);

      if (!status.canTransitionTo(OrderStatus.ready)) {
        throw const BusinessRuleException(
          code: 'INVALID_ORDER_STATUS_TRANSITION',
          message:
              'Hanya pesanan berstatus processing yang dapat menjadi ready.',
        );
      }

      final updated = await txn.update(
        'orders',
        {'status': OrderStatus.ready.dbValue},
        where: 'id = ? AND status = ?',
        whereArgs: [orderId, OrderStatus.processing.dbValue],
      );
      if (updated != 1) {
        throw StateError('Status pesanan berubah saat menandai ready.');
      }
    });
  }

  /// Memulai pengiriman pesanan yang sudah ready (waiting -> on_delivery).
  Future<void> startDelivery(int orderId) {
    return _database.transaction((txn) async {
      final order = await _fetchOrderStatuses(txn, orderId);
      final status = OrderStatus.fromDb(order['status'] as String);
      final deliveryStatus = DeliveryStatus.fromDb(
        order['delivery_status'] as String,
      );

      if (status != OrderStatus.ready ||
          !deliveryStatus.canTransitionTo(DeliveryStatus.onDelivery)) {
        throw const BusinessRuleException(
          code: 'INVALID_DELIVERY_TRANSITION',
          message:
              'Pengiriman hanya dapat dimulai saat pesanan ready dan menunggu pengiriman.',
        );
      }

      final updated = await txn.update(
        'orders',
        {'delivery_status': DeliveryStatus.onDelivery.dbValue},
        where: 'id = ? AND status = ? AND delivery_status = ?',
        whereArgs: [
          orderId,
          OrderStatus.ready.dbValue,
          DeliveryStatus.waiting.dbValue,
        ],
      );
      if (updated != 1) {
        throw StateError('Status pengiriman berubah saat memulai pengiriman.');
      }
    });
  }

  /// Menyelesaikan pengiriman (on_delivery -> delivered) sekaligus menandai
  /// status pesanan menjadi completed secara atomik.
  Future<void> markDelivered(int orderId) {
    return _database.transaction((txn) async {
      final order = await _fetchOrderStatuses(txn, orderId);
      final status = OrderStatus.fromDb(order['status'] as String);
      final deliveryStatus = DeliveryStatus.fromDb(
        order['delivery_status'] as String,
      );

      if (!status.canTransitionTo(OrderStatus.completed) ||
          !deliveryStatus.canTransitionTo(DeliveryStatus.delivered)) {
        throw const BusinessRuleException(
          code: 'INVALID_DELIVERY_TRANSITION',
          message:
              'Pesanan hanya dapat diselesaikan saat status pengiriman on_delivery.',
        );
      }

      final updated = await txn.update(
        'orders',
        {
          'delivery_status': DeliveryStatus.delivered.dbValue,
          'status': OrderStatus.completed.dbValue,
        },
        where: 'id = ? AND status = ? AND delivery_status = ?',
        whereArgs: [
          orderId,
          OrderStatus.ready.dbValue,
          DeliveryStatus.onDelivery.dbValue,
        ],
      );
      if (updated != 1) {
        throw StateError(
          'Status pesanan berubah saat menyelesaikan pengiriman.',
        );
      }
    });
  }

  /// Membatalkan pesanan. Jika stok sudah dikurangi (processing/ready dan belum
  /// dikirim), stok dikembalikan tepat satu kali dan dicatat di stock_movements.
  /// Pesanan pending dibatalkan tanpa mengubah stok. Pesanan yang sudah
  /// on_delivery, delivered, completed, rejected, atau cancelled ditolak.
  Future<void> cancelOrder(int orderId, {String? reason}) {
    return _database.transaction((txn) async {
      final order = await _fetchOrderStatuses(txn, orderId);
      final status = OrderStatus.fromDb(order['status'] as String);
      final deliveryStatus = DeliveryStatus.fromDb(
        order['delivery_status'] as String,
      );

      if (status.isTerminal ||
          deliveryStatus == DeliveryStatus.onDelivery ||
          deliveryStatus == DeliveryStatus.delivered ||
          !status.canTransitionTo(OrderStatus.cancelled)) {
        throw const BusinessRuleException(
          code: 'ORDER_CANNOT_BE_CANCELLED',
          message:
              'Pesanan yang sudah dikirim, selesai, ditolak, atau dibatalkan tidak dapat dibatalkan.',
        );
      }

      if (status.hasDeductedStock) {
        final existingRestores = await txn.query(
          'stock_movements',
          columns: ['id'],
          where: 'order_id = ? AND reason = ?',
          whereArgs: [orderId, 'order_cancelled'],
          limit: 1,
        );
        if (existingRestores.isNotEmpty) {
          throw const BusinessRuleException(
            code: 'STOCK_ALREADY_RESTORED',
            message: 'Stok untuk pesanan ini sudah pernah dikembalikan.',
          );
        }

        final requirements = await txn.rawQuery(
          '''
          SELECT
            oif.flower_id AS flower_id,
            SUM(oif.stems_required) AS required_stems
          FROM order_item_flowers oif
          INNER JOIN order_items oi ON oi.id = oif.order_item_id
          WHERE oi.order_id = ?
          GROUP BY oif.flower_id
          ''',
          [orderId],
        );

        final nowMillis = _clock().millisecondsSinceEpoch;
        for (final requirement in requirements) {
          final flowerId = (requirement['flower_id'] as num).toInt();
          final requiredStems = (requirement['required_stems'] as num).toInt();

          final changedRows = await txn.rawUpdate(
            '''
            UPDATE flowers
            SET stock_stems = stock_stems + ?
            WHERE id = ?
            ''',
            [requiredStems, flowerId],
          );
          if (changedRows != 1) {
            throw StateError(
              'Bunga ID $flowerId tidak ditemukan saat retur stok.',
            );
          }

          await txn.insert('stock_movements', {
            'flower_id': flowerId,
            'order_id': orderId,
            'quantity_change': requiredStems,
            'reason': 'order_cancelled',
            'created_at': nowMillis,
          });
        }
      }

      final updated = await txn.update(
        'orders',
        {
          'status': OrderStatus.cancelled.dbValue,
          if (reason != null && reason.trim().isNotEmpty)
            'rejection_reason': reason.trim(),
        },
        where: 'id = ? AND status = ?',
        whereArgs: [orderId, status.dbValue],
      );
      if (updated != 1) {
        throw StateError('Status pesanan berubah saat pembatalan berlangsung.');
      }
    });
  }

  Future<Map<String, Object?>> _fetchOrderStatuses(
    Transaction txn,
    int orderId,
  ) async {
    final orders = await txn.query(
      'orders',
      columns: ['id', 'status', 'delivery_status'],
      where: 'id = ?',
      whereArgs: [orderId],
      limit: 1,
    );

    if (orders.isEmpty) {
      throw StateError('Pesanan dengan ID $orderId tidak ditemukan.');
    }

    return orders.first;
  }
}

class _ResolvedOrderItem {
  const _ResolvedOrderItem({
    required this.name,
    required this.type,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    required this.requirements,
    this.arrangementId,
  });

  final String name;
  final ArrangementType type;
  final int quantity;
  final int unitPrice;
  final int lineTotal;
  final int? arrangementId;
  final List<_ResolvedFlowerRequirement> requirements;
}

class _ResolvedFlowerRequirement {
  const _ResolvedFlowerRequirement({
    required this.flowerId,
    required this.flowerName,
    required this.stemsRequired,
  });

  final int flowerId;
  final String flowerName;
  final int stemsRequired;
}
