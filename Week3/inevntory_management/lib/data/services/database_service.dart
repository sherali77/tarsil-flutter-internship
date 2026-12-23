import 'dart:async';
import 'dart:convert';

import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/sync_queue_service.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:inevntory_management/models/queue_model.dart';
import 'package:inevntory_management/models/handover_model.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

class DatabaseService {
  final SyncQueueService _queueService;
  final String _dbName;

  DatabaseService({
    required SyncQueueService queue,
    this._dbName = 'inventory.db',
  }) : _queueService = queue;

  Future<Database>? _db;
  Future<Database> get database async {
    _db ??= _initdb(_dbName);
    final opening = _db!;
    try {
      return await opening;
    } catch (e) {
      if (identical(_db, opening)) _db = null;
      rethrow;
    }
  }

  static final tableName = 'inventory';
  static final localIdColumn = 'localId';
  static final remoteIdColumn = 'remoteId';
  static final nameColumn = 'name';
  static final priceColumn = 'price';
  static final skuColumn = 'sku';
  static final stockcolumn = 'stock';
  static final updatedAtColumn = 'updatedAt';
  static final syncStatusColumn = 'syncStatus';
  Future<Database> _initdb(String filepath) async {
    final path = filepath == inMemoryDatabasePath
        ? filepath
        : join(await getDatabasesPath(), filepath);
    return openDatabase(
      path,
      version: 6,
      onCreate: _createDb,
      onUpgrade: _upgradedb,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future _createDb(Database db, int version) async {
    await db.execute('''
    CREATE TABLE $tableName(
    $localIdColumn TEXT PRIMARY KEY NOT NULL,
    $remoteIdColumn TEXT,
    $nameColumn TEXT NOT NULL,
    $priceColumn REAL NOT NULL,
    $skuColumn TEXT NOT NULL,
    $stockcolumn INT NOT NULL,
    $updatedAtColumn TEXT NOT NULL,
    $syncStatusColumn TEXT NOT NULL
    )
  ''');
    await _createSyncQueueTable(db);
    await _createHandoverTable(db);
    await _addV5Columns(db);
    await _addSkuIndex(db);
  }

  Future<void> _upgradedb(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
      CREATE TABLE inventory_new (
        localId TEXT PRIMARY KEY NOT NULL,
        remoteId TEXT,
        name TEXT NOT NULL,
        price INTEGER NOT NULL,
        sku TEXT NOT NULL  COLLATE NOCASE UNIQUE,
        stock INTEGER NOT NULL,
        updatedAt TEXT NOT NULL,
        syncStatus TEXT NOT NULL
      )
    ''');

      final oldRows = await db.query('inventory', orderBy: 'id ASC');
      final takenSkus = <String>{};
      for (final row in oldRows) {
        final sku = _uniqueSku(row['sku'].toString(), takenSkus);
        await db.insert('inventory_new', {
          'localId': 'legacy-${row['id']}',
          'remoteId': null,
          'name': row['name'],
          'price': row['price'],
          'sku': sku,
          'stock': row['stock'],
          'updatedAt': row['updatedAt'],
          'syncStatus': 'pending',
        });
      }

      await db.execute('DROP TABLE inventory');

      await db.execute('''
      ALTER TABLE inventory_new RENAME TO inventory
    ''');
    }
    if (oldVersion < 3) {
      await _createSyncQueueTable(db);
    }
    if (oldVersion < 4) {
      await _createHandoverTable(db);
    }
    if (oldVersion < 5) {
      await _addV5Columns(db);
    }
    if (oldVersion < 6) {
      await _fixDuplicateSkus(db);
      await _addSkuIndex(db);
      await _queueOrphans(db);
    }
  }

  String _uniqueSku(String sku, Set<String> taken) {
    var candidate = sku;
    var n = 2;
    while (taken.contains(candidate.toLowerCase())) {
      candidate = '$sku-$n';
      n++;
    }
    taken.add(candidate.toLowerCase());
    return candidate;
  }

  Future<void> _fixDuplicateSkus(DatabaseExecutor db) async {
    final rows = await db.query(tableName, orderBy: 'rowid ASC');
    final taken = <String>{};
    for (final row in rows) {
      final sku = row[skuColumn].toString();
      final unique = _uniqueSku(sku, taken);
      if (unique == sku) continue;

      final localId = row[localIdColumn].toString();
      final remoteId = row[remoteIdColumn]?.toString();
      final renamed = {...row, skuColumn: unique, syncStatusColumn: 'pending'};
      await db.update(
        tableName,
        {skuColumn: unique, syncStatusColumn: 'pending'},
        where: '$localIdColumn = ?',
        whereArgs: [localId],
      );

      if (remoteId != null && remoteId.isNotEmpty) {
        await _queueService.addtoQueue(
          SyncQueueModel(
            localId: localId,
            remoteId: remoteId,
            operation: 'update',
            payload: jsonEncode(renamed),
          ),
          executor: db,
        );
      } else {
        await db.update(
          'sync_queue',
          {'payload': jsonEncode(renamed)},
          where: "localId = ? AND operation = 'create' AND entityType = 'item'",
          whereArgs: [localId],
        );
      }
    }
  }

  Future<void> _addSkuIndex(DatabaseExecutor db) async {
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_inventory_sku_nocase '
      'ON $tableName($skuColumn COLLATE NOCASE)',
    );
  }

  Future<void> _queueOrphans(DatabaseExecutor db) async {
    final items = await db.rawQuery('''
      SELECT * FROM $tableName i
      WHERE (i.$remoteIdColumn IS NULL OR i.$remoteIdColumn = '')
        AND NOT EXISTS (
          SELECT 1 FROM sync_queue q
          WHERE q.localId = i.$localIdColumn AND q.entityType = 'item'
        )
      ORDER BY i.rowid ASC
    ''');
    for (final row in items) {
      final payload = {...row, syncStatusColumn: 'pending'};
      await db.update(
        tableName,
        {syncStatusColumn: 'pending'},
        where: '$localIdColumn = ?',
        whereArgs: [row[localIdColumn]],
      );
      await _queueService.addtoQueue(
        SyncQueueModel(
          localId: row[localIdColumn].toString(),
          operation: 'create',
          payload: jsonEncode(payload),
        ),
        executor: db,
      );
    }

    final handovers = await db.rawQuery('''
      SELECT h.id FROM handover h
      WHERE h.syncStatus != 'synced'
        AND NOT EXISTS (
          SELECT 1 FROM sync_queue q
          WHERE q.localId = h.id AND q.entityType = 'handover'
        )
      ORDER BY h.createdAt ASC
    ''');
    for (final row in handovers) {
      final id = row['id'].toString();
      await db.update(
        'handover',
        {'syncStatus': 'pending'},
        where: 'id = ?',
        whereArgs: [id],
      );
      await _queueService.addtoQueue(
        SyncQueueModel(
          localId: id,
          operation: 'create',
          entityType: 'handover',
        ),
        executor: db,
      );
    }
  }

  Future<void> _createSyncQueueTable(Database db) async {
    await db.execute('''
    CREATE TABLE sync_queue (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      localId TEXT NOT NULL,
      remoteId TEXT,
      operation TEXT NOT NULL,
      payload TEXT,
      status TEXT NOT NULL DEFAULT 'pending',
      createdAt TEXT NOT NULL,
      lastError TEXT
    )
  ''');
  }

  Future<void> _createHandoverTable(Database db) async {
    await db.execute('''
    CREATE TABLE handover (
      id TEXT PRIMARY KEY NOT NULL,
      itemLocalId TEXT NOT NULL REFERENCES inventory(localId),
      recepientName TEXT NOT NULL,
      signatureBase64 TEXT NOT NULL,
      latitude REAL,
      longitude REAL,
      acuracymeters REAL,
      syncStatus TEXT NOT NULL DEFAULT 'pending',
      createdAt TEXT NOT NULL
    )
  ''');
  }

  Future<void> _addV5Columns(Database db) async {
    await db.execute('ALTER TABLE handover ADD COLUMN remoteId TEXT');
    await db.execute('ALTER TABLE handover ADD COLUMN lastError TEXT');
    await db.execute(
      "ALTER TABLE sync_queue ADD COLUMN entityType TEXT NOT NULL DEFAULT 'item'",
    );
  }

  Future<List<Item>> getAllItems({DatabaseExecutor? executor}) async {
    try {
      final db = executor ?? await database;
      final List<Map<String, dynamic>> maps = await db.query(
        DatabaseService.tableName,
      );
      return maps.map((e) => Item.fromDbmap(e)).toList();
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to load items",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<bool> skuExists(
    String sku, {
    String? excludeLocalId,
    DatabaseExecutor? executor,
  }) async {
    try {
      final db = executor ?? await database;
      String where = 'LOWER(sku) = LOWER(?)';
      List<Object?> args = [sku.trim()];
      if (excludeLocalId != null) {
        where = '$where AND localId != ?';
        args.add(excludeLocalId);
      }
      final maps = await db.query(
        DatabaseService.tableName,
        columns: ['localId'],
        where: where,
        whereArgs: args,
        limit: 1,
      );
      return maps.isNotEmpty;
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to check sku",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<Item?> getItemById(
    String localId, {
    DatabaseExecutor? executor,
  }) async {
    try {
      final db = executor ?? await database;
      final maps = await db.query(
        DatabaseService.tableName,
        where: "localId=?",
        whereArgs: [localId],
        limit: 1,
      );
      if (maps.isNotEmpty) {
        return Item.fromDbmap(maps.first);
      }
      return null;
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to retrieve item",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<Item?> getItemByRemoteId(
    String remoteId, {
    DatabaseExecutor? executor,
  }) async {
    try {
      final db = executor ?? await database;
      final maps = await db.query(
        DatabaseService.tableName,
        where: "remoteId=?",
        whereArgs: [remoteId],
        limit: 1,
      );
      if (maps.isNotEmpty) {
        return Item.fromDbmap(maps.first);
      }
      return null;
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to retrieve item",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> addItem(Item item, {DatabaseExecutor? executor}) async {
    try {
      final db = executor ?? await database;
      await db.insert(DatabaseService.tableName, item.toDbmap());
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to add item",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> updateItem(Item item, {DatabaseExecutor? executor}) async {
    try {
      final db = executor ?? await database;
      await db.update(
        DatabaseService.tableName,
        item.toDbmap(),
        where: "localId=?",
        whereArgs: [item.localId],
      );
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to update item",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> deleteItem(String localId, {DatabaseExecutor? executor}) async {
    try {
      final db = executor ?? await database;
      await db.delete(
        DatabaseService.tableName,
        where: "localId=?",
        whereArgs: [localId],
      );
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to delete item",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> addItemWithQueue(Item item) async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        if (await skuExists(item.sku, executor: txn)) {
          throw ConflictExceptions(message: 'SKU already exists');
        }
        await addItem(item, executor: txn);
        await _queueService.addtoQueue(
          SyncQueueModel(
            localId: item.localId,
            remoteId: item.remoteId,
            operation: 'create',
            payload: jsonEncode(item.toDbmap()),
          ),
          executor: txn,
        );
      });
    } on AppExceptions {
      rethrow;
    } on DatabaseException catch (e, st) {
      throw DataBaseException(
        message: 'failed to add item',
        orignalError: e,
        stackTrace: st,
      );
    }
  }

  Future<void> addHandoverWithQueue(HandOverModel handover) async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        await addHandover(handover, executor: txn);
        await _queueService.addtoQueue(
          SyncQueueModel(
            localId: handover.id,
            operation: 'create',
            entityType: 'handover',
          ),
          executor: txn,
        );
      });
    } on AppExceptions {
      rethrow;
    } on DatabaseException catch (e, st) {
      throw DataBaseException(
        message: 'failed to save handover',
        orignalError: e,
        stackTrace: st,
      );
    }
  }

  Future<void> _writeUpdate(DatabaseExecutor txn, Item pendingItem) async {
    await updateItem(pendingItem, executor: txn);
    await _queueService.deletePendingUpdates(
      pendingItem.localId,
      executor: txn,
    );
    await _queueService.addtoQueue(
      SyncQueueModel(
        localId: pendingItem.localId,
        remoteId: pendingItem.remoteId,
        operation: 'update',
        payload: jsonEncode(pendingItem.toDbmap()),
      ),
      executor: txn,
    );
  }

  Future<void> updateItemWithQueue(Item edited) async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        final current = await getItemById(edited.localId, executor: txn);
        if (current == null) {
          throw UnexpectedExeption(message: 'Item not found');
        }
        if (await skuExists(
          edited.sku,
          excludeLocalId: edited.localId,
          executor: txn,
        )) {
          throw ConflictExceptions(message: 'SKU already exists');
        }
        final pendingItem = current.copyWith(
          name: edited.name,
          sku: edited.sku,
          price: edited.price,
          stock: edited.stock,
          updatedAt: edited.updatedAt,
          syncStatus: 'pending',
        );
        await _writeUpdate(txn, pendingItem);
      });
    } on AppExceptions {
      rethrow;
    } on DatabaseException catch (e, st) {
      throw DataBaseException(
        message: 'failed to update item',
        orignalError: e,
        stackTrace: st,
      );
    }
  }

  Future<void> deleteItemWithQueue(String localId) async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        final item = await getItemById(localId, executor: txn);
        if (item == null) {
          throw UnexpectedExeption(message: 'Item not found');
        }
        final hasHandover = await txn.query(
          'handover',
          columns: ['id'],
          where: 'itemLocalId = ?',
          whereArgs: [localId],
          limit: 1,
        );
        if (hasHandover.isNotEmpty) {
          throw ConflictExceptions(
            message: 'This item has handover records and cannot be deleted',
          );
        }
        final neverSynced = item.remoteId == null || item.remoteId!.isEmpty;
        if (neverSynced) {
          await _queueService.deleteAllPendingForLocalId(
            item.localId,
            executor: txn,
          );
        } else {
          await _queueService.deletePendingUpdatesForLocalId(
            item.localId,
            executor: txn,
          );
          await _queueService.addtoQueue(
            SyncQueueModel(
              localId: item.localId,
              remoteId: item.remoteId,
              operation: 'delete',
              payload: jsonEncode(item.toDbmap()),
              status: 'pending',
            ),
            executor: txn,
          );
        }
        await deleteItem(localId, executor: txn);
      });
    } on AppExceptions {
      rethrow;
    } on DatabaseException catch (e, st) {
      throw DataBaseException(
        message: 'failed to delete item',
        orignalError: e,
        stackTrace: st,
      );
    }
  }

  Future<void> completeSyncedOp(SyncQueueModel op, {String? remoteId}) async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        await _queueService.deleteOp(op.id!, executor: txn);

        final current = await getItemById(op.localId, executor: txn);
        if (current == null) {
          if (op.operation == 'create' &&
              remoteId != null &&
              remoteId.isNotEmpty) {
            await _queueService.addtoQueue(
              SyncQueueModel(
                localId: op.localId,
                remoteId: remoteId,
                operation: 'delete',
                payload: op.payload,
              ),
              executor: txn,
            );
          }
          return;
        }

        final hasMore = await _queueService.pendingOpsForLocalId(
          op.localId,
          executor: txn,
        );
        await updateItem(
          current.copyWith(
            remoteId: remoteId,
            syncStatus: hasMore ? 'pending' : 'synced',
          ),
          executor: txn,
        );
      });
    } on AppExceptions {
      rethrow;
    } on DatabaseException catch (e, st) {
      throw DataBaseException(
        message: 'failed to complete sync',
        orignalError: e,
        stackTrace: st,
      );
    }
  }

  Future<void> applyRemoteItems(
    List<Item> remoteItems,
    Iterable<String> skippedIds,
  ) async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        final pendingDeletes = await _queueService.pendingDeleteRemoteIds(
          executor: txn,
        );
        final remoteIds = <String>{...skippedIds};
        for (final remoteItem in remoteItems) {
          final remoteId = remoteItem.remoteId;
          if (remoteId == null || remoteId.isEmpty) continue;

          remoteIds.add(remoteId);
          if (pendingDeletes.contains(remoteId)) continue;

          final localItem = await getItemByRemoteId(remoteId, executor: txn);
          if (localItem == null) {
            final own = await getItemById(remoteItem.localId, executor: txn);
            if (own != null &&
                (own.remoteId == null || own.remoteId!.isEmpty)) {
              await updateItem(own.copyWith(remoteId: remoteId), executor: txn);
              continue;
            }
          }
          try {
            if (localItem == null) {
              await addItem(
                remoteItem.copyWith(
                  localId: const Uuid().v4(),
                  syncStatus: 'synced',
                ),
                executor: txn,
              );
            } else if (localItem.syncStatus == 'synced') {
              await updateItem(
                remoteItem.copyWith(
                  localId: localItem.localId,
                  syncStatus: 'synced',
                ),
                executor: txn,
              );
            }
          } on DataBaseException {
            continue;
          }
        }
        final localItems = await getAllItems(executor: txn);

        for (final localItem in localItems) {
          final remoteId = localItem.remoteId;

          if (localItem.syncStatus == 'synced' &&
              remoteId != null &&
              remoteId.isNotEmpty &&
              !remoteIds.contains(remoteId)) {
            final handovers = await txn.query(
              'handover',
              columns: ['id'],
              where: 'itemLocalId = ?',
              whereArgs: [localItem.localId],
              limit: 1,
            );
            if (handovers.isNotEmpty) {
              continue;
            }
            await deleteItem(localItem.localId, executor: txn);
          }
        }
      });
    } on AppExceptions {
      rethrow;
    } on DatabaseException catch (e, st) {
      throw DataBaseException(
        message: 'failed to apply remote items',
        orignalError: e,
        stackTrace: st,
      );
    }
  }

  Future<void> addHandover(
    HandOverModel handover, {
    DatabaseExecutor? executor,
  }) async {
    try {
      final db = executor ?? await database;
      await db.insert('handover', handover.toHandOverMap());
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to add handover",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<List<HandOverModel>> getAllHandovers({
    DatabaseExecutor? executor,
  }) async {
    try {
      final db = executor ?? await database;
      final maps = await db.query(
        'handover',
        columns: [
          'id',
          'itemLocalId',
          'recepientName',
          'syncStatus',
          'latitude',
          'longitude',
          'acuracymeters',
          'createdAt',
          'remoteId',
          'lastError',
        ],
      );
      return maps.map((e) => HandOverModel.fromHandOverMap(e)).toList();
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to load handovers",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<HandOverModel?> getLatestHandover(String itemLocalId) async {
    try {
      final db = await database;
      final handitem = await db.query(
        'handover',
        where: "itemLocalId=?",
        whereArgs: [itemLocalId],
        orderBy: 'createdAt DESC',
        limit: 1,
      );
      if (handitem.isNotEmpty) {
        return HandOverModel.fromHandOverMap(handitem.first);
      }
      return null;
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to get latest handover",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<HandOverModel?> getHandoverById(
    String id, {
    DatabaseExecutor? executor,
  }) async {
    try {
      final db = executor ?? await database;
      final maps = await db.query(
        'handover',
        where: "id=?",
        whereArgs: [id],
        limit: 1,
      );
      if (maps.isNotEmpty) {
        return HandOverModel.fromHandOverMap(maps.first);
      }
      return null;
    } on DatabaseException catch (e, stackTrace) {
      throw DataBaseException(
        message: "failed to retrieve handover",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> setHandoverStatus(
    String id,
    String status, {
    String? lastError,
    DatabaseExecutor? executor,
  }) async {
    try {
      final db = executor ?? await database;
      await db.update(
        'handover',
        {'syncStatus': status, 'lastError': lastError},
        where: 'id=?',
        whereArgs: [id],
      );
    } on DatabaseException catch (e, st) {
      throw DataBaseException(
        message: 'failed to update handover status',
        orignalError: e,
        stackTrace: st,
      );
    }
  }

  Future<void> completeSyncedHandover(
    SyncQueueModel op, {
    required String remoteId,
  }) async {
    try {
      final db = await database;
      await db.transaction((txn) async {
        await _queueService.deleteOp(op.id!, executor: txn);
        await txn.update(
          'handover',
          {'remoteId': remoteId, 'syncStatus': 'synced', 'lastError': null},
          where: 'id=?',
          whereArgs: [op.localId],
        );
      });
    } on AppExceptions {
      rethrow;
    } on DatabaseException catch (e, st) {
      throw DataBaseException(
        message: 'failed to complete handover sync',
        orignalError: e,
        stackTrace: st,
      );
    }
  }

  Future<void> close() async {
    final opening = _db;
    if (opening == null) return;
    _db = null;
    final db = await opening;
    await db.close();
  }
}
