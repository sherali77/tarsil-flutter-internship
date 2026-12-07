import 'package:flutter/material.dart';
import 'package:inevntory_management/core/errors/error_mapper.dart';
import 'package:inevntory_management/data/repositories/item_repo.dart';
import 'package:inevntory_management/data/services/sync_service.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:inevntory_management/models/queue_model.dart';

class ItemProvider extends ChangeNotifier {
  final ItemRepo itemrepo;
  final SyncService syncService = SyncService();
  ItemProvider({required this.itemrepo});
  bool _isloading = false;
  bool _isSyncing = false;
  List<Item> _itemList = [];
  List<SyncQueueModel> _failedOps = [];
  String? _errormsg;
  bool get isLoading => _isloading;
  bool get isSyncing => _isSyncing;
  List<Item> get items => List.unmodifiable(_itemList);
  List<SyncQueueModel> get failedDeletes =>
      _failedOps.where((op) => op.operation == 'delete').toList();
  String? get errormsg => _errormsg;

  void setLoading(bool value) {
    _isloading = value;
    notifyListeners();
  }

  Future<void> getItems() async {
    _itemList = await itemrepo.getAllItems();
    _failedOps = await itemrepo.getFailedOperations();
  }

  Item? getItemById(String? id) {
    for (final item in _itemList) {
      if (item.localId == id) {
        return item;
      }
    }
    return null;
  }

  Future<void> loadItems() async {
    setLoading(true);
    try {
      await getItems();
      _errormsg = null;
    } catch (e) {
      final faliure = ErrorMapper.map(e);
      _errormsg = faliure.message;
    } finally {
      setLoading(false);
    }
  }

  Future<bool> addItem(Item item) async {
    setLoading(true);
    bool savedLocally = false;
    try {
      await itemrepo.addItem(item);
      savedLocally = true;
      await syncService.syncPendingItems();
      _errormsg = null;
    } catch (e) {
      final failure = ErrorMapper.map(e);
      _errormsg = failure.message;
    } finally {
      try {
        await getItems();
      } catch (_) {}
      setLoading(false);
    }
    return savedLocally;
  }

  Future<bool> updateItem(Item item) async {
    setLoading(true);
    bool savedLocally = false;
    try {
      await itemrepo.updateItem(item);
      savedLocally = true;
      await syncService.syncPendingItems();
      _errormsg = null;
    } catch (e) {
      final failure = ErrorMapper.map(e);
      _errormsg = failure.message;
    } finally {
      try {
        await getItems();
      } catch (_) {}
      setLoading(false);
    }
    return savedLocally;
  }

  Future<void> deleteItem(String id) async {
    setLoading(true);
    try {
      await itemrepo.deleteItem(id);
      await syncService.syncPendingItems();
      _errormsg = null;
    } catch (e) {
      final failure = ErrorMapper.map(e);
      _errormsg = failure.message;
    } finally {
      try {
        await getItems();
      } catch (_) {}
      setLoading(false);
    }
  }

  Future<void> syncItems() async {
    _isSyncing = true;
    setLoading(true);
    try {
      await syncService.syncPendingItems();
      _errormsg = null;
    } catch (e) {
      _errormsg = ErrorMapper.map(e).message;
    } finally {
      try {
        await getItems();
      } catch (_) {}
      _isSyncing = false;
      setLoading(false);
    }
  }

  Future<void> refreshFromRemote() async {
    _isSyncing = true;
    setLoading(true);
    String? error;
    try {
      try {
        await syncService.syncPendingItems();
      } catch (e) {
        error = ErrorMapper.map(e).message;
      }
      try {
        await itemrepo.refreshFromRemote();
      } catch (e) {
        error ??= ErrorMapper.map(e).message;
      }
      _errormsg = error;
    } finally {
      try {
        await getItems();
      } catch (e) {
        _errormsg ??= ErrorMapper.map(e).message;
      }
      _isSyncing = false;
      setLoading(false);
    }
  }
}
