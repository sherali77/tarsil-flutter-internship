import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/core/signature/signature_drawing.dart';
import 'package:inevntory_management/data/services/api_service.dart';
import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/data/services/signature_encoder.dart';
import 'package:inevntory_management/data/services/sync_queue_service.dart';
import 'package:inevntory_management/data/services/sync_service.dart';
import 'package:inevntory_management/models/handover_model.dart';
import 'package:inevntory_management/models/item.dart';
import 'package:inevntory_management/models/location_model.dart';
import 'package:inevntory_management/models/queue_model.dart';
import 'package:inevntory_management/data/services/location_service_interface.dart';

class ItemRepo {
  final SyncQueueService _queueService;
  final ApiService _apiService;
  final SyncService syncService;
  final DatabaseService _databaseService;
  final LocationServiceInterface _locationService;
  final SignatureEncoder _signatureEncoder;

  ItemRepo({
    required SyncQueueService queue,
    required ApiService api,
    required SyncService sync,
    required DatabaseService db,
    required this._locationService,
    required this._signatureEncoder,
  }) : _queueService = queue,
       _apiService = api,
       syncService = sync,
       _databaseService = db;
  Future<List<Item>> getAllItems() async {
    try {
      return await _databaseService.getAllItems();
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to retrieve items",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> addItem(Item item) async {
    try {
      await _databaseService.addItemWithQueue(item);
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to add item",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> updateItem(Item item) async {
    try {
      await _databaseService.updateItemWithQueue(item);
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to update item",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> deleteItem(String localId) async {
    try {
      await _databaseService.deleteItemWithQueue(localId);
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: 'Failed to delete item',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> refreshFromRemote() async {
    try {
      final fetched = await _apiService.getAllItems();
      await _databaseService.applyRemoteItems(
        fetched.items,
        fetched.skippedIds,
      );
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: 'Failed to refresh items from remote',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<List<SyncQueueModel>> getFailedOperations() async {
    try {
      return await _queueService.getFailed();
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to get failed operations",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> syncPendingitems() async {
    try {
      await syncService.syncPendingItems();
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to sync pending items",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<List<SyncQueueModel>> getPendingDeletes() async {
    try {
      return await _queueService.getPendingDeletes();
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: 'Failed to get pending deleted items',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<String> encodeSignature(List<Stroke> strokes) async {
    try {
      return await _signatureEncoder.encode(strokes);
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: 'Failed to read the signature',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<void> addToHandoverQueue(HandOverModel handover) async {
    try {
      final item = await _databaseService.getItemById(handover.itemLocalId);
      if (item == null) {
        throw NotFoundException(message: 'This item no longer exists');
      }
      await _databaseService.addHandoverWithQueue(handover);
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: 'Failed to add item to handover queue',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<List<HandOverModel>> getPendingHandovers() async {
    try {
      return await _databaseService.getAllHandovers();
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: 'Failed to get pending handovers',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<HandOverModel?> getlatestHandover(String itemLocalId) async {
    try {
      return await _databaseService.getLatestHandover(itemLocalId);
    } on AppExceptions {
      rethrow;
    } catch (e, stacktrace) {
      throw UnexpectedExeption(
        message: "Failed to get latest handover",
        orignalError: e,
        stackTrace: stacktrace,
      );
    }
  }

  Future<HandOverModel> getServerHandover(HandOverModel local) async {
    final remoteId = local.remoteId;
    if (remoteId == null || remoteId.isEmpty) {
      throw NotFoundException(
        message: 'This handover is not on the server yet',
      );
    }
    try {
      return await _apiService.getHandover(
        remoteId,
        itemLocalId: local.itemLocalId,
      );
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: 'Failed to load the handover from the server',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<LocationModel> getCurrentLocation() async {
    try {
      final location = await _locationService.getLocation();
      if (!location.isValid) {
        throw InvalidLocationException(
          message: 'The phone returned an invalid location',
        );
      }
      return location;
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: 'Failed to get current location',
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<bool> openAppSettings() => _locationService.openAppSettings();
  Future<bool> openLocationSettings() =>
      _locationService.openLocationSettings();
}
