abstract class AppExceptions implements Exception {
  final String message;
  final Object? orignalError;
  final StackTrace? stackTrace;

  AppExceptions({required this.message, this.orignalError, this.stackTrace});

  @override
  String toString() => message;
}

class NetworkException extends AppExceptions {
  NetworkException({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class DataBaseException extends AppExceptions {
  DataBaseException({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class UnexpectedExeption extends AppExceptions {
  UnexpectedExeption({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class ServerException extends AppExceptions {
  ServerException({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class ForbiddenException extends AppExceptions {
  ForbiddenException({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class TimeOutException extends AppExceptions {
  TimeOutException({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class NotFoundException extends AppExceptions {
  NotFoundException({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class ValidationException extends AppExceptions {
  ValidationException({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class ConflictExceptions extends AppExceptions {
  ConflictExceptions({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class ParsingException extends AppExceptions {
  ParsingException({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class DisabledLocationException extends AppExceptions {
  DisabledLocationException({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class PermissionDeniedexception extends AppExceptions {
  PermissionDeniedexception({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class PermissionForeverDeniedException extends AppExceptions {
  PermissionForeverDeniedException({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class InvalidLocationException extends AppExceptions {
  InvalidLocationException({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class SignatureException extends AppExceptions {
  SignatureException({
    required super.message,
    super.orignalError,
    super.stackTrace,
  });
}

class UnknownException extends AppExceptions {
  UnknownException({required super.message});
}
