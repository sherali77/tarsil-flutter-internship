
class SyncQueueModel {
  final int? id;
  final String localId;
  final String? remoteId;
  final String operation;
  final String? payload;
  final String status;
  final DateTime createdAt;
  final String? lastError;

  SyncQueueModel({
    this.id,
    required this.localId,
    this.remoteId,
    required this.operation,
    this.payload,
    this.status = 'pending',
    DateTime? createdAt,
    this.lastError,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'localId': localId,
      'remoteId': remoteId,
      'operation': operation,
      'payload': payload,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
      'lastError': lastError,
    };
  }

  factory SyncQueueModel.fromMap(Map<String, dynamic> map) {
    return SyncQueueModel(
      id: map['id'] as int?,
      localId: map['localId'].toString(),
      remoteId: map['remoteId']?.toString(),
      operation: map['operation'].toString(),
      payload: map['payload']?.toString(),
      status: map['status'] ?? 'pending',
      createdAt: DateTime.parse(map['createdAt'].toString()),
      lastError: map['lastError']?.toString(),
    );
  }
}
