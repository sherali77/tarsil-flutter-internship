import 'dart:convert';

import 'package:inevntory_management/data/services/api_service.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/data/services/sync_queue_service.dart';
import 'package:inevntory_management/models/item.dart';

class SyncService {
  final _queueService = SyncQueueService();
  final _apiService = ApiService();
  final _databaseService = DatabaseService.instance;

  Future<void> syncPendingItems() async {
    final pendingOps = await _queueService.getPendingOp();

    for (final op in pendingOps) {
      try {
        if (op.operation == 'delete') {
          await _apiService.deleteItem(op.remoteId!);
          await _queueService.editQueue(id: op.id!, status: 'done');
          continue;
        }

        if (op.payload == null) {
          throw Exception('Payload is null');
        }

        final data = jsonDecode(op.payload!);
        final item = Item.fromDbmap(data);
        
        if (op.operation == 'create') {
          final remoteItem = await _apiService.addItem(item);
          final syncedItem = item.copyWith(
            remoteId: remoteItem.remoteId,
            syncStatus: 'synced',
          );
          await _databaseService.updateItem(syncedItem);
        } else if (op.operation == 'update') {
          final localItem = await _databaseService.getItemById(op.localId);

          final effRemoteId = op.remoteId ?? localItem?.remoteId;

          if (effRemoteId == null) {
            throw Exception('Remote id is null');
          }
          final itemUp = item.copyWith(remoteId: effRemoteId);
          final remoteItem = await _apiService.updateItem(itemUp);
          final syncedItem = item.copyWith(
            remoteId: remoteItem.remoteId,
            syncStatus: 'synced',
          );

          await _databaseService.updateItem(syncedItem);
        }
        await _queueService.editQueue(id: op.id!, status: 'done');
      } catch (e) {
        await _queueService.editQueue(
          id: op.id!,
          status: 'failed',
          lastError: e.toString(),
        );
        if (op.operation != 'delete') {
          final localItem = await _databaseService.getItemById(op.localId);
          if (localItem != null) {
            await _databaseService.updateItem(
              localItem.copyWith(syncStatus: 'failed'),
            );
          }
        }
      }
    }
  }
}
