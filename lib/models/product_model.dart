import '../utils/parsing.dart';

class Product {
  final int id;
  final String code;
  final String name;
  final String category;
  final String unit;
  final double salePrice;
  final double wholesalePrice;
  final double purchasePrice;
  final double currentStock;
  final bool isRetail;
  final bool isWholesale;
  final String? image;

  /// Only present when the request was made with `?customer_id=` - the
  /// server-resolved price for that customer's group.
  final double? price;
  final String? priceField;

  Product({
    required this.id,
    required this.code,
    required this.name,
    this.category = '',
    this.unit = 'piece',
    this.salePrice = 0,
    this.wholesalePrice = 0,
    this.purchasePrice = 0,
    this.currentStock = 0,
    this.isRetail = true,
    this.isWholesale = true,
    this.image,
    this.price,
    this.priceField,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: asInt(json['id']),
      code: asString(json['code']),
      name: asString(json['name']),
      category: asString(json['category']),
      unit: asString(json['unit'], 'piece'),
      salePrice: asDouble(json['sale_price']),
      wholesalePrice: asDouble(json['wholesale_price']),
      purchasePrice: asDouble(json['purchase_price']),
      currentStock: asDouble(json['current_stock']),
      isRetail: asBool(json['is_retail'], true),
      isWholesale: asBool(json['is_wholesale'], true),
      image: json['image']?.toString(),
      price: json['price'] != null ? asDouble(json['price']) : null,
      priceField: json['price_field']?.toString(),
    );
  }

  /// Best price to default a sale-item row to: the server-resolved price
  /// when available (customer-scoped fetch), otherwise the retail price.
  double get effectivePrice => price ?? salePrice;

  bool get inStock => currentStock > 0;
}
