/// Decides which adapter a call belongs to.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';
import 'project_adapters.dart';
import 'sinks.dart';

export 'project_adapters.dart';

/// Matches the calls of one project against its [adapters].
class AdapterMatcher {
  /// Creates a matcher; without adapters nothing matches.
  AdapterMatcher(this.analysis, [this.adapters = const ProjectAdapters()]);

  /// The project the calls belong to.
  final Analysis analysis;

  /// What the project configured.
  final ProjectAdapters adapters;

  /// Static accessors that conventionally return their own class.
  static const Set<String> _singletons = {'instance', 'I'};

  /// The navigation adapter of [call].
  NavAdapter? navigation(Call call) =>
      _first(adapters.navigation, call, (a) => a.call);

  /// The API adapter of [call].
  ApiAdapter? api(Call call) => _first(adapters.api, call, (a) => a.call);

  /// The storage adapter of [call].
  StorageAdapter? storage(Call call) =>
      _first(adapters.storage, call, (a) => a.call);

  /// Whether [at] is written in the body of an adapted navigation helper.
  bool inNavigationHelper(AstNode at) =>
      _inside(at, [for (final a in adapters.navigation) a.call]);

  /// Whether [at] is written in the body of an adapted API helper.
  bool inApiHelper(AstNode at) =>
      _inside(at, [for (final a in adapters.api) a.call]);

  /// Whether [at] is written in the body of an adapted storage helper.
  bool inStorageHelper(AstNode at) =>
      _inside(at, [for (final a in adapters.storage) a.call]);

  /// The argument [ref] points at.
  Expression? argument(Call call, ArgRef? ref) {
    if (ref == null) return null;
    final name = ref.name;
    return name == null ? call.at(ref.position!) : call.named(name);
  }

  A? _first<A>(List<A> all, Call call, CallName Function(A) nameOf) {
    for (final adapter in all) {
      if (_matches(call, nameOf(adapter))) return adapter;
    }
    return null;
  }

  bool _matches(Call call, CallName name) {
    if (call.constructed != null || call.name != name.member) return false;
    final type = name.type;
    if (type == null) return receiverOf(call) == null && _isTopLevel(call);
    return analysis.project.isA(calledType(call), type);
  }

  bool _isTopLevel(Call call) {
    final found = analysis.resolver.lookup(call.name, call.node);
    return found == null ||
        found is FunctionRef && found.function.owner == null;
  }

  /// The type [call] runs on: the receiver's static type, the class written
  /// before a static call, or the surrounding class for an unqualified one.
  String? calledType(Call call) {
    final receiver = receiverOf(call);
    if (receiver == null) return _enclosingType(call);
    if (receiver is SuperExpression) {
      return analysis.project.enclosingClass(call.node)?.superclass?.name;
    }
    final written = _writtenClass(receiver);
    if (written != null) return written;
    final type = analysis.resolver.typeOf(receiver)?.name;
    return type ?? _singletonClass(receiver);
  }

  String? _enclosingType(Call call) {
    final node = call.node;
    // `prefix.open()` runs on the library, not on the surrounding class.
    if (node is MethodInvocation && node.target != null) return null;
    final found = analysis.resolver.lookup(call.name, node);
    if (found != null &&
        !(found is FunctionRef && found.function.owner != null)) {
      return null;
    }
    final cls = analysis.project.enclosingClass(node);
    final declaration = cls?.node;
    return declaration is ExtensionDeclaration
        ? TypeRef.of(declaration.onClause?.extendedType)?.name
        : cls?.name;
  }

  /// `AppNav` in `AppNav.open()` or `nav.AppNav.open()`.
  String? _writtenClass(Expression receiver) {
    if (receiver is SimpleIdentifier) {
      final found = analysis.resolver.lookup(receiver.name, receiver);
      if (found is ClassRef) return receiver.name;
      // A class from outside lib/ is known only by how it is written.
      return found == null && _looksLikeClass(receiver.name)
          ? analysis.resolver.typeOf(receiver)?.name ?? receiver.name
          : null;
    }
    if (receiver is PrefixedIdentifier &&
        analysis.project
            .unitOf(receiver)
            .prefixes
            .contains(receiver.prefix.name)) {
      return receiver.identifier.name;
    }
    return null;
  }

  /// `AppKv` in `AppKv.instance` or `AppKv.I`.
  String? _singletonClass(Expression receiver) {
    final (Expression? target, String name) = switch (receiver) {
      PrefixedIdentifier() => (receiver.prefix, receiver.identifier.name),
      PropertyAccess() => (receiver.target, receiver.propertyName.name),
      _ => (null, ''),
    };
    if (target == null || !_singletons.contains(name)) return null;
    return _writtenClass(target);
  }

  static bool _looksLikeClass(String name) =>
      RegExp(r'^_*[A-Z]').hasMatch(name);

  bool _inside(AstNode at, List<CallName> helpers) {
    if (helpers.isEmpty) return false;
    final project = analysis.project;
    final function = project.enclosingFunction(at);
    if (function == null) return false;
    final owner = function.extensionOn ?? function.owner?.name;
    return helpers.any(
      (helper) =>
          helper.member == function.name &&
          (helper.type == null
              ? function.owner == null
              : project.isA(owner, helper.type!)),
    );
  }

  /// How often each adapter matched. A count of zero is nearly always a typo.
  List<AdapterUsage> usage() {
    final shipped = analysis.project.reachableFromMain();
    bool scanned(Call call) =>
        shipped.contains(call.unit) && !analysis.project.isGenerated(call.unit);
    int count<A>(A adapter, A? Function(Call) of, bool Function(Call) counts) =>
        analysis.calls.calls
            .where((c) => counts(c) && identical(of(c), adapter))
            .length;
    return [
      for (final a in adapters.navigation)
        (
          category: 'nav',
          call: '${a.call}',
          count: count(a, navigation, (c) => !inNavigationHelper(c.node)),
        ),
      for (final a in adapters.api)
        (
          category: 'api',
          call: '${a.call}',
          count: count(a, api, (c) => scanned(c) && !inApiHelper(c.node)),
        ),
      for (final a in adapters.states)
        (category: 'state', call: a.base, count: _subclasses(a.base)),
      for (final a in adapters.storage)
        (
          category: 'storage',
          call: '${a.call}',
          count: count(
            a,
            storage,
            (c) => scanned(c) && !inStorageHelper(c.node),
          ),
        ),
    ];
  }

  int _subclasses(String base) => analysis.project.allClasses
      .where((c) => c.name != base && analysis.project.isA(c.name, base))
      .length;
}
