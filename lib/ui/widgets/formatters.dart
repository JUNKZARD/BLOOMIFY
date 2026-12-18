String formatRupiah(int amount) {
  final isNegative = amount < 0;
  final digits = amount.abs().toString();
  final buffer = StringBuffer();

  for (var i = 0; i < digits.length; i++) {
    final reverseIndex = digits.length - i;
    buffer.write(digits[i]);
    if (reverseIndex > 1 && reverseIndex % 3 == 1) {
      buffer.write('.');
    }
  }

  return '${isNegative ? '-' : ''}Rp$buffer';
}

final _monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String _twoDigits(int n) => n.toString().padLeft(2, '0');

String formatDate(DateTime date) {
  final monthName = _monthNames[date.month - 1];
  return '${_twoDigits(date.day)} $monthName ${date.year}';
}

String formatDateTime(DateTime dateTime) {
  final monthName = _monthNames[dateTime.month - 1];
  return '${_twoDigits(dateTime.day)} $monthName ${dateTime.year}, ${_twoDigits(dateTime.hour)}:${_twoDigits(dateTime.minute)}';
}
