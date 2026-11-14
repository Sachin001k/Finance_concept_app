/// The answer to "is this move allowed?", checked before a turn is played.
class ValidationResult {
  /// The move is allowed.
  const ValidationResult.ok() : isValid = true, message = null;

  /// The move is not allowed; [message] tells the player why.
  const ValidationResult.invalid(String this.message) : isValid = false;

  final bool isValid;

  /// Friendly explanation shown to the player when [isValid] is false.
  final String? message;
}
