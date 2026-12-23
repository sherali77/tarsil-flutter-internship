class Item {
  final String localId;
  final String? remoteId;
  final String name;
  final String sku;
  final double price;
  final int stock;
  final DateTime updatedAt;
  final String syncStatus;

  Item({
    required this.localId,
    this.remoteId,
    required this.name,
    required this.price,
    required this.sku,
    required this.stock,
    this.syncStatus = "pending",
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  Item copyWith({
    String? localId,
    String? remoteId,
    String? name,
    String? sku,
    double? price,
    int? stock,
    DateTime? updatedAt,
    String? syncStatus,
  }) {
    return Item(
      localId: localId ?? this.localId,
      remoteId: remoteId ?? this.remoteId,
      name: name ?? this.name,
      price: price ?? this.price,
      sku: sku ?? this.sku,
      stock: stock ?? this.stock,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toApimap() => {
    'clientId': localId,
    'name': name,
    'sku': sku,
    'price': price,
    'stock': stock,
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory Item.fromApimap(Map<String, dynamic> map, {required String localId}) {
    final name = map['name']?.toString().trim();
    final sku = map['sku']?.toString().trim();
    final price = num.tryParse(map['price']?.toString() ?? '');
    final stock = num.tryParse(map['stock']?.toString() ?? '');
    if (name == null ||
        name.isEmpty ||
        sku == null ||
        sku.isEmpty ||
        price == null ||
        stock == null) {
      throw FormatException('Invalid item record: $map');
    }
    return Item(
      localId: localId,
      remoteId: (map['id'] ?? map['localId'])?.toString(),
      name: name,
      sku: sku,
      price: price.toDouble(),
      stock: stock.toInt(),
      updatedAt: DateTime.tryParse(map['updatedAt']?.toString() ?? ''),
    );
  }
  Map<String, dynamic> toDbmap() => {
    'localId': localId,
    'remoteId': remoteId,
    'name': name,
    'sku': sku,
    'price': price,
    'stock': stock,
    'updatedAt': updatedAt.toIso8601String(),
    'syncStatus': syncStatus,
  };
  factory Item.fromDbmap(Map<String, dynamic> map) {
    return Item(
      localId: map['localId'].toString(),
      remoteId: map['remoteId']?.toString(),
      name: map['name'],
      sku: map['sku'],
      price: (map['price'] as num).toDouble(),
      stock: (map['stock'] as num).toInt(),
      updatedAt: DateTime.parse(map['updatedAt'].toString()),
      syncStatus: map['syncStatus'] ?? 'pending',
    );
  }
}
