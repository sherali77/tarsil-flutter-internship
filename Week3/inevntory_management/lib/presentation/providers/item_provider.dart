import 'package:flutter/material.dart';
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/core/errors/error_mapper.dart';
import 'package:inevntory_management/core/signature/signature_drawing.dart';
import 'package:inevntory_management/data/repositories/item_repo.dart';
import 'package:inevntory_management/models/handover_model.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:inevntory_management/models/location_model.dart';
import 'package:inevntory_management/models/queue_model.dart';
import 'package:uuid/uuid.dart';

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
  bool _isLocating = false;
  bool get isLocating => _isLocating;
  bool _needsLocationSettings = false;
  bool _needsAppSettings = false;
  bool get needsLocationSettings => _needsLocationSettings;
  bool get needsAppSettings => _needsAppSettings;
  List<Item> get items => List.unmodifiable(_itemList);
  List<SyncQueueModel> get failedDeletes =>
      _failedOps.where((op) => op.operation == 'delete').toList();
  String? get errormsg => _errormsg;
  List<SyncQueueModel> _softDeletedItems = [];
  List<SyncQueueModel> get softDeletedItems => _softDeletedItems;
  List<HandOverModel> _handoverList = [];
  List<HandOverModel> get handoverList => List.unmodifiable(_handoverList);
  HandOverModel? _latestHandover;
  HandOverModel? get latesthandover => _latestHandover;
  String? _openItemId;
  HandOverModel? _serverHandover;
  HandOverModel? get serverHandover => _serverHandover;
  bool _isLoadingServerHandover = false;
  bool get isLoadingServerHandover => _isLoadingServerHandover;
  String? _serverHandoverError;
  String? get serverHandoverError => _serverHandoverError;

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

  Future<void> loadHandOver() async {
    setLoading(true);
    try {
      _handoverList = await itemrepo.getPendingHandovers();
      _errormsg = null;
    } catch (e) {
      final failure = ErrorMapper.map(e);
      _errormsg = failure.message;
    } finally {
      setLoading(false);
    }
  }

  Future<void> loadLatesthandover(String itemLocalId) async {
    _openItemId = itemLocalId;
    _serverHandover = null;
    _serverHandoverError = null;
    setLoading(true);
    _latestHandover = null;
    try {
      _latestHandover = await itemrepo.getlatestHandover(itemLocalId);
      _errormsg = null;
    } catch (e) {
      final failure = ErrorMapper.map(e);
      _errormsg = failure.message;
      _latestHandover = null;
    } finally {
      setLoading(false);
    }
  }

  Future<void> loadServerHandover() async {
    final local = _latestHandover;
    if (local == null || _isLoadingServerHandover) return;
    _isLoadingServerHandover = true;
    _serverHandover = null;
    _serverHandoverError = null;
    notifyListeners();
    try {
      final loaded = await itemrepo.getServerHandover(local);
      if (_latestHandover?.id == local.id) _serverHandover = loaded;
    } catch (e) {
      if (_latestHandover?.id == local.id) {
        _serverHandoverError = ErrorMapper.map(e).message;
      }
    } finally {
      _isLoadingServerHandover = false;
      notifyListeners();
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

  Future<LocationModel?> getLocationUser() async {
    _isLocating = true;
    _needsLocationSettings = false;
    _needsAppSettings = false;
    setLoading(true);

    try {
      final pos = await itemrepo.getCurrentLocation();
      _locationMessage = 'Location Granted';
      _errormsg = null;
      return pos;
    } catch (e) {
      final failure = ErrorMapper.map(e);
      _errormsg = failure.message;

      if (e is DisabledLocationException) {
        _locationMessage = 'Location Disabled';
        _needsLocationSettings = true;
      } else if (e is PermissionDeniedexception) {
        _locationMessage = 'Location Denied';
      } else if (e is PermissionForeverDeniedException) {
        _locationMessage = 'Location Denied Permanently';
        _needsAppSettings = true;
      } else if (e is InvalidLocationException) {
        _locationMessage = 'The phone returned an invalid location';
      } else if (e is TimeOutException) {
        _locationMessage = 'Location timed out (no signal)';
      } else {
        _locationMessage = 'Unable to get location';
      }
      return null;
    } finally {
      setLoading(false);
      _isLocating = false;
    }
  }

  Future<void> openAppSettings() async {
    await itemrepo.openAppSettings();
  }

  Future<void> openLocationSettings() async {
    await itemrepo.openLocationSettings();
  }

  Future<bool> addHandover({
    required String itemLocalId,
    required String recipientName,
    LocationModel? position,
    required List<Stroke> strokes,
  }) async {
    try {
      final signature = await itemrepo.encodeSignature(strokes);
      final handover = HandOverModel(
        id: const Uuid().v4(),
        itemLocalId: itemLocalId,
        recepientName: recipientName,
        signatureBase64: signature,
        latitude: position?.latitude,
        longitude: position?.longitude,
        acuracymeters: position?.accuracy,
        remoteId: '',
        lastError: '',
      );
      await itemrepo.addToHandoverQueue(handover);
      _errormsg = null;
      await loadLatesthandover(itemLocalId);
      return true;
    } catch (e) {
      _errormsg = ErrorMapper.map(e).message;
      notifyListeners();
      return false;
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
        errorMessage ??= ErrorMapper.map(e).message;
      }
      final openId = _openItemId;
      if (openId != null) {
        await loadLatesthandover(openId);
      }
      _errormsg = errorMessage;
      _isSyncing = false;
      setLoading(false);
    }
    return errorMessage;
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
