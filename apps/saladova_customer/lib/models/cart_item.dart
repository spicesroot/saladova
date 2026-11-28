class CartItem {
  final String id;
  final String name;
  final double price;
  int quantity;
  final String image;
  final String tag;
  final String? subtitle;
  final bool isByos;
  final Map<String, dynamic>? byosSummary;
  final List<String>? customizedAddOns;
  final double? basePrice;
  final double? extraPrice;

  CartItem({
    required this.id,
    required this.name,
    required this.price,
    this.quantity = 1,
    required this.image,
    required this.tag,
    this.subtitle,
    this.isByos = false,
    this.byosSummary,
    this.customizedAddOns,
    this.basePrice,
    this.extraPrice,
  });

  double get total => price * quantity;
}
