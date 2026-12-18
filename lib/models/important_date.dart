enum ImportantDateType {
  birthday('birthday', 'Birthday'),
  anniversary('anniversary', 'Anniversary'),
  custom('custom', 'Custom');

  const ImportantDateType(this.dbValue, this.displayName);

  final String dbValue;
  final String displayName;

  bool get defaultsToRecurring => this != ImportantDateType.custom;

  static ImportantDateType fromDb(String value) {
    return values.firstWhere(
      (type) => type.dbValue == value,
      orElse: () => ImportantDateType.custom,
    );
  }
}

class ImportantDate {
  const ImportantDate({
    this.id,
    required this.customerId,
    this.eventType = ImportantDateType.custom,
    required this.title,
    required this.date,
    this.note,
    bool? isRecurringYearly,
    this.isActive = true,
    this.createdAt,
    this.customerName,
  }) : isRecurringYearly =
           isRecurringYearly ?? eventType != ImportantDateType.custom;

  final int? id;
  final int customerId;
  final ImportantDateType eventType;
  final String title;

  /// Tanggal penting; komponen jam dinormalisasi saat disimpan/dibandingkan.
  final DateTime date;
  final String? note;
  final bool isRecurringYearly;
  final bool isActive;
  final DateTime? createdAt;

  /// Nama pelanggan hasil JOIN (tidak disimpan di tabel important_dates).
  final String? customerName;

  factory ImportantDate.fromMap(Map<String, Object?> map) {
    final eventType = map['event_type'] == null
        ? ImportantDateType.custom
        : ImportantDateType.fromDb(map['event_type'] as String);
    return ImportantDate(
      id: map['id'] as int?,
      customerId: (map['customer_id'] as num).toInt(),
      eventType: eventType,
      title: map['title'] as String,
      date: DateTime.fromMillisecondsSinceEpoch(
        (map['date_at'] as num).toInt(),
      ),
      note: map['note'] as String?,
      isRecurringYearly: map['is_recurring'] == null
          ? eventType.defaultsToRecurring
          : (map['is_recurring'] as num).toInt() == 1,
      isActive: map['is_active'] == null
          ? true
          : (map['is_active'] as num).toInt() == 1,
      createdAt: map['created_at'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(
              (map['created_at'] as num).toInt(),
            ),
      customerName: map['customer_name'] as String?,
    );
  }

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId && id != null) 'id': id,
    'customer_id': customerId,
    'event_type': eventType.dbValue,
    'title': title,
    'date_at': date.millisecondsSinceEpoch,
    'note': note,
    'is_recurring': isRecurringYearly ? 1 : 0,
    'is_active': isActive ? 1 : 0,
    'created_at': (createdAt ?? DateTime.now()).millisecondsSinceEpoch,
  };

  ImportantDate copyWith({
    int? id,
    int? customerId,
    ImportantDateType? eventType,
    String? title,
    DateTime? date,
    String? note,
    bool? isRecurringYearly,
    bool? isActive,
    DateTime? createdAt,
    String? customerName,
  }) {
    return ImportantDate(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      eventType: eventType ?? this.eventType,
      title: title ?? this.title,
      date: date ?? this.date,
      note: note ?? this.note,
      isRecurringYearly: isRecurringYearly ?? this.isRecurringYearly,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      customerName: customerName ?? this.customerName,
    );
  }
}
