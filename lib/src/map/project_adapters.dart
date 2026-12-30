/// Project helpers that `flutter_atlas.yaml` teaches the scanner.
///
/// An adapter is only needed for a helper whose body is outside `lib/` or is
/// written in a form the scanner cannot follow.
library;

/// The helper an adapter is about: `Type.member`, or a top-level function.
class CallName {
  /// Creates the name of [member], on [type] when it is not top-level.
  const CallName(this.member, {this.type});

  /// The declaring type, or `null` for a top-level function.
  final String? type;

  /// The method or function name.
  final String member;

  static final RegExp _form = RegExp(
    r'^(?:([A-Za-z_$][\w$]*)\.)?([A-Za-z_$][\w$]*)$',
  );

  /// Reads `Type.member` or `function`; `null` when [text] is neither.
  static CallName? parse(String text) {
    final match = _form.firstMatch(text);
    return match == null ? null : CallName(match[2]!, type: match[1]);
  }

  @override
  String toString() => type == null ? member : '$type.$member';
}

/// Where an argument of an adapted call is: a position or a name.
class ArgRef {
  /// The positional argument at [position], counted from 0.
  const ArgRef.position(int this.position) : name = null;

  /// The named argument [name].
  const ArgRef.named(String this.name) : position = null;

  /// Index among the positional arguments.
  final int? position;

  /// Name of a named argument.
  final String? name;

  @override
  String toString() => name ?? '$position';
}

/// A helper that moves the user to another screen.
class NavAdapter {
  /// Creates a navigation adapter.
  const NavAdapter({
    required this.call,
    required this.target,
    this.routeKind = 'push',
  });

  /// The values `route_kind` accepts.
  static const List<String> routeKinds = ['push', 'replace', 'reset', 'modal'];

  /// The helper.
  final CallName call;

  /// The argument that says where to go.
  final ArgRef target;

  /// One of [routeKinds].
  final String routeKind;
}

/// A helper that sends a request.
class ApiAdapter {
  /// Creates an API adapter. One of [method] and [methodArg] is given.
  const ApiAdapter({
    required this.call,
    required this.path,
    this.method,
    this.methodArg,
    this.body,
    this.query,
  });

  /// The verbs `method` accepts.
  static const List<String> methods = [
    'GET',
    'POST',
    'PUT',
    'PATCH',
    'DELETE',
    'HEAD',
  ];

  /// The helper.
  final CallName call;

  /// The argument that holds the path or URL.
  final ArgRef path;

  /// The verb every call uses.
  final String? method;

  /// The argument that names the verb.
  final ArgRef? methodArg;

  /// The argument that holds the request body.
  final ArgRef? body;

  /// The argument that holds the query parameters.
  final ArgRef? query;
}

/// A base class whose subclasses hold application state.
class StateAdapter {
  /// Creates a state adapter.
  const StateAdapter({required this.base, required this.kind});

  /// Name of the base class.
  final String base;

  /// Label shown in the report.
  final String kind;
}

/// A helper that reads or writes device storage.
class StorageAdapter {
  /// Creates a storage adapter.
  const StorageAdapter({required this.call, required this.op, this.key});

  /// The values `op` accepts.
  static const List<String> operations = ['read', 'write', 'delete'];

  /// The helper.
  final CallName call;

  /// One of [operations].
  final String op;

  /// The argument that holds the key; without it the key is `(all)`.
  final ArgRef? key;
}

/// Every adapter of a project.
class ProjectAdapters {
  /// Creates a set of adapters; empty by default.
  const ProjectAdapters({
    this.navigation = const [],
    this.api = const [],
    this.states = const [],
    this.storage = const [],
  });

  /// `nav_helpers`.
  final List<NavAdapter> navigation;

  /// `api_clients`.
  final List<ApiAdapter> api;

  /// `state_bases`.
  final List<StateAdapter> states;

  /// `storage_clients`.
  final List<StorageAdapter> storage;

  /// Whether nothing is configured.
  bool get isEmpty =>
      navigation.isEmpty && api.isEmpty && states.isEmpty && storage.isEmpty;
}

/// How many calls, or classes for a state base, one adapter matched.
typedef AdapterUsage = ({String category, String call, int count});
