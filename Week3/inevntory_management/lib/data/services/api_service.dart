import 'dart:convert';

import 'package:inevntory_management/data/services/http_client.dart';

import 'dart:async';

import 'package:inevntory_management/models/item.dart';

class ApiService {
  static final ApiService instance = ApiService._internal();
  factory ApiService() => instance;
  ApiService._internal();
  final HttpClient _client = HttpClient();
  String baseUrl = "https://6b07e4b058419b87a438c5a0.mockapi.io/api/Item";
  Future<List<Item>> getAllItems() async {
    final response = await _client.get('$baseUrl/items');
    final List<dynamic> data = jsonDecode(response.body);
    return data
        .map(
          (item) => Item.fromApimap(
            item,
            localId:
                item['clientId']?.toString() ??
                (item['id'] ?? item['localId']).toString(),
          ),
        )
        .toList();
  }

  Future<Item> getItemById(String id) async {
    final response = await _client.get('$baseUrl/items/$id');
    final data = jsonDecode(response.body);
    return Item.fromApimap(data,localId: id);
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
