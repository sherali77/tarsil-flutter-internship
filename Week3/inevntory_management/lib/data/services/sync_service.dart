import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/api_service.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/data/services/sync_queue_service.dart';
import 'package:inevntory_management/models/item.dart';

class SyncService {
  final _queueService = SyncQueueService();
  final _apiService = ApiService();
  final _databaseService = DatabaseService.instance;
  bool _isSyncing = false;

  Future<void> syncPendingItems() async {
    if (_isSyncing) return;
    _isSyncing = true;
    Object? firstError;

    try {
      final pendingOps = await _queueService.getPendingOp();
      for (final op in pendingOps) {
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
                  'Remote item not found for delete, marking as done for op id=${op.id}');
            }
            await _queueService.editQueue(id: op.id!, status: 'done');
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
            final db = await _databaseService.database;
            await db.transaction((txn) async {
              await _queueService.editQueue(
                id: op.id!,
                status: 'done',
                executor: txn,
              );
              final currentLocal = await _databaseService.getItemById(
                op.localId,
                executor: txn,
              );
              if (currentLocal != null) {
                final hasMore = await _queueService.pendingOpsForLocalId(
                  op.localId,
                  executor: txn,
                );
                await _databaseService.updateItem(
                  currentLocal.copyWith(
                    remoteId: remoteItem.remoteId,
                    syncStatus: hasMore ? 'pending' : 'synced',
                  ),
                  executor: txn,
                );
              }
            });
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
            final db = await _databaseService.database;
            await db.transaction((txn) async {
              await _queueService.editQueue(
                id: op.id!,
                status: 'done',
                executor: txn,
              );
              final currentLocal = await _databaseService.getItemById(
                op.localId,
                executor: txn,
              );
              if (currentLocal != null) {
                final hasMore = await _queueService.pendingOpsForLocalId(
                  op.localId,
                  executor: txn,
                );
                await _databaseService.updateItem(
                  currentLocal.copyWith(
                    remoteId: remoteItem.remoteId ?? remoteId,
                    syncStatus: hasMore ? 'pending' : 'synced',
                  ),
                  executor: txn,
                );
              }
            });
          } else {
            throw Exception('Unknown operation: ${op.operation}');
          }
        } catch (e) {
          if (firstError == null) {
            firstError = e;
          }
          bool isOffline = false;
          if (e is NetworkException) {
            isOffline = true;
          } else if (e is TimeOutException) {
            isOffline = true;
          }
          String newStatus;
          if (isOffline) {
            newStatus = 'pending';
          } else {
            newStatus = 'failed';
          }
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
          if (isOffline) {
            break;
          }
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
