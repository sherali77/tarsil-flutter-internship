class HandOverModel {
  String id;
  String itemLocalId;
  String recepientName;
  String signatureBase64;
  DateTime createdAt;
  double? latitude;
  double? longitude;
  double? acuracymeters;
  String? remoteId;
  String? lastError;
  String syncStatus;

  HandOverModel({
    required this.id,
    required this.itemLocalId,
    required this.recepientName,
    required this.signatureBase64,
    this.syncStatus = "pending",
    required this.latitude,
    required this.longitude,
    required this.remoteId,
    required this.lastError,
    required this.acuracymeters,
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
    double? acuracymeters,
    String? remoteId,
    String? lastError,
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
      remoteId: remoteId ?? this.remoteId,
      lastError: lastError ?? this.lastError,
      acuracymeters: acuracymeters ?? this.acuracymeters,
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
    'remoteId': remoteId,
    'lastError': lastError,
    'acuracymeters': acuracymeters,
    'createdAt': createdAt.toIso8601String(),
  };
  factory HandOverModel.fromHandOverMap(Map<String, dynamic> map) {
    return HandOverModel(
      id: map['id']?.toString() ?? '',
      itemLocalId: map['itemLocalId']?.toString() ?? '',
      recepientName: map['recepientName']?.toString() ?? '',
      signatureBase64: map['signatureBase64']?.toString() ?? '',
      syncStatus: map['syncStatus']?.toString() ?? 'pending',
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      remoteId: map['remoteId']?.toString(),
      lastError: map['lastError']?.toString(),
      acuracymeters: (map['acuracymeters'] as num?)?.toDouble(),
      createdAt: DateTime.parse(map['createdAt'].toString()),
    );
  }

  factory HandOverModel.fromApimap(
    Map<String, dynamic> map, {
    required String itemLocalId,
  }) {
    double? number(Object? value) => double.tryParse(value?.toString() ?? '');
    return HandOverModel(
      id: map['clientId']?.toString() ?? '',
      itemLocalId: itemLocalId,
      recepientName: map['recipientName']?.toString() ?? '',
      signatureBase64: map['signatureBase64']?.toString() ?? '',
      syncStatus: 'synced',
      latitude: number(map['latitude']),
      longitude: number(map['longitude']),
      acuracymeters: number(map['accuracyMeters']),
      remoteId: map['id']?.toString(),
      lastError: null,
      createdAt: DateTime.tryParse(map['createdAt']?.toString() ?? ''),
    );
  }

  Map<String, dynamic> toApimap({required String itemRemoteId}) => {
    'clientId': id,
    'itemRemoteId': itemRemoteId,
    'recipientName': recepientName,
    'latitude': latitude,
    'longitude': longitude,
    'accuracyMeters': acuracymeters,
    'signatureBase64': signatureBase64,
    'createdAt': createdAt.toIso8601String(),
  };
}
