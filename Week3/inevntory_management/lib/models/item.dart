class Item {
  final String? id;
  final String name;
  final String sku;
  final int price;
  final int stock;
  final DateTime updatedAt;
  final String syncStatus;

  Item({
    required this.id,
    required this.name,
    required this.price,
    required this.sku,
    required this.stock,
    required this.syncStatus,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  Item copywith({
    String? id,
    String? name,
    String? sku,
    int? price,
    int? stock,
    DateTime? updatedAt,
    String? syncStatus,
  }) {
    return Item(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      sku: sku ?? this.sku,
      stock: stock ?? this.stock,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> tomap() => {
    'id': id,
    'name': name,
    'sku': sku,
    'price': price,
    'stock': stock,
    'updatedAt': updatedAt.toIso8601String(),
    'syncStatus': syncStatus,
  };

  factory Item.frommap(Map<String, dynamic> map) => Item(
  id: map['id']?.toString(),
  name: map['name'],
  price: (map['price'] as num).toInt(),
  sku: map['sku'],
  stock: (map['stock'] as num).toInt(),
  updatedAt: map['updatedAt'] == null
      ? DateTime.now()
      : map['updatedAt'] is num
          ? DateTime.fromMillisecondsSinceEpoch(
              (map['updatedAt'] as num).toInt() * 1000,
            )
          : DateTime.parse(map['updatedAt'].toString()),
  syncStatus: map['syncStatus'],
);
}
