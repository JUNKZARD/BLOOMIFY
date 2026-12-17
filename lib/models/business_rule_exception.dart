class BusinessRuleException implements Exception {
  const BusinessRuleException({required this.code, required this.message});

  final String code;
  final String message;

  @override
  String toString() => 'BusinessRuleException($code): $message';
}
