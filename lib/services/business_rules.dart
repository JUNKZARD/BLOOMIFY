import 'dart:math' as math;

import 'package:characters/characters.dart';

import '../models/arrangement_type.dart';
import '../models/business_rule_exception.dart';
import '../models/flower_selection.dart';

class BusinessRules {
  BusinessRules._();

  static const int wrappingFee = 25000;
  static const int baseShippingFee = 15000;
  static const int includedShippingDistanceKm = 10;
  static const int additionalShippingFeePerKm = 5000;
  static const int maxGreetingCharacters = 150;

  static int calculateCustomBouquetPrice(Iterable<FlowerSelection> selections) {
    final items = selections.toList(growable: false);
    if (items.isEmpty) {
      throw const BusinessRuleException(
        code: 'EMPTY_CUSTOM_BOUQUET',
        message: 'Pilih minimal satu jenis bunga untuk buket custom.',
      );
    }

    var flowerTotal = 0;
    for (final item in items) {
      if (item.stems <= 0) {
        throw const BusinessRuleException(
          code: 'INVALID_STEM_QUANTITY',
          message: 'Jumlah tangkai setiap bunga harus lebih dari 0.',
        );
      }
      if (item.pricePerStem < 0) {
        throw const BusinessRuleException(
          code: 'INVALID_FLOWER_PRICE',
          message: 'Harga per tangkai tidak boleh negatif.',
        );
      }
      flowerTotal += item.stems * item.pricePerStem;
    }

    return flowerTotal + wrappingFee;
  }

  static int calculateShippingFee(double distanceKm) {
    if (!distanceKm.isFinite || distanceKm < 0) {
      throw const BusinessRuleException(
        code: 'INVALID_DELIVERY_DISTANCE',
        message: 'Jarak pengiriman harus berupa angka nol atau lebih.',
      );
    }

    final extraKm = math.max(
      0,
      (distanceKm - includedShippingDistanceKm).ceil(),
    );
    return baseShippingFee + (extraKm * additionalShippingFeePerKm);
  }

  static void validateDeliverySchedule({
    required ArrangementType type,
    required DateTime deliveryAt,
    required DateTime now,
  }) {
    final minimumDeliveryAt = now.add(
      Duration(hours: type.minimumLeadTimeHours),
    );

    if (deliveryAt.isBefore(minimumDeliveryAt)) {
      throw BusinessRuleException(
        code: 'INSUFFICIENT_LEAD_TIME',
        message:
            '${type.displayName} harus dipesan minimal ${type.minimumLeadTimeHours} jam sebelum waktu pengiriman.',
      );
    }
  }

  static int greetingCharacterCount(String greeting) =>
      greeting.characters.length;

  static void validateGreeting(String greeting) {
    final characterCount = greetingCharacterCount(greeting);
    if (characterCount > maxGreetingCharacters) {
      throw const BusinessRuleException(
        code: 'GREETING_TOO_LONG',
        message: 'Kartu ucapan maksimal 150 karakter.',
      );
    }
  }

  static void validateOrderDraft({
    required ArrangementType type,
    required DateTime deliveryAt,
    required DateTime now,
    required String greeting,
  }) {
    validateDeliverySchedule(type: type, deliveryAt: deliveryAt, now: now);
    validateGreeting(greeting);
  }
}
