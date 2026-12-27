class CartItem {
  final int id;
  final String name;
  final double price;
  final int maxStock;
  final bool isBundle;
  int qty;

  CartItem({
    required this.id,
    required this.name,
    required this.price,
    required this.maxStock,
    required this.isBundle,
    this.qty = 1,
  });

  double get subtotal => price * qty;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'price': price,
    'maxStock': maxStock,
    'isBundle': isBundle,
    'qty': qty,
  };

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
    id: (json['id'] as num).toInt(),
    name: json['name'].toString(),
    price: (json['price'] as num).toDouble(),
    maxStock: (json['maxStock'] as num).toInt(),
    isBundle: json['isBundle'] == true,
    qty: (json['qty'] as num).toInt(),
  );
}
