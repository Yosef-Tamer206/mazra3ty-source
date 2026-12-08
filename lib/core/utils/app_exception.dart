/// A failure we raised ourselves, with a message already written for the user.
/// Wrapping it (instead of a bare Exception) lets [friendlyErrorMessage] pass
/// the text through instead of replacing it with a generic sentence.
class AppException implements Exception {
  final String message;

  const AppException(this.message);

  @override
  String toString() => message;
}
