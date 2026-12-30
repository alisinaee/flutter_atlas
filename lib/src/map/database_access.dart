/// Access to on-device databases that work with objects: Isar and ObjectBox.
///
/// The collection an access runs on must be followed to the package's own
/// database, or be declared with its type in a file that imports the package.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';
import 'sinks.dart';
import 'value_origin.dart';

/// The collection [call] reads or writes, such as `isar:users`, or `null`.
String? databaseKeyOf(Analysis analysis, Call call) {
  final receiver = receiverOf(call);
  if (receiver == null) return null;
  return _Isar(analysis).key(call, receiver) ??
      _ObjectBox(analysis).key(call, receiver);
}

const _isarPackages = ['isar', 'isar_community'];
final RegExp _isarMethods = RegExp(
  r'^((put|get|delete)(All)?(By\w+)?(Sync)?|where|filter|clear|count|'
  r'watchObject|watchObjectLazy|watchLazy)$',
);

class _Isar {
  _Isar(this.analysis);

  final Analysis analysis;
  late final ValueOrigin<String> collections = ValueOrigin(
    analysis,
    read: _read,
    fallback: _typed,
  );

  String? key(Call call, Expression receiver) {
    if (!_isarMethods.hasMatch(call.name)) return null;
    final name = collections.of(receiver);
    return name == null ? null : 'isar:$name';
  }

  /// `isar.users` (a generated accessor) and `isar.collection<User>()`.
  String? _read(Expression e, Env env, Follow<String> follow) {
    final (Expression, String)? accessor = switch (e) {
      PrefixedIdentifier() => (e.prefix, e.identifier.name),
      PropertyAccess() => (e.realTarget, e.propertyName.name),
      _ => null,
    };
    if (accessor != null) {
      return _isDatabase(accessor.$1) ? accessor.$2 : null;
    }
    final call = analysis.calls.callAt(e);
    final target = call == null ? null : receiverOf(call);
    if (call?.name != 'collection' || target == null) return null;
    return _isDatabase(target)
        ? call!.typeArguments?.arguments.firstOrNull?.toSource()
        : null;
  }

  bool _isDatabase(Expression e) =>
      packageTypeOf(analysis, e, {'Isar'}, _isarPackages) != null;

  String? _typed(Expression e, Env env) =>
      packageTypeOf(analysis, e, {'IsarCollection'}, _isarPackages) == null
      ? null
      : analysis.resolver.typeOf(e)!.args.firstOrNull?.name;
}

const _objectBoxPackages = ['objectbox', 'objectbox_flutter_libs'];
const _boxMethods = {
  'put', 'putMany', 'putAsync', 'putAndGetAsync', 'putQueued', 'get', //
  'getAsync', 'getMany', 'getAll', 'getAllAsync', 'remove', 'removeAsync',
  'removeMany', 'removeAll', 'query', 'count', 'isEmpty', 'contains',
};

class _ObjectBox {
  _ObjectBox(this.analysis);

  final Analysis analysis;
  late final ValueOrigin<String> boxes = ValueOrigin(
    analysis,
    read: _read,
    fallback: _typed,
  );

  String? key(Call call, Expression receiver) {
    if (!_boxMethods.contains(call.name)) return null;
    final entity = boxes.of(receiver);
    return entity == null ? null : 'objectbox:$entity';
  }

  /// `store.box<User>()`.
  String? _read(Expression e, Env env, Follow<String> follow) {
    final call = analysis.calls.callAt(e);
    final target = call == null ? null : receiverOf(call);
    if (call?.name != 'box' || target == null) return null;
    if (analysis.resolver.typeOf(target)?.name != 'Store') return null;
    return _imports('Store', e)
        ? call!.typeArguments?.arguments.firstOrNull?.toSource()
        : null;
  }

  String? _typed(Expression e, Env env) {
    final type = analysis.resolver.typeOf(e);
    return type?.name == 'Box' && _imports('Box', e)
        ? type!.args.firstOrNull?.name
        : null;
  }

  /// The generated `objectbox.g.dart` re-exports the package. A file that
  /// imports Hive as well says nothing about which `Box` it means.
  bool _imports(String name, Expression e) {
    final unit = analysis.project.unitOf(e);
    if (unit.importsPackage('hive') || unit.importsPackage('hive_ce')) {
      return false;
    }
    return analysis.project.fromPackage(name, unit, _objectBoxPackages) ||
        unit.imports.any((uri) => uri.endsWith('objectbox.g.dart'));
  }
}
