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
      return ServerFailure(error.message);
    }
    if (error is TimeOutException) {
      return TimeOutFailure("Request Timeout!");
    }
    if (error is ForbiddenException) {
      return ForbiddenFailure("Forbidden to access");
    }
    if (error is ConflictExceptions) {
      return ConflictFailure(error.message);
    }
    if (error is ParsingException) {
      return ParsingFailure("Failed to parse data");
    }
    if (error is UnexpectedExeption) {
      return UnexpectedFailure(error.message);
    }
    if (error is NotFoundException) {
      return NotFoundFailure(error.message);
    }
    if (error is ValidationException) {
      return ValidationFailure("Validation error occurred");
    }
    if (error is InvalidLocationException) {
      return ValidationFailure(error.message);
    }
    if (error is SignatureException) {
      return ValidationFailure(error.message);
    }
    if (error is PermissionDeniedexception) {
      return PermissionDeniedFailure("Permission denied");
    }
    if (error is PermissionForeverDeniedException) {
      return PermissionForeverDeniedFailure("Permission denied permanently");
    }
    if (error is DisabledLocationException) {
      return DisabledLocationFailure("Location services are disabled");
    }
    return UnexpectedFailure("An unexpected error occurred");
  }
}
