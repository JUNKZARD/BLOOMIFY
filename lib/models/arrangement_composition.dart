import 'arrangement.dart';

class ArrangementFlowerInput {
  const ArrangementFlowerInput({
    required this.flowerId,
    required this.stemsPerUnit,
  });

  final int flowerId;
  final int stemsPerUnit;
}

class ArrangementFlowerItem {
  const ArrangementFlowerItem({
    required this.arrangementId,
    required this.flowerId,
    required this.flowerName,
    required this.stemsPerUnit,
    this.unit = 'tangkai',
    this.flowerIsActive = true,
  });

  final int arrangementId;
  final int flowerId;
  final String flowerName;
  final int stemsPerUnit;
  final String unit;
  final bool flowerIsActive;

  factory ArrangementFlowerItem.fromMap(Map<String, Object?> map) =>
      ArrangementFlowerItem(
        arrangementId: (map['arrangement_id'] as num).toInt(),
        flowerId: (map['flower_id'] as num).toInt(),
        flowerName: (map['flower_name'] as String?) ?? '',
        stemsPerUnit: (map['stems_per_unit'] as num).toInt(),
        unit: (map['unit'] as String?) ?? 'tangkai',
        flowerIsActive: map['flower_is_active'] == null
            ? true
            : (map['flower_is_active'] as num).toInt() == 1,
      );

  Map<String, Object?> toMap() => {
    'arrangement_id': arrangementId,
    'flower_id': flowerId,
    'stems_per_unit': stemsPerUnit,
  };
}

class ArrangementDetail {
  const ArrangementDetail({
    required this.arrangement,
    required this.composition,
  });

  final Arrangement arrangement;
  final List<ArrangementFlowerItem> composition;
}
