class FlowerSelection {
  const FlowerSelection({
    required this.flowerId,
    required this.flowerName,
    required this.stems,
    required this.pricePerStem,
  });

  final int flowerId;
  final String flowerName;
  final int stems;
  final int pricePerStem;

  int get subtotal => stems * pricePerStem;
}
