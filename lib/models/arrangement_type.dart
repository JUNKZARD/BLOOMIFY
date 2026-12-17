enum ArrangementType {
  bouquet,
  tableFlower,
  congratulatoryBoard;

  String get dbValue => switch (this) {
    ArrangementType.bouquet => 'bouquet',
    ArrangementType.tableFlower => 'table_flower',
    ArrangementType.congratulatoryBoard => 'congratulatory_board',
  };

  int get minimumLeadTimeHours => switch (this) {
    ArrangementType.bouquet => 4,
    ArrangementType.tableFlower => 4,
    ArrangementType.congratulatoryBoard => 24,
  };

  String get displayName => switch (this) {
    ArrangementType.bouquet => 'Buket',
    ArrangementType.tableFlower => 'Bunga meja',
    ArrangementType.congratulatoryBoard => 'Papan ucapan',
  };

  static ArrangementType fromDb(String value) => switch (value) {
    'bouquet' => ArrangementType.bouquet,
    'table_flower' => ArrangementType.tableFlower,
    'congratulatory_board' => ArrangementType.congratulatoryBoard,
    _ => throw ArgumentError('Tipe rangkaian tidak dikenal: $value'),
  };
}
