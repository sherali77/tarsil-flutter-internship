import 'dart:convert';

import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/api_service.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/data/services/sync_queue_service.dart';
import 'package:inevntory_management/data/services/sync_service.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:inevntory_management/models/queue_model.dart';
import 'package:uuid/uuid.dart';

class ItemRepo {
  final SyncQueueService _queueService = SyncQueueService();
  final ApiService _apiService = ApiService();
  final SyncService syncService = SyncService();

  Future<List<Item>> getAllItems() async {
    try {
      return await DatabaseService.instance.getAllItems();
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to retrieve items",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> addItem(Item item) async {
    try {
      final queueItem = SyncQueueModel(
        localId: item.localId,
        remoteId: item.remoteId,
        operation: 'create',
        payload: jsonEncode(item.toDbmap()),
      );
      final db = await DatabaseService.instance.database;
      await db.transaction((txn) async {
        final exists = await DatabaseService.instance.skuExists(
          item.sku,
          executor: txn,
        );
        if (exists) {
          throw ConflictExceptions(message: 'SKU already exists');
        }
        await DatabaseService.instance.addItem(item, executor: txn);
        await _queueService.addtoQueue(queueItem, executor: txn);
      });
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to add item",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<Item?> getItemById(String id) async {
    try {
      return await DatabaseService.instance.getItemById(id);
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to get item",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> updateItem(Item item) async {
    try {
      final pendingItem = item.copyWith(syncStatus: 'pending');

      final queueItem = SyncQueueModel(
        localId: pendingItem.localId,
        remoteId: pendingItem.remoteId,
        operation: 'update',
        payload: jsonEncode(pendingItem.toDbmap()),
      );

      final db = await DatabaseService.instance.database;

      await db.transaction((txn) async {
        final exists = await DatabaseService.instance.skuExists(
          pendingItem.sku,
          excludeLocalId: pendingItem.localId,
          executor: txn,
        );

        if (exists) {
          throw ConflictExceptions(message: 'SKU already exists');
        }
        await DatabaseService.instance.updateItem(pendingItem, executor: txn);
        await _queueService.deletePendingUpdates(
          pendingItem.localId,
          executor: txn,
        );
        await _queueService.addtoQueue(queueItem, executor: txn);
      });
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to update item",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> deleteItem(String localId) async {
    try {
      final db = await DatabaseService.instance.database;

      await db.transaction((txn) async {
        final item = await DatabaseService.instance.getItemById(
          localId,
          executor: txn,
        );
        if (item == null) {
          throw UnexpectedExeption(message: 'Item not found');
        }
        final queueItem = SyncQueueModel(
          localId: item.localId,
          remoteId: item.remoteId,
          operation: 'delete',
          payload: jsonEncode(item.toDbmap()),
          status: 'pending',
        );
        if (item.remoteId == null || item.remoteId!.isEmpty) {
          await _queueService.deleteAllPendingForLocalId(
            item.localId,
            executor: txn,
          );
        } else {
          await _queueService.deletePendingUpdatesForLocalId(
            item.localId,
            executor: txn,
          );
          await _queueService.addtoQueue(queueItem, executor: txn);
        }
        await DatabaseService.instance.deleteItem(localId, executor: txn);
      });
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: 'Failed to delete item',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> refreshFromRemote() async {
    try {
      final fetched = await _apiService.getAllItems();
      final remoteItems = fetched.items;

      final db = await DatabaseService.instance.database;
      await db.transaction((txn) async {
        final pendingDeletes = await _queueService.pendingDeleteRemoteIds(
          executor: txn,
        );
        final remoteIds = <String>{...fetched.skippedIds};
        for (final remoteItem in remoteItems) {
          final remoteId = remoteItem.remoteId;
          if (remoteId == null || remoteId.isEmpty) {
            continue;
          }
          remoteIds.add(remoteId);
          if (pendingDeletes.contains(remoteId)) {
            continue;
          }
          final localItem = await DatabaseService.instance.getItemByRemoteId(
            remoteId,
            executor: txn,
          );
          if (localItem == null) {
            final newItem = remoteItem.copyWith(
              localId: const Uuid().v4(),
              syncStatus: 'synced',
            );
            await DatabaseService.instance.addItem(newItem, executor: txn);
          } else if (localItem.syncStatus == 'synced') {
            final updatedItem = remoteItem.copyWith(
              localId: localItem.localId,
              syncStatus: 'synced',
            );

            await DatabaseService.instance.updateItem(
              updatedItem,
              executor: txn,
            );
          }
        }
        final localItems = await DatabaseService.instance.getAllItems(
          executor: txn,
        );
        for (final localItem in localItems) {
          final remoteId = localItem.remoteId;

          if (localItem.syncStatus == 'synced' &&
              remoteId != null &&
              remoteId.isNotEmpty &&
              !remoteIds.contains(remoteId)) {
            await DatabaseService.instance.deleteItem(
              localItem.localId,
              executor: txn,
            );
          }
        }
      });
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: 'Failed to refresh items from remote',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<List<SyncQueueModel>> getFailedOperations() async {
    try {
      return await _queueService.getFailed();
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to get failed operations",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> syncPendingitems() async {
    try {
      await syncService.syncPendingItems();
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to sync pending items",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<List<SyncQueueModel>> getPendingDeletes() async {
    try {
      return await _queueService.getPendingDeletes();
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: 'Failed to get pending deleted items',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }
}
