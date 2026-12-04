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
      final db = executor ?? await DatabaseService.instance.database;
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
      where: 'status IN (?, ?)',
      whereArgs: ['pending', 'failed'],
      orderBy: 'createdAt ASC',
    );
    return result
        .map((item) => SyncQueueModel.fromMap(item))
        .toList();

  } on DatabaseException catch (e, stackTrace) {
    throw DataBaseException(
      message: "failed to get pending",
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
      final db = executor ?? await DatabaseService.instance.database;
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
      final db = executor ?? await DatabaseService.instance.database;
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
}
