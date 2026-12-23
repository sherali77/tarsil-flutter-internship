import 'dart:convert';

import 'package:inevntory_management/models/item.dart';

class SyncQueueModel {
  final int? id;
  final String localId;
  final String? remoteId;
  final String operation;
  final String? payload;
  final String status;
  final DateTime createdAt;
  final String? lastError;
  final String entityType;

  SyncQueueModel({
    this.id,
    required this.localId,
    this.remoteId,
    required this.operation,
    this.payload,
    this.status = 'pending',
    this.entityType = 'item',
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
      'entityType': entityType,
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
      entityType: map['entityType']?.toString() ?? 'item',
      status: map['status'] ?? 'pending',
      createdAt: DateTime.parse(map['createdAt'].toString()),
      lastError: map['lastError']?.toString(),
    );
  }
  Item toItem() {
    try {
      final map = jsonDecode(payload ?? '{}') as Map<String, dynamic>;
      return Item(
        localId: localId,
        remoteId: remoteId,
        name: map['name']?.toString() ?? 'Unknown',
        sku: map['sku']?.toString() ?? 'Unknown',
        price: (map['price'] as num?)?.toDouble() ?? 0.0,
        stock: (map['stock'] as num?)?.toInt() ?? 0,
        syncStatus: status,
      );
    } catch (_) {
      return Item(
        localId: localId,
        remoteId: remoteId,
        name: 'Unknown',
        sku: 'Unknown',
        price: 0.0,
        stock: 0,
        syncStatus: status,
      );
    }
  }
}
