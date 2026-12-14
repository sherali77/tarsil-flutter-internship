import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:inevntory_management/core/errors/app_exceptions.dart';

class LocationService {
  Future<Position> getLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        await Geolocator.openAppSettings();
        throw DisabledLocationException(
          message: 'Location services are disabled.',
        );
      }

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse) {
        SnackBar(
          content: Text('Location permission granted.'),
          duration: Duration(seconds: 2),
        );
      }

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

      return position;
    } on AppExceptions {
      rethrow;
    } on TimeoutException catch (e, stackTrace) {
      throw (
        message: 'Location request timed out.',
        orignalError: e,
        stackTrace: stackTrace,
      );
    } catch (_) {
      throw UnknownException(message: 'Unable to get current location.');
    }
  }
}
