import 'dart:convert';
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/api_service.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/data/services/sync_queue_service.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:inevntory_management/models/queue_model.dart';
import 'package:uuid/uuid.dart';

class ItemRepo {
  final SyncQueueService _queueService = SyncQueueService();
  final ApiService _apiService = ApiService();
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
        await DatabaseService.instance.updateItem(pendingItem, executor: txn);
        await _queueService.addtoQueue(
          queueItem,
          executor: txn,
        );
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
        throw UnexpectedExeption(
          message: 'Item not found',
        );
      }
      final queueItem = SyncQueueModel(
        localId: item.localId,
        remoteId: item.remoteId,
        operation: 'delete',
        payload: jsonEncode(item.toDbmap()),
        status: 'pending',
      );
      if (item.remoteId == null || item.remoteId!.isEmpty) {
        await _queueService.deletePendingForLocalId(item.localId, executor: txn);
      } else {
        await _queueService.deletePendingUpdatesForLocalId(
          item.localId,
          executor: txn,
        );
        await _queueService.addtoQueue(queueItem, executor: txn);
      }
      await DatabaseService.instance.deleteItem(
        localId,
        executor: txn,
      );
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
      final remoteItems = await _apiService.getAllItems();
      final db = await DatabaseService.instance.database;
      await db.transaction((txn) async {
        final deleteIds = await _queueService.pendingDeleteRemoteIds(
          executor: txn,
        );
        for (final remote in remoteItems) {
          final remoteId = remote.remoteId;
          if (remoteId == null ||
              remoteId.isEmpty ||
              deleteIds.contains(remoteId)) {
            continue;
          }
          final local = await DatabaseService.instance.getItemByRemoteId(
            remoteId,
            executor: txn,
          );
          if (local == null) {
            await DatabaseService.instance.addItem(
              remote.copyWith(localId: const Uuid().v4(), syncStatus: 'synced'),
              executor: txn,
            );
          } else if (local.syncStatus == 'synced') {
            await DatabaseService.instance.updateItem(
              remote.copyWith(localId: local.localId, syncStatus: 'synced'),
              executor: txn,
            );
          }
        }
      });
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to refresh items from remote",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }
}

