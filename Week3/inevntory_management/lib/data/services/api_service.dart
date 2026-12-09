import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/http_client.dart';

import 'dart:async';

import 'package:inevntory_management/models/item.dart';

class ApiService {
  static final ApiService instance = ApiService._internal();
  factory ApiService() => instance;
  ApiService._internal();
  final HttpClient _client = HttpClient();
  String baseUrl = "https://6b07e4b058419b87a438c5a0.mockapi.io/api/Item";
 Future<({List<Item> items, Set<String> skippedIds})> getAllItems() async {
  final response = await _client.get('$baseUrl/items');

  final dynamic decoded;
  try {
    decoded = jsonDecode(response.body);
  } on FormatException catch (e, st) {
    throw ParsingException(
      message: 'Invalid server response',
      orignalError: e,
      stackTrace: st,
    );
  }
  if (decoded is! List) {
    throw ParsingException(message: 'Unexpected response format');
  }

  final items = <Item>[];
  final skippedIds = <String>{};
  for (final raw in decoded) {
    if (raw is! Map<String, dynamic>) continue;
    final remoteId = (raw['id'] ?? raw['localId'])?.toString();
    try {
      if (remoteId == null || remoteId.isEmpty) {
        throw const FormatException('Missing id');
      }
      final localId = raw['clientId']?.toString() ?? remoteId;
      items.add(Item.fromApimap(raw, localId: localId));
    } catch (e) {
      debugPrint('Skipping bad remote record ($remoteId): $e');
      if (remoteId != null && remoteId.isNotEmpty) skippedIds.add(remoteId);
    }
  }
  return (items: items, skippedIds: skippedIds);
}

  Future<Item> getItemById(String id) async {
    final response = await _client.get('$baseUrl/items/$id');
    final data = jsonDecode(response.body);
    return Item.fromApimap(data,localId: id);
  }

  Future<Item> addItem(Item item) async {
  final response = await _client.post('$baseUrl/items', item.toApimap());
  final data = jsonDecode(response.body);
  final created = Item.fromApimap(data, localId: item.localId);
  if (created.remoteId == null || created.remoteId!.isEmpty) {
    throw ParsingException(message: 'Server did not return an id');
  }
  return created;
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
