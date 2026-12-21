import 'package:inevntory_management/models/location_model.dart';

abstract class LocationServiceInterface {
  Future<LocationModel> getLocation();
  Future<bool> openAppSettings();      
  Future<bool> openLocationSettings();
}