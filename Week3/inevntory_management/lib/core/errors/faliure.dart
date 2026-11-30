abstract class Failure {
  String message;
  Failure(this.message);
}

class NetworkFailure extends Failure {
  NetworkFailure(super.message);
}

class DatabaseFailure extends Failure {
  DatabaseFailure(super.message);
}

class UnexpectedFailure extends Failure {
  UnexpectedFailure(super.message);
}

class ServerFailure extends Failure {
  ServerFailure(super.message);
}

class TimeOutFailure extends Failure {
  TimeOutFailure(super.message);
}

class ConflictFailure extends Failure {
  ConflictFailure(super.message);
}

class ForbiddenFailure extends Failure {
  ForbiddenFailure(super.message);
}

class NotFoundFailure extends Failure {
  NotFoundFailure(super.message);
}

class ValidationFailure extends Failure {
  ValidationFailure(super.message);
}

class ParsingFailure extends Failure {
  ParsingFailure(super.message);
}

class UnknownFailure extends Failure {
  UnknownFailure(super.message);
}
