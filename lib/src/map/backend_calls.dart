/// Requests to hosted backends made through their SDKs: Cloud Firestore and
/// Supabase. They are listed with the API calls, with a `firestore:/` or
/// `supabase:/` address (see `doc/schema.md`); neither is an HTTP operation.
///
/// An object counts only when it can be followed to the package's client, or
/// is declared with the package's type in a file that imports the package.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';
import 'sinks.dart';
import 'value_origin.dart';

/// Schemes of the addresses that are not HTTP requests.
const List<String> backendSchemes = ['firestore:', 'supabase:'];

/// One request an SDK call sends.
class BackendRequest {
  const BackendRequest(this.verb, this.address, {this.body});

  final String verb;

  /// The address under a binding of wrapper parameters. Its `literal` holds
  /// only the names written out, not the scheme or document ids.
  final Text Function(Env env) address;

  /// The data that is written, if the call is given any.
  final Expression? body;
}

/// The request [call] sends, or `null` when it is not an SDK request.
BackendRequest? backendRequestOf(Analysis analysis, Call call) {
  // A project method of the same name is followed to what it does inside.
  if (call.constructed != null || _isProjectCall(analysis, call)) {
    return null;
  }
  return _Firestore(analysis).request(call) ??
      _Supabase(analysis).request(call);
}

/// Whether [call] runs a function of the project. A project class that only
/// shares its name with a package class the file imports does not count.
bool _isProjectCall(Analysis analysis, Call call) {
  final project = analysis.project;
  return analysis.calls.targets(call).any((target) {
    final owner = target.owner?.name;
    return owner == null ||
        !project.fromPackage(owner, call.unit, const [
          ..._firestorePackages,
          ..._supabasePackages,
        ]);
  });
}

/// An object of the package that is known only by its type.
Text _unknown(Analysis analysis, Expression e) {
  final declaration = e is SimpleIdentifier
      ? analysis.resolver.lookup(e.name, e)
      : null;
  return Text(
    '/{${e.toSource()}}',
    needs: {if (declaration is ParameterDeclaration) declaration.function},
  );
}

/// [name] as the next segment of [parent]; [counted] names are part of what
/// makes the address known.
Text _segment(Text parent, Text name, {bool counted = true}) =>
    parent +
    Text(
      '/${name.text}',
      literal: counted ? name.literal : '',
      needs: name.needs,
    );

/// A Firestore object: the database itself, or a path in it.
typedef _Ref = ({bool root, Text path});

const _firestorePackages = ['cloud_firestore'];
const _refTypes = {'CollectionReference', 'DocumentReference', 'Query'};
const _queryMethods = {
  'where', 'orderBy', 'limit', 'limitToLast', 'startAt', 'startAfter', //
  'endAt', 'endBefore', 'withConverter', 'count', 'aggregate',
};
const _firestoreVerbs = {
  'get': 'GET',
  'snapshots': 'LISTEN',
  'add': 'ADD',
  'set': 'SET',
  'update': 'UPDATE',
  'delete': 'DELETE',
};

class _Firestore {
  _Firestore(this.analysis);

  final Analysis analysis;
  late final ValueOrigin<_Ref> refs = ValueOrigin(
    analysis,
    read: _read,
    fallback: _typed,
  );

  BackendRequest? request(Call call) {
    final verb = _firestoreVerbs[call.name];
    final receiver = receiverOf(call);
    if (verb == null || receiver == null) return null;
    final direct = refs.of(receiver);
    if (direct != null) {
      if (direct.root) return null;
      return BackendRequest(
        verb,
        (env) => _address((refs.of(receiver, env) ?? direct).path),
        body: call.at(0),
      );
    }
    // `batch.set(ref, data)` and `transaction.update(ref, data)`.
    final given = call.at(0);
    final target = refs.of(given);
    if (target == null || target.root || !_isWriter(receiver)) return null;
    return BackendRequest(
      verb,
      (env) => _address((refs.of(given, env) ?? target).path),
      body: call.at(1),
    );
  }

  Text _address(Text path) =>
      Text('firestore:${path.text}', literal: path.literal, needs: path.needs);

  bool _isWriter(Expression receiver) {
    const types = {'WriteBatch', 'Transaction'};
    if (packageTypeOf(analysis, receiver, types, _firestorePackages) != null) {
      return true;
    }
    if (receiver is! SimpleIdentifier) return false;
    switch (analysis.resolver.lookup(receiver.name, receiver)) {
      case LocalDeclaration(:final values):
        return values.any((value) => _isRootCall(value, 'batch'));
      case ParameterDeclaration(:final function):
        // `runTransaction((transaction) async { .. })`.
        final argument = function.parent;
        final invocation = argument is ArgumentList ? argument.parent : null;
        return invocation is Expression &&
            _isRootCall(invocation, 'runTransaction');
      default:
        return false;
    }
  }

  bool _isRootCall(Expression e, String name) {
    final call = analysis.calls.callAt(e);
    final target = call == null ? null : receiverOf(call);
    return call?.name == name && (refs.of(target)?.root ?? false);
  }

  _Ref? _read(Expression e, Env env, Follow<_Ref> follow) {
    const root = (root: true, path: Text.fixed(''));
    if (e is PrefixedIdentifier &&
        e.prefix.name == 'FirebaseFirestore' &&
        e.identifier.name == 'instance') {
      return _imports(e) ? root : null;
    }
    final call = analysis.calls.callAt(e);
    if (call == null) return null;
    if (call.name == 'instanceFor' &&
        call.target?.toSource() == 'FirebaseFirestore') {
      return _imports(e) ? root : null;
    }
    final target = receiverOf(call);
    if (target == null || _isProjectCall(analysis, call)) return null;
    final parent = follow(target, env);
    if (parent == null) return null;
    final name = call.at(0);
    switch (call.name) {
      case 'collection' || 'collectionGroup' when name != null:
        final start = call.name == 'collection'
            ? parent.path
            : parent.path + const Text('/**');
        final path = _segment(start, analysis.evaluator.text(name, env));
        return (root: false, path: path);
      case 'doc':
        // `doc()` without an id creates one.
        final id = name == null
            ? const Text('{id}')
            : analysis.evaluator.text(name, env);
        return (root: false, path: _segment(parent.path, id, counted: false));
      default:
        return _queryMethods.contains(call.name) ? parent : null;
    }
  }

  bool _imports(Expression e) => analysis.project.fromPackage(
    'FirebaseFirestore',
    analysis.project.unitOf(e),
    _firestorePackages,
  );

  _Ref? _typed(Expression e, Env env) {
    if (packageTypeOf(analysis, e, {'FirebaseFirestore'}, _firestorePackages) !=
        null) {
      return (root: true, path: const Text.fixed(''));
    }
    if (packageTypeOf(analysis, e, _refTypes, _firestorePackages) != null) {
      return (root: false, path: _unknown(analysis, e));
    }
    return null;
  }
}

/// A Supabase object: the client, one of its services, or a table or bucket.
enum _Service { client, table, storage, bucket, auth, functions }

typedef _Part = ({_Service service, Text path});

const _supabasePackages = ['supabase_flutter', 'supabase'];
const _serviceTypes = {
  'SupabaseClient': _Service.client,
  'SupabaseQueryBuilder': _Service.table,
  'SupabaseStorageClient': _Service.storage,
  'StorageFileApi': _Service.bucket,
  'GoTrueClient': _Service.auth,
  'FunctionsClient': _Service.functions,
};

/// The verb of each request a service sends.
const Map<_Service, Map<String, String>> _supabaseVerbs = {
  _Service.client: {'rpc': 'CALL'},
  _Service.table: {
    'select': 'GET',
    'insert': 'ADD',
    'upsert': 'SET',
    'update': 'UPDATE',
    'delete': 'DELETE',
    'stream': 'LISTEN',
  },
  _Service.bucket: {
    'download': 'GET',
    'list': 'GET',
    'createSignedUrl': 'GET',
    'createSignedUrls': 'GET',
    'upload': 'ADD',
    'uploadBinary': 'ADD',
    'uploadToSignedUrl': 'ADD',
    'update': 'UPDATE',
    'updateBinary': 'UPDATE',
    'move': 'UPDATE',
    'copy': 'UPDATE',
    'remove': 'DELETE',
  },
  _Service.auth: {
    'signUp': 'CALL',
    'signInWithPassword': 'CALL',
    'signInWithOtp': 'CALL',
    'signInWithOAuth': 'CALL',
    'signInWithIdToken': 'CALL',
    'signInWithSSO': 'CALL',
    'signInAnonymously': 'CALL',
    'signOut': 'CALL',
    'verifyOTP': 'CALL',
    'resend': 'CALL',
    'reauthenticate': 'CALL',
    'resetPasswordForEmail': 'CALL',
    'updateUser': 'CALL',
    'getUser': 'CALL',
    'refreshSession': 'CALL',
    'setSession': 'CALL',
    'recoverSession': 'CALL',
    'exchangeCodeForSession': 'CALL',
    'getSessionFromUrl': 'CALL',
  },
  _Service.functions: {'invoke': 'CALL'},
};

class _Supabase {
  _Supabase(this.analysis);

  final Analysis analysis;
  late final ValueOrigin<_Part> parts = ValueOrigin(
    analysis,
    read: _read,
    fallback: _typed,
  );

  BackendRequest? request(Call call) {
    final receiver = receiverOf(call);
    if (receiver == null) return null;
    final part = parts.of(receiver);
    final verb = _supabaseVerbs[part?.service]?[call.name];
    if (part == null || verb == null) return null;
    final writes = part.service == _Service.table && call.name != 'select';
    return BackendRequest(
      verb,
      (env) => _address(call, parts.of(receiver, env) ?? part, env),
      body: writes && call.name != 'stream' ? call.at(0) : call.named('params'),
    );
  }

  Text _address(Call call, _Part part, Env env) {
    Text given(Text parent) {
      final name = call.at(0);
      return name == null
          ? parent
          : _segment(parent, analysis.evaluator.text(name, env));
    }

    final path = switch (part.service) {
      _Service.client => given(const Text('/rpc')),
      _Service.functions => given(const Text('/functions')),
      _Service.auth => _segment(const Text('/auth'), Text.fixed(call.name)),
      _ => part.path,
    };
    return Text(
      'supabase:${path.text}',
      literal: path.literal,
      needs: path.needs,
    );
  }

  _Part? _read(Expression e, Env env, Follow<_Part> follow) {
    const client = (service: _Service.client, path: Text.fixed(''));
    if (e.toSource() == 'Supabase.instance.client') {
      return _imports(e, 'Supabase') ? client : null;
    }
    final member = switch (e) {
      PrefixedIdentifier() => (e.prefix as Expression, e.identifier.name),
      PropertyAccess() => (e.realTarget, e.propertyName.name),
      _ => null,
    };
    if (member != null) {
      final service = switch (member.$2) {
        'storage' => _Service.storage,
        'auth' => _Service.auth,
        'functions' => _Service.functions,
        _ => null,
      };
      return service != null &&
              follow(member.$1, env)?.service == _Service.client
          ? (service: service, path: const Text.fixed(''))
          : null;
    }
    final call = analysis.calls.callAt(e);
    if (call == null) return null;
    if (call.constructed == 'SupabaseClient') {
      return _imports(e, 'SupabaseClient') ? client : null;
    }
    final target = receiverOf(call);
    if (target == null || _isProjectCall(analysis, call)) return null;
    final parent = follow(target, env)?.service;
    if (parent == _Service.client && call.name == 'schema') return client;
    final name = call.at(0);
    if (call.name != 'from' || name == null) return null;
    final (service, root) = switch (parent) {
      _Service.client => (_Service.table, const Text('')),
      _Service.storage => (_Service.bucket, const Text('/storage')),
      _ => (null, const Text('')),
    };
    return service == null
        ? null
        : (
            service: service,
            path: _segment(root, analysis.evaluator.text(name, env)),
          );
  }

  bool _imports(Expression e, String name) => analysis.project.fromPackage(
    name,
    analysis.project.unitOf(e),
    _supabasePackages,
  );

  _Part? _typed(Expression e, Env env) {
    final type = packageTypeOf(
      analysis,
      e,
      _serviceTypes.keys.toSet(),
      _supabasePackages,
    );
    final service = _serviceTypes[type];
    if (service == null) return null;
    final named = service == _Service.table || service == _Service.bucket;
    return (
      service: service,
      path: named ? _unknown(analysis, e) : const Text.fixed(''),
    );
  }
}
