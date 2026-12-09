import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/api_service.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/data/services/sync_queue_service.dart';
import 'package:inevntory_management/models/item.dart';

class SyncService {
  final SyncQueueService _queueService;
  final ApiService _apiService;
  final DatabaseService _databaseService;
  SyncService({
    required SyncQueueService queue,
    required ApiService api,
    required DatabaseService db,
  }) : _queueService = queue,
       _apiService = api,
       _databaseService = db;
  bool _isSyncing = false;

  Future<void> syncPendingItems() async {
    if (_isSyncing) return;
    _isSyncing = true;
    Object? firstError;

    try {
      final pendingOps = await _queueService.getPendingOp();
      final failedLocalIds = <String>{};
      for (final op in pendingOps) {
        if (failedLocalIds.contains(op.localId)) continue;
        try {
          await _queueService.editQueue(id: op.id!, status: 'syncing');

          if (op.operation == 'delete') {
            final remoteId = op.remoteId;
            if (remoteId == null || remoteId.isEmpty) {
              throw Exception('Remote id is missing for delete');
            }
            try {
              await _apiService.deleteItem(remoteId);
            } on NotFoundException {
              debugPrint(
                'Remote item not found for delete, marking as done for op id=${op.id}',
              );
            }
            await _queueService.deleteOp(op.id!);
            continue;
          }

          if (op.payload == null) {
            throw Exception('Payload is null');
          }

          final data = jsonDecode(op.payload!);
          final queuedItem = Item.fromDbmap(data);

          if (op.operation == 'create') {
            final localBefore = await _databaseService.getItemById(op.localId);
            if (localBefore != null) {
              await _databaseService.updateItem(
                localBefore.copyWith(syncStatus: 'syncing'),
              );
            }
            final remoteItem = await _apiService.addItem(queuedItem);
            await _databaseService.completeSyncedOp(
              op,
              remoteId: remoteItem.remoteId,
            );
          } else if (op.operation == 'update') {
            final localItem = await _databaseService.getItemById(op.localId);
            String? remoteId;
            if (op.remoteId != null && op.remoteId!.isNotEmpty) {
              remoteId = op.remoteId;
            } else if (localItem != null &&
                localItem.remoteId != null &&
                localItem.remoteId!.isNotEmpty) {
              remoteId = localItem.remoteId;
            }

            if (remoteId == null || remoteId.isEmpty) {
              throw Exception('Remote id is missing for update');
            }

            if (localItem != null) {
              await _databaseService.updateItem(
                localItem.copyWith(syncStatus: 'syncing'),
              );
            }

            final itemToSync = queuedItem.copyWith(remoteId: remoteId);
            final remoteItem = await _apiService.updateItem(itemToSync);
            await _databaseService.completeSyncedOp(
              op,
              remoteId: remoteItem.remoteId ?? remoteId,
            );
          } else {
            throw Exception('Unknown operation: ${op.operation}');
          }
        } catch (e) {
          firstError ??= e;
          final isOffline = e is NetworkException || e is TimeOutException;
          final newStatus = isOffline ? 'pending' : 'failed';
          await _queueService.editQueue(
            id: op.id!,
            status: newStatus,
            lastError: isOffline ? null : e.toString(),
          );
          if (op.operation != 'delete') {
            final localItem = await _databaseService.getItemById(op.localId);
            if (localItem != null) {
              await _databaseService.updateItem(
                localItem.copyWith(syncStatus: newStatus),
              );
            }
          }
          if (isOffline) break;
          failedLocalIds.add(op.localId);
        }
      }
      if (firstError != null) {
        throw firstError;
      }
    } finally {
      _isSyncing = false;
    }
  }
}
