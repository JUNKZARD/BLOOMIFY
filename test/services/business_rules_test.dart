import 'package:flutter_test/flutter_test.dart';
import 'package:bloomify/services/business_rules.dart';
import 'package:bloomify/models/arrangement_type.dart';
import 'package:bloomify/models/business_rule_exception.dart';
import 'package:bloomify/models/flower_selection.dart';

void main() {
  group('BusinessRules.calculateCustomBouquetPrice', () {
    test('12 mawar x Rp10.000 + wrapping menghasilkan Rp145.000', () {
      final price = BusinessRules.calculateCustomBouquetPrice([
        const FlowerSelection(
          flowerId: 1,
          flowerName: 'Mawar',
          stems: 12,
          pricePerStem: 10000,
        ),
      ]);

      expect(price, 145000);
    });

    test('menolak buket custom tanpa pilihan bunga', () {
      expect(
        () => BusinessRules.calculateCustomBouquetPrice([]),
        throwsA(isA<BusinessRuleException>()),
      );
    });

    test('menolak jumlah tangkai nol', () {
      expect(
        () => BusinessRules.calculateCustomBouquetPrice([
          const FlowerSelection(
            flowerId: 1,
            flowerName: 'Mawar',
            stems: 0,
            pricePerStem: 10000,
          ),
        ]),
        throwsA(isA<BusinessRuleException>()),
      );
    });
  });

  group('BusinessRules.calculateShippingFee', () {
    test('jarak 10 km dikenakan Rp15.000', () {
      expect(BusinessRules.calculateShippingFee(10), 15000);
    });

    test('jarak 13 km dikenakan Rp30.000', () {
      expect(BusinessRules.calculateShippingFee(13), 30000);
    });

    test('jarak 10,1 km dibulatkan ke atas menjadi tambahan 1 km', () {
      expect(BusinessRules.calculateShippingFee(10.1), 20000);
    });

    test('menolak jarak negatif', () {
      expect(
        () => BusinessRules.calculateShippingFee(-1),
        throwsA(isA<BusinessRuleException>()),
      );
    });
  });

  group('BusinessRules.validateDeliverySchedule', () {
    final now = DateTime(2026, 12, 17, 10);

    test('buket tepat 4 jam sebelumnya diterima', () {
      expect(
        () => BusinessRules.validateDeliverySchedule(
          type: ArrangementType.bouquet,
          deliveryAt: now.add(const Duration(hours: 4)),
          now: now,
        ),
        returnsNormally,
      );
    });

    test('buket 3 jam sebelumnya ditolak', () {
      expect(
        () => BusinessRules.validateDeliverySchedule(
          type: ArrangementType.bouquet,
          deliveryAt: now.add(const Duration(hours: 3)),
          now: now,
        ),
        throwsA(isA<BusinessRuleException>()),
      );
    });

    test('bunga meja tepat 4 jam sebelumnya diterima', () {
      expect(
        () => BusinessRules.validateDeliverySchedule(
          type: ArrangementType.tableFlower,
          deliveryAt: now.add(const Duration(hours: 4)),
          now: now,
        ),
        returnsNormally,
      );
    });

    test('papan ucapan 8 jam sebelumnya ditolak', () {
      expect(
        () => BusinessRules.validateDeliverySchedule(
          type: ArrangementType.congratulatoryBoard,
          deliveryAt: now.add(const Duration(hours: 8)),
          now: now,
        ),
        throwsA(isA<BusinessRuleException>()),
      );
    });

    test('papan ucapan tepat 24 jam sebelumnya diterima', () {
      expect(
        () => BusinessRules.validateDeliverySchedule(
          type: ArrangementType.congratulatoryBoard,
          deliveryAt: now.add(const Duration(hours: 24)),
          now: now,
        ),
        returnsNormally,
      );
    });
  });

  group('BusinessRules.validateGreeting', () {
    test('150 karakter diterima', () {
      expect(() => BusinessRules.validateGreeting('a' * 150), returnsNormally);
    });

    test('160 karakter ditolak', () {
      expect(
        () => BusinessRules.validateGreeting('a' * 160),
        throwsA(isA<BusinessRuleException>()),
      );
    });

    test('menghitung emoji sebagai karakter yang terlihat', () {
      expect(BusinessRules.greetingCharacterCount('🌸' * 150), 150);
    });
  });
}
