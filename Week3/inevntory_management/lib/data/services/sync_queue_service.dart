import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/models/queue_model.dart';
import 'package:sqflite/sqflite.dart';

class SyncQueueService {
  Future<void> addtoQueue(
    SyncQueueModel qitem, {
    DatabaseExecutor? executor,
  }) async {
    try {
      DatabaseExecutor db;
      if (executor != null) {
        db = executor;
      } else {
        db = await DatabaseService.instance.database;
      }
      await db.insert('sync_queue', qitem.toMap());
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to add in queue",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<List<SyncQueueModel>> getPendingOp() async {
    try {
      final db = await DatabaseService.instance.database;

      final result = await db.query(
        'sync_queue',
        where: 'status IN (?, ?, ?)',
        whereArgs: ['pending', 'failed', 'syncing'],
        orderBy: 'createdAt ASC, id ASC',
      );
      return result.map((item) => SyncQueueModel.fromMap(item)).toList();
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to get pending",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> deletePendingForLocalId(
    String localId, {
    DatabaseExecutor? executor,
  }) async {
    try {
      DatabaseExecutor db;
      if (executor != null) {
        db = executor;
      } else {
        db = await DatabaseService.instance.database;
      }
      await db.delete(
        'sync_queue',
        where: ' localId = ? AND operation = ? AND status IN (?, ?, ?) AND remoteId IS NOT NULL',
        whereArgs: [localId, 'delete', 'pending', 'failed', 'syncing'],
      );
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: 'failed to remove unsynced operations',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> deletePendingUpdatesForLocalId(
    String localId, {
    DatabaseExecutor? executor,
  }) async {
    try {
      DatabaseExecutor db;
      if (executor != null) {
        db = executor;
      } else {
        db = await DatabaseService.instance.database;
      }
      await db.delete(
        'sync_queue',
        where: 'localId = ? AND operation = ? AND status IN (?, ?, ?)',
        whereArgs: [localId, 'update', 'pending', 'failed', 'syncing'],
      );
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: 'failed to remove pending updates',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> deletePendingUpdates(
    String localId, {
    DatabaseExecutor? executor,
  }) async {
    try {
      final db = executor ?? await DatabaseService.instance.database;

      await db.delete(
        'sync_queue',
        where: '''
        localId = ?
        AND operation = ?
        AND status IN (?, ?)
      ''',
        whereArgs: [localId, 'update', 'pending', 'failed'],
      );
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: 'failed to remove old pending updates',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<bool> pendingOpsForLocalId(
    String localId, {
    DatabaseExecutor? executor,
  }) async {
    try {
      final db = executor ?? await DatabaseService.instance.database;
      final result = await db.query(
        'sync_queue',
        where: 'localId = ? AND status IN (?, ?, ?)',
        whereArgs: [localId, 'pending', 'failed', 'syncing'],
        limit: 1,
      );
      return result.isNotEmpty;
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: 'failed to check pending operations',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> editQueue({
    required int id,
    required String status,
    String? lastError,
    DatabaseExecutor? executor,
  }) async {
    try {
      DatabaseExecutor db;
      if (executor != null) {
        db = executor;
      } else {
        db = await DatabaseService.instance.database;
      }
      await db.update(
        'sync_queue',
        {'status': status, 'lastError': lastError},
        where: 'id=?',
        whereArgs: [id],
      );
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to edit status",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> deleteOp(int id, {DatabaseExecutor? executor}) async {
    try {
      DatabaseExecutor db;
      if (executor != null) {
        db = executor;
      } else {
        db = await DatabaseService.instance.database;
      }
      await db.delete('sync_queue', where: 'id=?', whereArgs: [id]);
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to delete queue",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<List<SyncQueueModel>> getFailed() async {
    try {
      final db = await DatabaseService.instance.database;
      final result = await db.query(
        'sync_queue',
        where: 'status=?',
        whereArgs: ['failed'],
      );
      return result.map((item) => SyncQueueModel.fromMap(item)).toList();
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to get failed items",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<Set<String>> pendingDeleteRemoteIds({
    DatabaseExecutor? executor,
  }) async {
    try {
      DatabaseExecutor db;
      if (executor != null) {
        db = executor;
      } else {
        db = await DatabaseService.instance.database;
      }
      final result = await db.query(
        'sync_queue',
        columns: ['remoteId'],
        where: 'operation = ? AND status IN (?, ?) AND remoteId IS NOT NULL',
        whereArgs: ['delete', 'pending', 'failed'],
      );
      final ids = <String>{};
      for (final row in result) {
        final remoteId = row['remoteId']?.toString();
        if (remoteId != null && remoteId.isNotEmpty) {
          ids.add(remoteId);
        }
      }
      return ids;
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to get pending deletes",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<List<SyncQueueModel>> getPendingDeletes() async {
    try {
      final db = await DatabaseService.instance.database;

      final result = await db.query(
        'sync_queue',
        where: 'operation = ? AND status IN (?, ?, ?)',
        whereArgs: ['delete', 'pending', 'failed', 'syncing'],
        orderBy: 'createdAt ASC',
      );
      return result.map((item) => SyncQueueModel.fromMap(item)).toList();
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: 'Failed to get pending deleted items',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }
}
