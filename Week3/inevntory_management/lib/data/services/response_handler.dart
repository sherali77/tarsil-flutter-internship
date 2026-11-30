import 'package:inevntory_management/core/errors/app_exceptions.dart';

class ResponseHandler {
 static void handleResponse(int statusCode) {
    switch (statusCode) {
      case 200:
        return;

      case 400:
        throw ValidationException(message: 'Invalid request');

      case 401:
        throw UnexpectedExeption(message: 'Unauthorized access');

      case 403:
        throw ForbiddenException(message: 'Access denied');

      case 404:
        throw NotFoundException(message: 'Items not found');

      case 409:
        throw ConflictExceptions(message: 'Conflict occurred');

      case 422:
        throw ValidationException(message: 'Validation failed');

      default:
        if (statusCode >= 500) {
          throw ServerException(message: 'Server error');
        }
        throw UnexpectedExeption(message: 'Request failed');
    }
  }
}
