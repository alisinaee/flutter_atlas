/// A problem the user can fix. [message] says what happened and what to do next.
class AtlasException implements Exception {
  const AtlasException(this.message);

  final String message;

  @override
  String toString() => message;
}
