class HandOverModel {
  String id;
  String itemLocalId;
  String recepientName;
  String signatureBase64;
  DateTime createdAt;
  double latitude;
  double longitude;
  String syncStatus;

  HandOverModel({
    required this.id,
    required this.itemLocalId,
    required this.recepientName,
    required this.signatureBase64,
    this.syncStatus = "pending",
    required this.latitude,
    required this.longitude,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  HandOverModel copyWith({
    String? id,
    String? itemLocalId,
    String? recepientName,
    String? signatureBase64,
    String? syncStatus,
    double? latitude,
    double? longitude,
    DateTime? createdAt,
  }) {
    return HandOverModel(
      id: id ?? this.id,
      itemLocalId: itemLocalId ?? this.itemLocalId,
      recepientName: recepientName ?? this.recepientName,
      signatureBase64: signatureBase64 ?? this.signatureBase64,
      syncStatus: syncStatus ?? this.syncStatus,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toHandOverMap() => {
    'id': id,
    'itemLocalId': itemLocalId,
    'recepientName': recepientName,
    'signatureBase64': signatureBase64,
    'syncStatus': syncStatus,
    'latitude': latitude,
    'longitude': longitude,
    'createdAt': createdAt.toIso8601String(),
  };
  factory HandOverModel.fromHandOverMap(Map<String, dynamic> map) {
    return HandOverModel(
      id: map['id']?.toString() ?? '',
      itemLocalId: map['itemLocalId']?.toString() ?? '',
      recepientName: map['recepientName']?.toString() ?? '',
      signatureBase64: map['signatureBase64']?.toString() ?? '',
      syncStatus: map['syncStatus']?.toString() ?? 'pending',
      latitude: map['latitude'] as double? ?? 0.0,
      longitude: map['longitude'] as double? ?? 0.0,
      createdAt: DateTime.parse(map['createdAt'].toString()),
    );
  }
}
