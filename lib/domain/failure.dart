/// Why data from LTA is missing. Each failure has a name in one list.
sealed class TransitFailure implements Exception {
  /// Creates a [TransitFailure].
  const new();

  /// Name of the failure in the log.
  String get name;
}

/// No network or LTA not reachable.
class NoConnection extends TransitFailure {
  /// Creates a [NoConnection].
  const new();

  @override
  String get name => 'no-connection';
}

/// LTA did not answer in time.
class TimedOut extends TransitFailure {
  /// Creates a [TimedOut].
  const new();

  @override
  String get name => 'timed-out';
}

/// LTA answered with an error status.
class ServerFailure extends TransitFailure {
  /// Creates a [ServerFailure].
  const new(this.status) : assert(status >= 0, 'status is not negative');

  /// The HTTP status.
  final int status;

  @override
  String get name => 'server-failure';
}

/// LTA refused the key.
class KeyRejected extends TransitFailure {
  /// Creates a [KeyRejected].
  const new();

  @override
  String get name => 'key-rejected';
}

/// Live data is not set up.
class KeyMissing extends TransitFailure {
  /// Creates a [KeyMissing].
  const new();

  @override
  String get name => 'key-missing';
}

/// The answer could not be read.
class MalformedData extends TransitFailure {
  /// Creates a [MalformedData].
  const new();

  @override
  String get name => 'malformed-data';
}
