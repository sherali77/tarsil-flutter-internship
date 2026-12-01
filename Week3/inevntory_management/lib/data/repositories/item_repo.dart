import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/api_service.dart';
// import 'package:inevntory_management/data/services/database_service.dart';
import 'package:inevntory_management/models/item.dart';

class ItemRepo {
  Future<List<Item>> getAllItems() async {
    try {
      return await ApiService.instance.getAllItems();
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

  Future<Item> addItem(Item item) async {
    try {
      return await ApiService.instance.addItem(item);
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

  Future<Item> getItemById(String? id)async{
    try{
      return await ApiService.instance.getItemById(id);
    }on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to get item",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<Item> updateItem(Item item) async {
    try {
      return await ApiService.instance.updateItem(item);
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

  Future<void> deleteItem(String? id) async {
    try {
      return await ApiService.instance.deleteItem(id!);
    } on AppExceptions {
      rethrow;
    } catch (e, stackTrace) {
      throw UnexpectedExeption(
        message: "failed to delete item",
        orignalError: e,
        stackTrace: stackTrace,
      );
    }
  }
}
