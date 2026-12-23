import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/location_service_interface.dart';
import 'package:inevntory_management/models/location_model.dart';

class LocationService implements LocationServiceInterface {
  @override
  Future<LocationModel> getLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        throw DisabledLocationException(message: 'Turn on location.');
      }

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();

        if (permission == LocationPermission.denied) {
          throw PermissionDeniedexception(
            message: 'Location permission is denied.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw PermissionForeverDeniedException(
          message: 'Location permission is permanently denied.',
        );
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      return LocationModel(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
      );
    } on AppExceptions {
      rethrow;
    } on TimeoutException catch (e, stackTrace) {
      throw TimeOutException(
        message: 'No signal found.',
        orignalError: e,
        stackTrace: stackTrace,
      );
    } catch (_) {
      throw UnknownException(message: 'Unable to get current location.');
    }
  }

  @override
  Future<bool> openAppSettings() => Geolocator.openAppSettings();
  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}
