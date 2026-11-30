import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/core/errors/faliure.dart';

class ErrorMapper {
  static Failure map(Object error) {
    if (error is NetworkException) {
      return NetworkFailure("Please check your internet connection");
    }
    if (error is DataBaseException) {
      return DatabaseFailure("Failed to access database");
    }
    if (error is ServerException) {
      return ServerFailure("server issue occured");
    }
    if (error is TimeOutException) {
      return TimeOutFailure("Reques Timeout!");
    }
    if (error is ForbiddenException) {
      return ForbiddenFailure("Forbidden to access");
    }
    if (error is ConflictExceptions) {
      return ConflictFailure("Alredy exists");
    }
    if (error is ParsingException) {
      return ParsingFailure("Conflict occurs");
    }
    if (error is UnexpectedExeption) {
      return UnexpectedFailure("An unexpected error");
    }
    if (error is NotFoundException) {
      return NotFoundFailure("Page not found");
    }
    if (error is ValidationException) {
      return ValidationFailure("Validation error occured");
    }
    return UnexpectedFailure("Unexpected error occurs");
  }
}
