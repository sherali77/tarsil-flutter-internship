import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/http_client.dart';

import 'dart:async';

import 'package:inevntory_management/models/handover_model.dart';
import 'package:inevntory_management/models/item.dart';

class ApiService {
  final HttpClient _client;
  final String baseUrl;
  ApiService(this._client, {required this.baseUrl});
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
    final response = await _client.patch(
      '$baseUrl/items/${item.remoteId}',
      item.toApimap(),
    );
    final data = jsonDecode(response.body);
    return Item.fromApimap(data, localId: item.localId);
  }

  Future<void> deleteItem(String remoteId) async {
    await _client.delete('$baseUrl/items/$remoteId');
  }

  Future<String> createHandover(Map<String, dynamic> body) async {
    final response = await _client.post('$baseUrl/handovers', body);

    final dynamic data;
    try {
      data = jsonDecode(response.body);
    } on FormatException catch (e, st) {
      throw ParsingException(
        message: 'Invalid server response',
        orignalError: e,
        stackTrace: st,
      );
    }
    final id = (data is Map<String, dynamic>) ? data['id']?.toString() : null;
    if (id == null || id.isEmpty) {
      throw ParsingException(message: 'Server did not return an id');
    }
    return id;
  }

  Future<HandOverModel> getHandover(
    String remoteId, {
    required String itemLocalId,
  }) async {
    try {
      final response = await _client.get('$baseUrl/handovers/$remoteId');
      final dynamic data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) {
        throw ParsingException(message: 'Unexpected response format');
      }
      return HandOverModel.fromApimap(data, itemLocalId: itemLocalId);
    } on NotFoundException {
      throw NotFoundException(message: 'Handover not found on server');
    } on FormatException catch (e, st) {
      throw ParsingException(
        message: 'Invalid server response',
        orignalError: e,
        stackTrace: st,
      );
    }
  }

  Future<String?> findHandoverByClientId(String clientId) =>
      _findByClientId('handovers', clientId);

  Future<String?> findItemByClientId(String clientId) =>
      _findByClientId('items', clientId);

  Future<String?> _findByClientId(String resource, String clientId) async {
    try {
      final response = await _client.get(
        '$baseUrl/$resource?clientId=${Uri.encodeQueryComponent(clientId)}',
      );
      final dynamic data = jsonDecode(response.body);
      if (data is! List) return null;
      for (final raw in data) {
        if (raw is Map<String, dynamic> &&
            raw['clientId']?.toString() == clientId) {
          return raw['id']?.toString();
        }
      }
      return null;
    } on NotFoundException {
      return null;
    } on FormatException catch (e, st) {
      throw ParsingException(
        message: 'Invalid server response',
        orignalError: e,
        stackTrace: st,
      );
    }
  }
}
