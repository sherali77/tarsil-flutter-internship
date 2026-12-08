import 'dart:async';

import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._();
  Future<Database>? _db;
  Future<Database> get database async => _db ??= _initdb('inventory.db');
  DatabaseService._();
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
    final dbpath = await getDatabasesPath();
    final path = join(dbpath, filepath);
    return openDatabase(
      path,
      version: 3,
      onCreate: _createDb,
      onUpgrade: _upgradedb,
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

      await db.execute('''
      INSERT INTO inventory_new (
        localId,
        remoteId,
        name,
        price,
        sku,
        stock,
        updatedAt,
        syncStatus
      )
      SELECT
        'legacy-' || id,
        NULL,
        name,
        price,
        sku,
        stock,
        updatedAt,
        'pending'
      FROM inventory
    ''');

      await db.execute('DROP TABLE inventory');

      await db.execute('''
      ALTER TABLE inventory_new RENAME TO inventory
    ''');
    }
    if (oldVersion < 3) {
      await _createSyncQueueTable(db);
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

  Future<List<Item>> getAllItems({DatabaseExecutor? executor}) async {
    try {
      final db = executor ?? await DatabaseService.instance.database;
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
      final db = executor ?? await DatabaseService.instance.database;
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

  Future<Item?> getItemById(String localId, {DatabaseExecutor? executor}) async {
    try {
      final db = executor ?? await DatabaseService.instance.database;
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
      final db = executor ?? await DatabaseService.instance.database;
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
      final db = executor?? await DatabaseService.instance.database;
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
      final db = executor?? await DatabaseService.instance.database;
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
      final db = executor?? await DatabaseService.instance.database;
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

  Future<void> close() async {
    final db = await _db;
    await db!.close();
    _db = null;
  }
}
