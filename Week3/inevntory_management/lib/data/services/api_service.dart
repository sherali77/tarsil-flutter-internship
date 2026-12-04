import 'dart:convert';

import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/data/services/http_client.dart';

import 'dart:async';

import 'package:inevntory_management/models/item.dart';
import 'package:sqflite/sqflite.dart';

class ApiService {
  static final ApiService instance = ApiService._internal();
  factory ApiService() => instance;
  ApiService._internal();
  final HttpClient _client = HttpClient();
  String baseUrl = "https://6b07e4b058419b87a438c5a0.mockapi.io/api/Item";
  Future<List<Item>> getAllItems() async {
    final response = await _client.get('$baseUrl/items');
    final List<dynamic> data = jsonDecode(response.body);
    return data.map((item) => Item.fromApimap(item,  localId: item['clientId']?.toString() ?? item['id'].toString())).toList();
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
  Future<Item> addItem(Item item) async {
    final response = await _client.post('$baseUrl/items', item.toApimap());
    final data = jsonDecode(response.body);
    return Item.fromApimap(data,localId: item.localId);
  }

  Future<Item> updateItem(Item item) async {
    final response = await _client.patch('$baseUrl/items/${item.remoteId}', item.toApimap());
    final data = jsonDecode(response.body);
    return Item.fromApimap(data,localId: item.localId);
  }

  Future<void> deleteItem(String remoteId) async {
   await _client.delete('$baseUrl/items/$remoteId');
  }
}
