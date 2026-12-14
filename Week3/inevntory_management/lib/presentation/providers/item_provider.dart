import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/core/errors/error_mapper.dart';
import 'package:inevntory_management/data/repositories/item_repo.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:inevntory_management/models/queue_model.dart';

class ItemProvider extends ChangeNotifier {
  final ItemRepo itemrepo;
  ItemProvider({required this.itemrepo});
  bool _isloading = false;
  bool _isSyncing = false;
  List<Item> _itemList = [];
  List<SyncQueueModel> _failedOps = [];
  String? _errormsg;
  bool get isLoading => _isloading;
  bool get isSyncing => _isSyncing;
  String? _locationMessage;
  String? get locationMessage => _locationMessage;
  List<Item> get items => List.unmodifiable(_itemList);
  List<SyncQueueModel> get failedDeletes =>
      _failedOps.where((op) => op.operation == 'delete').toList();
  String? get errormsg => _errormsg;

  List<SyncQueueModel> _softDeletedItems = [];

  List<SyncQueueModel> get softDeletedItems => _softDeletedItems;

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

 Future<void> getLocationUser() async {
  setLoading(true);

  try {
    await itemrepo.getCurrentLocation();

    _locationMessage = 'Location Granted';
    _errormsg = null;
  } catch (e) {
    final failure = ErrorMapper.map(e);
    _errormsg = failure.message;

    if (e is DisabledLocationException) {
      _locationMessage = 'Location Disabled';
    } else if (e is PermissionDeniedException) {
      _locationMessage = 'Location Denied';
    } else if (e is PermissionForeverDeniedException) {
      _locationMessage = 'Location Denied Permanently';
    } else {
      _locationMessage = 'Unable to get location';
    }
  } finally {
    setLoading(false);
    notifyListeners();
  }
}

  Future<String?>? _syncRun;
  Future<String?> syncItems() {
    final running = _syncRun;
    if (running != null) return running;
    final run = _runSync().whenComplete(() => _syncRun = null);
    _syncRun = run;
    return run;
  }

  Future<String?> _runSync() async {
    _isSyncing = true;
    setLoading(true);
    String? errorMessage;
    try {
      try {
        await itemrepo.syncPendingitems();
      } catch (e) {
        errorMessage = ErrorMapper.map(e).message;
      }
      try {
        await itemrepo.refreshFromRemote();
      } catch (e) {
        errorMessage ??= ErrorMapper.map(e).message;
      }
      _errormsg = errorMessage;
    } finally {
      try {
        await getItems();
      } catch (e) {
        _errormsg ??= ErrorMapper.map(e).message;
      }
      _isSyncing = false;
      setLoading(false);
    }
    return _errormsg;
  }

  Future<void> getSoftdeletedItems() async {
    setLoading(true);

    try {
      _softDeletedItems = await itemrepo.getPendingDeletes();
      _errormsg = null;
    } catch (e) {
      final failure = ErrorMapper.map(e);
      _errormsg = failure.message;
    } finally {
      setLoading(false);
    }
  }
}
