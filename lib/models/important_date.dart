class ImportantDate {
  const ImportantDate({
    this.id,
    required this.customerId,
    required this.title,
    required this.date,
    this.note,
  });

  final int? id;
  final int customerId;
  final String title;
  final DateTime date;
  final String? note;

  factory ImportantDate.fromMap(Map<String, Object?> map) => ImportantDate(
    id: map['id'] as int?,
    customerId: (map['customer_id'] as num).toInt(),
    title: map['title'] as String,
    date: DateTime.fromMillisecondsSinceEpoch((map['date_at'] as num).toInt()),
    note: map['note'] as String?,
  );

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId && id != null) 'id': id,
    'customer_id': customerId,
    'title': title,
    'date_at': date.millisecondsSinceEpoch,
    'note': note,
  };
}
